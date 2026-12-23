import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../services/location_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show toast;

/// Picks an exact spot (pin fixed at the centre, map moves under it), or
/// shows one when [readOnly]. Picking returns a [LatLng] through pop.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key, this.initial, this.readOnly = false});

  final LatLng? initial;
  final bool readOnly;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _map = MapController();
  late bool _chosen = widget.initial != null;
  bool _locating = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useGps());
    }
  }

  Future<void> _useGps() async {
    if (!mounted || _locating) return;
    setState(() {
      _locating = true;
      _note = null;
    });
    final r = await LocationService.detect();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (r.ok) {
        _map.move(LatLng(r.latitude!, r.longitude!), 17);
        _chosen = true;
        final m = r.accuracy?.round();
        _note = [
          if (r.label != null) r.label!,
          if (m != null) 'GPS accuracy about $m m. Drag the map to fine-tune.',
        ].join('\n');
      } else {
        _note = "Couldn't read GPS. Turn on location and allow access, "
            'or drag the map to the place.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.initial;
    return Scaffold(
      appBar: AppBar(
          title: Text(
              widget.readOnly ? 'Service location' : 'Set exact location')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: point ?? const LatLng(10.0, 76.3),
              initialZoom: point == null ? 7 : 17,
              minZoom: 3,
              maxZoom: 18,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && !_chosen && camera.zoom >= 14) {
                  setState(() => _chosen = true);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.qazvu.qazvuwork',
              ),
              if (widget.readOnly && point != null)
                MarkerLayer(markers: [
                  Marker(
                    point: point,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: const Icon(Icons.location_on_rounded,
                        size: 44, color: Color(0xFFE5484D)),
                  ),
                ]),
            ],
          ),
          if (!widget.readOnly)
            const IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 44),
                  child: Icon(Icons.location_on_rounded,
                      size: 44, color: Color(0xFFE5484D)),
                ),
              ),
            ),
          const Positioned(
            left: 6,
            top: 4,
            child: Text('© OpenStreetMap contributors',
                style: TextStyle(fontSize: 10, color: Colors.black87)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.readOnly && point != null
                ? [
                    FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(
                            text: '${point.latitude},${point.longitude}'));
                        if (context.mounted) {
                          toast(context, 'Copied. Paste into your maps app.');
                        }
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy coordinates'),
                    ),
                  ]
                : [
                    if (_note != null && _note!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(_note!,
                            style: const TextStyle(color: HomeColors.muted)),
                      ),
                    OutlinedButton.icon(
                      onPressed: _locating ? null : _useGps,
                      icon: const Icon(Icons.my_location_rounded),
                      label: Text(
                          _locating ? 'Locating…' : 'Use my current location'),
                    ),
                    FilledButton(
                      onPressed: _chosen
                          ? () => Navigator.of(context).pop(_map.camera.center)
                          : null,
                      child: const Text('Confirm this spot'),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

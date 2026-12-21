import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../components/auth_widgets.dart';
import '../../services/location_service.dart';
import 'pro_terms_screen.dart';
import 'signup_data.dart';

/// Professional sign-up, step 3: set the working radius on a map.
/// The pin stays in the middle: drag the map to move the centre and use the
/// slider to resize the circle.
class ProRadiusScreen extends StatefulWidget {
  const ProRadiusScreen({super.key, required this.data});

  final ProSignupData data;

  @override
  State<ProRadiusScreen> createState() => _ProRadiusScreenState();
}

class _ProRadiusScreenState extends State<ProRadiusScreen> {
  static const _fallbackCenter = LatLng(20.5937, 78.9629); // centre of India
  static const _minKm = 1.0;
  static const _maxKm = 50.0;

  final _map = MapController();
  bool _mapReady = false;
  LatLng? _pending;
  late LatLng _center = widget.data.center ?? _fallbackCenter;
  late double _radiusKm = widget.data.radiusKm;
  bool _locating = false;
  bool _hasLocation = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    if (widget.data.center != null) {
      _hasLocation = true;
    } else {
      _locate();
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _note = null;
    });
    final result = await LocationService.detect();
    if (!mounted) return;

    if (result.ok) {
      final point = LatLng(result.latitude!, result.longitude!);
      setState(() {
        _locating = false;
        _hasLocation = true;
        _center = point;
      });
      if (_mapReady) {
        _map.move(point, 12);
        _fitCircle();
      } else {
        _pending = point;
      }
    } else {
      setState(() {
        _locating = false;
        _note = switch (result.status) {
          LocationStatus.serviceOff =>
            'Location is off. Turn it on, or move the map to your area.',
          LocationStatus.denied ||
          LocationStatus.deniedForever =>
            'Location permission is off. Move the map to your area.',
          _ => 'Could not get your location. Move the map to your area.',
        };
      });
    }
  }

  void _onMapReady() {
    _mapReady = true;
    final point = _pending;
    if (point != null) {
      _pending = null;
      _map.move(point, 12);
      _fitCircle();
    }
  }

  /// Zooms the map so the whole circle is visible.
  void _fitCircle() {
    if (!_mapReady) return;
    const distance = Distance();
    final meters = _radiusKm * 1000;
    final bounds = LatLngBounds.fromPoints([
      distance.offset(_center, meters, 0),
      distance.offset(_center, meters, 90),
      distance.offset(_center, meters, 180),
      distance.offset(_center, meters, 270),
    ]);
    _map.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(36)),
    );
  }

  void _next() {
    widget.data
      ..center = _center
      ..radiusKm = _radiusKm;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProTermsScreen(data: widget.data),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Working Radius',
      subtitle: 'Adjust the circle to the area you serve',
      step: 3,
      totalSteps: 4,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              height: 340,
              child: Stack(
                children: [
                  // Eager recognizer: dragging on the map moves the map, not the page.
                  RawGestureDetector(
                    gestures: {
                      EagerGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                              EagerGestureRecognizer>(
                        () => EagerGestureRecognizer(),
                        (_) {},
                      ),
                    },
                    child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: _hasLocation ? 12 : 4.5,
                      minZoom: 3,
                      maxZoom: 18,
                      onMapReady: _onMapReady,
                      onPositionChanged: (camera, hasGesture) {
                        if (hasGesture) {
                          setState(() => _center = camera.center);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.qazvu.qazvuwork',
                      ),
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _center,
                            radius: _radiusKm * 1000,
                            useRadiusInMeter: true,
                            color: const Color(0x331677F2),
                            borderColor: const Color(0xFF1677F2),
                            borderStrokeWidth: 2.5,
                          ),
                        ],
                      ),
                    ],
                  ),
                  ),
                  // Fixed pin at the centre of the map.
                  const IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 36),
                        child: Icon(
                          Icons.location_on_rounded,
                          size: 44,
                          color: Color(0xFFE5484D),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _locating ? null : _locate,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: _locating
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5),
                                )
                              : const Icon(Icons.my_location_rounded,
                                  color: AuthColors.blue),
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 8,
                    bottom: 4,
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Working radius',
                    style: TextStyle(
                      color: AuthColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${_radiusKm.round()} km',
                    style: const TextStyle(
                      color: AuthColors.blue,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _radiusKm,
                min: _minKm,
                max: _maxKm,
                divisions: (_maxKm - _minKm).round(),
                label: '${_radiusKm.round()} km',
                activeColor: AuthColors.blue,
                onChanged: (v) => setState(() => _radiusKm = v),
                onChangeEnd: (_) => _fitCircle(),
              ),
              const Text(
                'Drag the map to move the centre. Use the slider to resize '
                'the circle.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AuthColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        if (_note != null) ...[
          const SizedBox(height: 12),
          Text(
            _note!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AuthColors.error, fontSize: 13.5),
          ),
        ],
        const SizedBox(height: 24),
        GradientButton(label: 'Next', showChevron: true, onPressed: _next),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/profile_models.dart';
import '../../services/backend.dart';
import '../../services/profile_service.dart';
import '../../services/realtime_service.dart';
import '../home/home_ui.dart' show HomeColors;

class TrackScreen extends StatefulWidget {
  const TrackScreen(this.order, {super.key});

  final Order order;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen>
    with SingleTickerProviderStateMixin {
  static const _speedKmh = 25.0;
  static const _roadFactor = 1.3;

  final _map = MapController();
  late final _move = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200));
  LatLng? _from, _to;
  DateTime? _at;
  String? _ended;
  bool _ready = false;
  bool _follow = true;
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _clock;

  late final LatLng? _home =
      widget.order.lat == null || widget.order.lng == null
          ? null
          : LatLng(widget.order.lat!, widget.order.lng!);

  String get _id => widget.order.id;

  @override
  void initState() {
    super.initState();
    _sub = RealtimeService.events.listen(_onEvent);
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      final at = _at;
      if (at == null || DateTime.now().difference(at).inSeconds > 20) _fetch();
      setState(() {});
    });
    _fetch();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _clock?.cancel();
    _move.dispose();
    super.dispose();
  }

  void _onEvent(Map<String, dynamic> e) {
    if (e['type'] == 'location' && e['bookingId'] == _id) _show(e);
    if (e['type'] == 'ready' ||
        (e['type'] == 'booking' && e['bookingId'] == _id)) {
      _fetch();
    }
  }

  Future<void> _fetch() async {
    try {
      final position = await ProfileService.workerLocation(_id);
      if (!mounted) return;
      setState(() => _ended = null);
      if (position != null) _show(position);
    } on ApiError catch (e) {
      if (mounted && e.status == 404) {
        setState(() => _ended = 'The worker has stopped sharing their location.');
      }
    } catch (_) {
    }
  }

  void _show(Map<String, dynamic> j) {
    final lat = (j['lat'] as num?)?.toDouble();
    final lng = (j['lng'] as num?)?.toDouble();
    final at = DateTime.tryParse(j['at'] as String? ?? '')?.toLocal();
    if (lat == null || lng == null || !mounted) return;
    if (at != null && _at != null && !at.isAfter(_at!)) return;
    final next = LatLng(lat, lng);
    setState(() {
      _from = _current ?? next;
      _to = next;
      _at = at ?? DateTime.now();
      _ended = null;
    });
    _move.forward(from: 0);
    if (_follow) _fit();
  }

  LatLng? get _current {
    final from = _from, to = _to;
    if (from == null || to == null) return to;
    final t = _move.value;
    return LatLng(from.latitude + (to.latitude - from.latitude) * t,
        from.longitude + (to.longitude - from.longitude) * t);
  }

  void _fit() {
    final worker = _to, home = _home;
    if (!_ready || worker == null) return;
    if (home == null || const Distance()(worker, home) < 60) {
      _map.move(worker, 16);
      return;
    }
    _map.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints([worker, home]),
      padding: const EdgeInsets.fromLTRB(60, 60, 60, 60),
      maxZoom: 16,
    ));
  }

  String get _title {
    if (_ended != null) return 'Tracking stopped';
    final worker = _to, home = _home;
    if (worker == null) return 'Waiting for the location…';
    if (home == null) return 'Live location';
    final km = const Distance()(worker, home) / 1000 * _roadFactor;
    if (km < 0.2) return 'Almost there';
    return 'About ${(km / _speedKmh * 60).ceil()} min away';
  }

  String get _subtitle {
    if (_ended != null) return _ended!;
    final at = _at, worker = _to, home = _home;
    if (at == null) return 'The worker has not sent a position yet.';
    final seconds = DateTime.now().difference(at).inSeconds;
    final age = seconds < 15
        ? 'Updated just now'
        : seconds < 120
            ? 'Last update $seconds s ago'
            : 'Last update ${seconds ~/ 60} min ago';
    if (worker == null || home == null) return age;
    final km = const Distance()(worker, home) / 1000;
    return '${km.toStringAsFixed(1)} km in a straight line · $age';
  }

  Marker _marker(LatLng point, IconData icon, Color color) => Marker(
        point: point,
        width: 44,
        height: 44,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 6),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final name = widget.order.person;
    return Scaffold(
      appBar: AppBar(title: Text(name == null ? 'Track worker' : 'Track $name')),
      floatingActionButton: _follow || _to == null
          ? null
          : FloatingActionButton.small(
              tooltip: 'Follow the worker',
              onPressed: () {
                setState(() => _follow = true);
                _fit();
              },
              child: const Icon(Icons.my_location_rounded),
            ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _home ?? const LatLng(10.0, 76.3),
                initialZoom: _home == null ? 7 : 15,
                minZoom: 3,
                maxZoom: 18,
                onMapReady: () {
                  _ready = true;
                  _fit();
                },
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.qazvu.qazvuwork',
                ),
                AnimatedBuilder(
                  animation: _move,
                  builder: (context, _) => MarkerLayer(markers: [
                    if (_home != null)
                      _marker(_home!, Icons.home_rounded,
                          const Color(0xFFE5484D)),
                    if (_current != null)
                      _marker(_current!, Icons.directions_bike_rounded,
                          _ended == null ? HomeColors.blue : HomeColors.muted),
                  ]),
                ),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: ColoredBox(
                    color: Colors.white70,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Text('© OpenStreetMap contributors',
                          style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: ListTile(
              title: Text(_title,
                  style: const TextStyle(
                      color: HomeColors.navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              subtitle: Text(_subtitle),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

enum LocationStatus { ok, serviceOff, denied, deniedForever, error }

class LocationResult {
  const LocationResult(
    this.status, {
    this.latitude,
    this.longitude,
    this.label,
    this.postalCode,
    this.accuracy,
  });

  final LocationStatus status;
  final double? latitude;
  final double? longitude;

  /// Estimated GPS error in metres.
  final double? accuracy;

  /// Human readable address of the detected position (may be null).
  final String? label;
  final String? postalCode;

  bool get ok => status == LocationStatus.ok;
}

class LocationService {
  LocationService._();

  /// Checks the GPS switch and permission (asking if needed), then reads
  /// the current position and tries to turn it into a readable address.
  static Future<LocationResult> detect() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationStatus.serviceOff);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(LocationStatus.deniedForever);
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult(LocationStatus.denied);
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );

      String? label;
      String? postal;
      try {
        final marks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (marks.isNotEmpty) {
          final m = marks.first;
          label = [
            m.street,
            m.subLocality,
            m.locality,
            m.administrativeArea,
            m.postalCode,
          ].where((e) => e != null && e.trim().isNotEmpty).join(', ');
          if (label.isEmpty) label = null;
          postal = m.postalCode;
        }
      } catch (_) {
        // Address lookup is best-effort; coordinates are still returned.
      }

      return LocationResult(
        LocationStatus.ok,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        label: label,
        postalCode: postal,
      );
    } catch (_) {
      return const LocationResult(LocationStatus.error);
    }
  }

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

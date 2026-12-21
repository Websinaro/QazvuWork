import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

/// Data collected across the professional sign-up steps.
class ProSignupData {
  XFile? photo;
  String name = '';
  String phone = '';
  String email = '';
  String password = '';
  String address1 = '';
  String address2 = '';
  String pincode = '';

  /// Chosen work fields (preset categories and custom ones).
  final Set<String> categories = {};

  LatLng? center;
  double radiusKm = 10;
}

/// Preloaded work categories.
const List<String> workCategories = [
  'Plumbing',
  'Electrical',
  'Painting',
  'AC & Cooling',
  'Carpentry',
  'Cleaning',
  'Appliance Repair',
  'Pest Control',
  'Gardening',
  'Masonry',
  'Home Security',
  'Moving & Packing',
];

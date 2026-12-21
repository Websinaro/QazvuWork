import 'package:flutter/material.dart';

class ServiceCategory {
  const ServiceCategory(
    this.name,
    this.icon,
    this.color, {
    this.keywords = '',
    this.featured = false,
  });

  /// {"name","icon","color":"#1677F2","keywords","featured"}
  factory ServiceCategory.fromJson(Map<String, dynamic> j) {
    final hex = (j['color'] as String? ?? '').replaceFirst('#', '');
    return ServiceCategory(
      j['name'] as String,
      _icons[j['icon']] ?? Icons.handyman_rounded,
      Color(0xFF000000 | (int.tryParse(hex, radix: 16) ?? 0x1677F2)),
      keywords: (j['keywords'] as String? ?? '').toLowerCase(),
      featured: j['featured'] == true,
    );
  }

  static const _icons = <String, IconData>{
    'plumbing': Icons.plumbing_rounded,
    'electrical': Icons.bolt_rounded,
    'ac': Icons.ac_unit_rounded,
    'carpentry': Icons.carpenter_rounded,
    'painting': Icons.format_paint_rounded,
    'cleaning': Icons.cleaning_services_rounded,
    'masonry': Icons.foundation_rounded,
    'appliance': Icons.home_repair_service_rounded,
    'tiling': Icons.grid_view_rounded,
    'roofing': Icons.roofing_rounded,
    'waterproofing': Icons.water_drop_rounded,
    'welding': Icons.hardware_rounded,
    'pest': Icons.pest_control_rounded,
    'gardening': Icons.yard_rounded,
    'security': Icons.videocam_rounded,
    'interior': Icons.chair_rounded,
    'moving': Icons.local_shipping_rounded,
  };

  final bool featured;
  final String name;
  final IconData icon;
  final Color color;

  /// Extra words the search matches against (lower case).
  final String keywords;
}

class Services {
  Services._();

  static const ServiceCategory others =
      ServiceCategory('Others', Icons.apps_rounded, Color(0xFF1677F2));
}

/// A professional shown on the home page.
class Worker {
  const Worker({
    required this.id,
    required this.name,
    required this.trade,
    required this.rating,
    required this.available,
    this.distanceKm,
    this.photoUrl,
  });

  factory Worker.fromJson(Map<String, dynamic> j) {
    final url = j['photoUrl'] as String?;
    return Worker(
      id: j['id'].toString(),
      name: j['name'] as String,
      trade: j['trade'] as String,
      rating: (j['rating'] as num?)?.toDouble() ?? 0,
      available: j['available'] == true,
      distanceKm: (j['distanceKm'] as num?)?.toDouble(),
      photoUrl: url != null && url.startsWith('https://') ? url : null,
    );
  }

  final String id;
  final String name;
  final String trade;

  /// Used only for ordering (high to low) for now; not displayed yet.
  final double rating;
  final bool available;

  /// Null when the user's location is unknown.
  final double? distanceKm;
  final String? photoUrl;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// "850 m away", "4.2 km away", "12 km away". Null if unknown.
  String? get distanceLabel {
    final d = distanceKm;
    if (d == null) return null;
    if (d < 1) return '${(d * 1000).round()} m away';
    if (d < 10) return '${d.toStringAsFixed(1)} km away';
    return '${d.round()} km away';
  }
}

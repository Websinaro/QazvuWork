class Experience {
  const Experience({
    required this.title,
    required this.fromYear,
    this.toYear,
    this.place = '',
    this.description = '',
  });

  factory Experience.fromJson(Map<String, dynamic> j) => Experience(
        title: j['title'] as String? ?? '',
        place: j['place'] as String? ?? '',
        fromYear: (j['fromYear'] as num?)?.toInt() ?? 0,
        toYear: (j['toYear'] as num?)?.toInt(),
        description: j['description'] as String? ?? '',
      );

  final String title, place, description;
  final int fromYear;
  final int? toYear;

  String get period => '$fromYear – ${toYear ?? 'Present'}';

  Map<String, dynamic> toJson() => {
        'title': title,
        'place': place,
        'fromYear': fromYear,
        'toYear': toYear,
        'description': description,
      };
}

class WorkPhoto {
  const WorkPhoto(
      {required this.id, required this.url, required this.description});

  factory WorkPhoto.fromJson(Map<String, dynamic> j) => WorkPhoto(
        id: j['id'].toString(),
        url: j['url'] as String? ?? '',
        description: j['description'] as String? ?? '',
      );

  final String id, url, description;
}

class Review {
  Review.fromJson(Map<String, dynamic> j)
      : name = j['name'] as String? ?? 'Customer',
        rating = (j['rating'] as num?)?.toInt() ?? 0,
        comment = j['comment'] as String? ?? '',
        service = j['service'] as String? ?? '',
        at = DateTime.tryParse(j['at'] as String? ?? '')?.toLocal();

  final String name, comment, service;
  final int rating;
  final DateTime? at;
}

class WorkerDetails {
  WorkerDetails.fromJson(Map<String, dynamic> j)
      : about = j['about'] as String? ?? '',
        price = (j['price'] as num?)?.toInt(),
        languages = [
          for (final l in (j['languages'] as List? ?? const [])) l as String
        ],
        experience = [
          for (final e in (j['experience'] as List? ?? const []))
            Experience.fromJson(e as Map<String, dynamic>)
        ],
        photos = [
          for (final p in (j['photos'] as List? ?? const []))
            WorkPhoto.fromJson(p as Map<String, dynamic>)
        ],
        reviews = [
          for (final r in (j['reviews'] as List? ?? const []))
            Review.fromJson(r as Map<String, dynamic>)
        ],
        rating = (j['rating'] as num?)?.toDouble() ?? 0,
        reviewCount = (j['reviewCount'] as num?)?.toInt() ?? 0;

  final String about;
  final int? price;
  final List<String> languages;
  final List<Experience> experience;
  final List<WorkPhoto> photos;
  final List<Review> reviews;
  final double rating;
  final int reviewCount;
}

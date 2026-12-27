import 'package:flutter/material.dart';

import '../../components/api_image.dart';
import '../../models/worker_details.dart';
import 'home_ui.dart' show HomeColors;

const _muted = TextStyle(color: HomeColors.muted, fontSize: 13.5, height: 1.45);
const _title = TextStyle(
    color: HomeColors.navy, fontSize: 15, fontWeight: FontWeight.w700);
const _gold = Color(0xFFF5B400);

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(
              value >= i - 0.25
                  ? Icons.star_rounded
                  : value >= i - 0.75
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded,
              color: _gold,
              size: size,
            ),
        ],
      );
}

class ExperienceList extends StatelessWidget {
  const ExperienceList(this.items, {super.key});

  final List<Experience> items;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.work_outline_rounded,
                      size: 20, color: HomeColors.blue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.title, style: _title),
                        Text(
                            [if (e.place.isNotEmpty) e.place, e.period]
                                .join(' · '),
                            style: _muted),
                        if (e.description.isNotEmpty)
                          Text(e.description, style: _muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
}

class WorkPhotoList extends StatelessWidget {
  const WorkPhotoList(this.photos, {super.key});

  final List<WorkPhoto> photos;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in photos)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ApiImage(p.url,
                        key: ValueKey(p.id), height: 190),
                  ),
                  const SizedBox(height: 6),
                  Text(p.description, style: _muted),
                ],
              ),
            ),
        ],
      );
}

class ReviewList extends StatelessWidget {
  const ReviewList(this.details, {super.key});

  final WorkerDetails details;

  @override
  Widget build(BuildContext context) {
    if (details.reviewCount == 0) {
      return const Text(
          'No reviews yet. Customers can review after a completed booking.',
          style: _muted);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(details.rating.toStringAsFixed(1),
                style: const TextStyle(
                    color: HomeColors.navy,
                    fontSize: 32,
                    fontWeight: FontWeight.w800)),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stars(details.rating, size: 20),
                Text(
                    '${details.reviewCount} verified '
                    '${details.reviewCount == 1 ? 'review' : 'reviews'}',
                    style: _muted),
              ],
            ),
          ],
        ),
        for (final r in details.reviews) ...[
          const Divider(height: 24),
          Row(
            children: [
              Expanded(child: Text(r.name, style: _title)),
              Stars(r.rating.toDouble()),
            ],
          ),
          Text(
              [
                if (r.service.isNotEmpty) r.service,
                if (r.at != null) '${r.at!.day}/${r.at!.month}/${r.at!.year}',
              ].join(' · '),
              style: _muted),
          if (r.comment.isNotEmpty) Text(r.comment, style: _muted),
        ],
      ],
    );
  }
}

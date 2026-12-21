import 'package:flutter/material.dart';

import 'home_ui.dart';

class PromoBanner extends StatelessWidget {
  const PromoBanner({super.key, required this.data, required this.onBook});

  /// {"tagline","title","highlight"} from GET /home/banner.
  final Map<String, dynamic> data;

  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 196,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBCD8FF), Color(0xFFE6E3FB), Color(0xFFF6DDF1)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B63F6).withValues(alpha: 0.12),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: 10,
            bottom: 0,
            height: 190,
            child: Image.asset(
              'assets/images/home_banner_plumber.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 0, 18),
            child: FractionallySizedBox(
              widthFactor: 0.58,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${data['tagline'] ?? ''}',
                    maxLines: 2,
                    style: const TextStyle(
                      color: HomeColors.navy,
                      fontSize: 12,
                      height: 1.25,
                    ),
                  ),
                  Text.rich(
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    TextSpan(
                      text: '${data['title'] ?? ''} ',
                      children: [
                        TextSpan(
                          text: '${data['highlight'] ?? ''}',
                          style: const TextStyle(color: HomeColors.blue),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      color: HomeColors.navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  Material(
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF1677F2), Color(0xFF8E9CF5)],
                        ),
                      ),
                      child: InkWell(
                        onTap: onBook,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Book Now',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.arrow_forward_rounded,
                                  size: 17, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

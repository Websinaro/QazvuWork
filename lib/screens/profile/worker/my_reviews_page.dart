import 'package:flutter/material.dart';

import '../../../components/auth_widgets.dart';
import '../../../models/worker_details.dart';
import '../../../services/profile_service.dart';
import '../../home/worker_sections.dart';
import '../profile_ui.dart';

class MyReviewsPage extends StatelessWidget {
  const MyReviewsPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'My reviews',
        children: [
          LoadView<WorkerDetails>(
            load: ProfileService.details,
            builder: (context, details, reload) =>
                ProfileCard(child: ReviewList(details)),
          ),
        ],
      );
}

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';

class SummaryCard extends StatelessWidget {
  const SummaryCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.accent,
      super.key});

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: accent, size: 22),
            const Spacer(),
            const Icon(Icons.more_horiz, color: AppColors.mutedText)
          ]),
          const SizedBox(height: 8),
          Text(label,
              style: const TextStyle(color: AppColors.mutedText, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 21,
                    fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

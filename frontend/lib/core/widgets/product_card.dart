import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({required this.title, required this.code, this.onTap, super.key});

  final String title;
  final String code;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            Container(width: 44, height: 44, decoration: const BoxDecoration(color: AppColors.paleGreen, shape: BoxShape.circle), child: const Icon(Icons.eco_outlined, color: AppColors.forestGreen)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text('ကုဒ် • $code', style: const TextStyle(color: AppColors.mutedText, fontSize: 12))])),
            const Icon(Icons.chevron_right, color: AppColors.mutedText),
          ],
        ),
      ),
    );
  }
}

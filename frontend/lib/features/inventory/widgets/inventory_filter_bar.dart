import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class InventoryFilterBar extends StatelessWidget {
  const InventoryFilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(children: [FilterChip(selected: true, onSelected: (_) {}, label: const Text('အားလုံး')), const SizedBox(width: 8), FilterChip(selected: false, onSelected: (_) {}, label: const Text('လက်ကျန်နည်း'), side: const BorderSide(color: AppColors.border))]);
  }
}

import 'package:flutter/material.dart';

import '../../../core/widgets/app_input.dart';
import '../../../core/widgets/app_state_view.dart';
import '../widgets/inventory_filter_bar.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const AppSearchField(),
        const SizedBox(height: 14),
        const InventoryFilterBar(),
        const SizedBox(height: 16),
        const SizedBox(height: 280, child: AppEmptyState(title: 'ထုတ်ကုန် မရှိသေးပါ', message: 'ပထမဆုံး ထုတ်ကုန်ကို ထည့်သွင်းရန် + ခလုတ်ကို အသုံးပြုပါ')),
        FloatingActionButton.extended(onPressed: () => _showAddProduct(context), icon: const Icon(Icons.add), label: const Text('ထုတ်ကုန်ထည့်ရန်')),
      ],
    );
  }

  void _showAddProduct(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ထုတ်ကုန်အသစ်', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            SizedBox(height: 18),
            AppFormField(label: 'ထုတ်ကုန်အမည်'),
            SizedBox(height: 12),
            AppFormField(label: 'ထုတ်ကုန်ကုဒ်'),
            SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: null, child: Text('Backend ချိတ်ဆက်ရန် လိုအပ်ပါသည်'))),
          ],
        ),
      ),
    );
  }
}

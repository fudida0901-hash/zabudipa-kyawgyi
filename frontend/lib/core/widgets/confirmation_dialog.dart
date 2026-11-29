import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

Future<bool> showAppConfirmationDialog({required BuildContext context, required String title, required String message}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('မလုပ်တော့ပါ')),
        FilledButton(onPressed: () => Navigator.pop(context, true), style: FilledButton.styleFrom(backgroundColor: AppColors.forestGreen), child: const Text('အတည်ပြုမည်')),
      ],
    ),
  );
  return result ?? false;
}

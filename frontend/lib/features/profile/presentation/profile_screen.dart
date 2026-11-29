import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../staff_management/presentation/staff_management_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.user;
    if (user == null) return const AppEmptyState(title: 'အကောင့် မရှိပါ', message: 'အကောင့်ဝင်ပြီးနောက် ပရိုဖိုင်ကို ကြည့်ရှုနိုင်ပါမည်', icon: Icons.account_circle_outlined);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        AppCard(child: Row(children: [const CircleAvatar(radius: 30, backgroundColor: AppColors.paleGreen, child: Icon(Icons.person_outline, size: 30, color: AppColors.forestGreen)), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)), const SizedBox(height: 5), Text('@${user.username}', style: const TextStyle(color: AppColors.mutedText)), const SizedBox(height: 5), Text(user.isBoss ? 'BOSS' : 'STAFF', style: const TextStyle(color: AppColors.forestGreen, fontWeight: FontWeight.w700))]))])),
        const SizedBox(height: 20),
        if (user.isBoss) _ProfileTile(icon: Icons.people_outline, title: 'ဝန်ထမ်းများ စီမံရန်', onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StaffManagementScreen()))),
        _ProfileTile(icon: Icons.phone_outlined, title: user.phone),
        const _ProfileTile(icon: Icons.language, title: 'ဘာသာစကား • မြန်မာ'),
        const _ProfileTile(icon: Icons.help_outline, title: 'အကူအညီနှင့် ပံ့ပိုးမှု'),
        const _ProfileTile(icon: Icons.info_outline, title: 'အက်ပ်အကြောင်း • v1.0.0'),
        const SizedBox(height: 22),
        OutlinedButton.icon(onPressed: () => auth.logout(), icon: const Icon(Icons.logout, color: AppColors.danger), label: const Text('အကောင့်မှ ထွက်မည်', style: TextStyle(color: AppColors.danger)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFE7B8AF)))),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.icon, required this.title, this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 10), child: AppCard(padding: EdgeInsets.zero, child: ListTile(leading: Icon(icon, color: AppColors.forestGreen), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), trailing: onTap == null ? null : const Icon(Icons.chevron_right, color: AppColors.mutedText), onTap: onTap)));
}

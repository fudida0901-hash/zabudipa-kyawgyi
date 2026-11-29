import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../data/staff_repository.dart';
import '../domain/staff_member.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  late final StaffRepository _repository;
  late Future<List<StaffMember>> _staffFuture;

  @override
  void initState() {
    super.initState();
    _repository = StaffRepository(ApiClient());
    _reload();
  }

  void _reload() => _staffFuture = _repository.list();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ဝန်ထမ်း စီမံခန့်ခွဲမှု')),
        body: FutureBuilder<List<StaffMember>>(
          future: _staffFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const AppLoadingIndicator();
            if (snapshot.hasError)
              return AppErrorState(onRetry: () => setState(_reload));
            final staff = snapshot.data ?? const <StaffMember>[];
            if (staff.isEmpty)
              return const AppEmptyState(
                  title: 'ဝန်ထမ်း မရှိသေးပါ',
                  message: 'Boss အကောင့်မှ ဝန်ထမ်းအသစ် ထည့်သွင်းနိုင်ပါသည်',
                  icon: Icons.groups_outlined);
            return RefreshIndicator(
              color: AppColors.forestGreen,
              onRefresh: () async => setState(_reload),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                itemCount: staff.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _StaffTile(
                    staff: staff[index],
                    onTap: () => _showDetails(staff[index])),
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreateStaff,
          backgroundColor: AppColors.forestGreen,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('ဝန်ထမ်းထည့်ရန်'),
        ),
      );

  Future<void> _showCreateStaff() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.creamWhite,
      builder: (_) => _CreateStaffSheet(repository: _repository),
    );
    if (result == true && mounted) setState(_reload);
  }

  Future<void> _showDetails(StaffMember staff) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.creamWhite,
      builder: (_) => _StaffDetailsSheet(staff: staff, repository: _repository),
    );
    if (result == true && mounted) setState(_reload);
  }
}

class _StaffTile extends StatelessWidget {
  const _StaffTile({required this.staff, required this.onTap});
  final StaffMember staff;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(children: [
            CircleAvatar(
              backgroundColor: staff.isActive
                  ? AppColors.paleGreen
                  : const Color(0xFFEAE7DF),
              child: Icon(Icons.person_outline,
                  color: staff.isActive
                      ? AppColors.forestGreen
                      : AppColors.mutedText),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(staff.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('@${staff.username} • ${staff.phone}',
                      style: const TextStyle(
                          color: AppColors.mutedText, fontSize: 12)),
                ])),
            Text(staff.isActive ? 'အသုံးပြုနေ' : 'ပိတ်ထား',
                style: TextStyle(
                    color: staff.isActive
                        ? AppColors.forestGreen
                        : AppColors.mutedText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
            const Icon(Icons.chevron_right, color: AppColors.mutedText),
          ]),
        ),
      );
}

class _CreateStaffSheet extends StatefulWidget {
  const _CreateStaffSheet({required this.repository});
  final StaffRepository repository;
  @override
  State<_CreateStaffSheet> createState() => _CreateStaffSheetState();
}

class _CreateStaffSheetState extends State<_CreateStaffSheet> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  var _submitting = false;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _username.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 22, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ဝန်ထမ်းအသစ် ထည့်ရန်',
                    style:
                        TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                _field(_fullName, 'အမည်အပြည့်အစုံ'),
                const SizedBox(height: 12),
                _field(_phone, 'ဖုန်းနံပါတ်'),
                const SizedBox(height: 12),
                _field(_username, 'အသုံးပြုသူအမည်'),
                const SizedBox(height: 12),
                _field(_password, 'စကားဝှက်', obscure: true),
                const SizedBox(height: 12),
                TextFormField(
                    controller: _confirmPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'စကားဝှက် ထပ်မံဖြည့်ပါ'),
                    validator: (value) =>
                        value != _password.text ? 'စကားဝှက် မတူညီပါ' : null),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: AppColors.danger))
                ],
                const SizedBox(height: 18),
                AppPrimaryButton(
                    label: _submitting ? 'သိမ်းဆည်းနေပါသည်...' : 'သိမ်းဆည်းမည်',
                    onPressed: _submitting ? null : _submit),
              ],
            ),
          ),
        ),
      );

  Widget _field(TextEditingController controller, String label,
          {bool obscure = false}) =>
      TextFormField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(labelText: label),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'ဖြည့်ရန်လိုအပ်ပါသည်'
              : null);

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.repository.create(
          fullName: _fullName.text.trim(),
          phone: _phone.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
          confirmPassword: _confirmPassword.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}

class _StaffDetailsSheet extends StatefulWidget {
  const _StaffDetailsSheet({required this.staff, required this.repository});
  final StaffMember staff;
  final StaffRepository repository;
  @override
  State<_StaffDetailsSheet> createState() => _StaffDetailsSheetState();
}

class _StaffDetailsSheetState extends State<_StaffDetailsSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.staff.fullName);
    _phoneController = TextEditingController(text: widget.staff.phone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              20, 22, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.staff.fullName,
                    style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('@${widget.staff.username}',
                    style: const TextStyle(color: AppColors.mutedText)),
                const SizedBox(height: 16),
                TextField(
                    controller: _nameController,
                    enabled: !_saving,
                    decoration:
                        const InputDecoration(labelText: 'အမည်အပြည့်အစုံ')),
                const SizedBox(height: 12),
                TextField(
                    controller: _phoneController,
                    enabled: !_saving,
                    decoration:
                        const InputDecoration(labelText: 'ဖုန်းနံပါတ်')),
                const SizedBox(height: 14),
                SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('အသေးစိတ် ပြင်ဆင်ချက်သိမ်းမည်'))),
                const SizedBox(height: 10),
                SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                        onPressed: () => _openActivity(context),
                        icon: const Icon(Icons.history_rounded),
                        label: const Text('လုပ်ဆောင်မှု မှတ်တမ်းကြည့်မည်'))),
                const SizedBox(height: 10),
                AppPrimaryButton(
                    label: widget.staff.isActive
                        ? 'အကောင့်ပိတ်မည်'
                        : 'အကောင့်ပြန်ဖွင့်မည်',
                    onPressed: _saving ? null : () => _toggle(context)),
              ],
            ),
          ),
        ),
      );

  Future<void> _save() async {
    if (_nameController.text.trim().length < 2 ||
        _phoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('အမည်နှင့် ဖုန်းနံပါတ်ကို မှန်ကန်စွာ ဖြည့်ပါ')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.update(
          id: widget.staff.id,
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggle(BuildContext context) async {
    final nextState = !widget.staff.isActive;
    final confirmed = await showAppConfirmationDialog(
        context: context,
        title: nextState ? 'အကောင့်ပြန်ဖွင့်မည်လား?' : 'အကောင့်ပိတ်မည်လား?',
        message: nextState
            ? 'ဒီ Staff အကောင့်ကို ပြန်လည်ဝင်ရောက်ခွင့်ပြုပါမည်။'
            : 'ဒီ Staff အကောင့်သည် ဆက်လက်ဝင်ရောက်နိုင်တော့မည် မဟုတ်ပါ။');
    if (!confirmed || !context.mounted) return;
    try {
      await widget.repository
          .updateStatus(id: widget.staff.id, isActive: nextState);
      if (context.mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openActivity(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => StaffActivityScreen(
            staff: widget.staff, repository: widget.repository)));
  }
}

class StaffActivityScreen extends StatefulWidget {
  const StaffActivityScreen(
      {required this.staff, required this.repository, super.key});
  final StaffMember staff;
  final StaffRepository repository;
  @override
  State<StaffActivityScreen> createState() => _StaffActivityScreenState();
}

class _StaffActivityScreenState extends State<StaffActivityScreen> {
  late Future<List<StaffActivity>> _activityFuture;
  @override
  void initState() {
    super.initState();
    _activityFuture = widget.repository.activity(widget.staff.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.staff.fullName} မှတ်တမ်း')),
        body: FutureBuilder<List<StaffActivity>>(
          future: _activityFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const AppLoadingIndicator();
            if (snapshot.hasError)
              return AppErrorState(
                  onRetry: () => setState(() => _activityFuture =
                      widget.repository.activity(widget.staff.id)));
            final activities = snapshot.data ?? const <StaffActivity>[];
            if (activities.isEmpty)
              return const AppEmptyState(
                  title: 'လုပ်ဆောင်မှု မရှိသေးပါ',
                  message: 'ဤဝန်ထမ်း၏ စတော့လုပ်ဆောင်ချက်များ မရှိသေးပါ',
                  icon: Icons.history_rounded);
            return RefreshIndicator(
                color: AppColors.forestGreen,
                onRefresh: () async => setState(() => _activityFuture =
                    widget.repository.activity(widget.staff.id)),
                child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: activities.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _ActivityCard(activity: activities[index])));
          },
        ),
      );
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity});
  final StaffActivity activity;
  @override
  Widget build(BuildContext context) => AppCard(
          child: Row(children: [
        CircleAvatar(
            backgroundColor: activity.type == 'STOCK_IN'
                ? AppColors.paleGreen
                : AppColors.paleGold,
            child: Icon(
                activity.type == 'STOCK_IN'
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded,
                color: activity.type == 'STOCK_IN'
                    ? AppColors.forestGreen
                    : AppColors.gold)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(activity.productName,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
              '${activity.type == 'STOCK_IN' ? 'စတော့အဝင်' : 'စတော့အထွက်'} • ${_date(activity.transactionDate)}',
              style: const TextStyle(color: AppColors.mutedText, fontSize: 12)),
          Text(
              '${activity.packageCount} ထုပ် • ${_number(activity.quantityKg)} kg',
              style: const TextStyle(fontSize: 12))
        ])),
        if (activity.amount != null)
          Text(_money(activity.amount!),
              style: const TextStyle(
                  color: AppColors.forestGreen, fontWeight: FontWeight.w800)),
      ]));
}

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';
String _number(double value) => value == value.truncateToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);
String _money(double value) => '${_number(value)} ကျပ်';

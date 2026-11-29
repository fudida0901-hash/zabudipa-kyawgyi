import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';

class AuthEntryScreen extends StatefulWidget {
  const AuthEntryScreen({super.key});

  @override
  State<AuthEntryScreen> createState() => _AuthEntryScreenState();
}

class _AuthEntryScreenState extends State<AuthEntryScreen> {
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _shopNameController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _registerUsernameController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _registrationCodeController = TextEditingController();
  var _isRegistration = false;
  var _isSubmitting = false;
  var _obscureLoginPassword = true;
  var _obscureRegisterPassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    for (final controller in [
      _usernameController,
      _passwordController,
      _shopNameController,
      _fullNameController,
      _phoneController,
      _registerUsernameController,
      _registerPasswordController,
      _confirmPasswordController,
      _registrationCodeController
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 36, 20, 28),
          child: Column(
            children: [
              const _AuthBrandHeader(),
              const SizedBox(height: 26),
              _ModeSelector(
                  isRegistration: _isRegistration,
                  onChanged: (value) => setState(() {
                        _isRegistration = value;
                        _errorMessage = null;
                      })),
              const SizedBox(height: 18),
              if (_errorMessage != null) _ErrorBanner(message: _errorMessage!),
              if (_errorMessage != null) const SizedBox(height: 12),
              AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _isRegistration
                      ? _buildRegistrationForm()
                      : _buildLoginForm()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: AppCard(
        key: const ValueKey('login'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('အကောင့်ဝင်ရန်',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
                'Boss နှင့် Staff နှစ်မျိုးစလုံး ဒီနေရာမှ ဝင်ရောက်နိုင်ပါသည်။',
                style: TextStyle(color: AppColors.mutedText)),
            const SizedBox(height: 20),
            TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(
                    labelText: 'အသုံးပြုသူအမည်',
                    prefixIcon: Icon(Icons.person_outline)),
                validator: _required),
            const SizedBox(height: 14),
            TextFormField(
                controller: _passwordController,
                obscureText: _obscureLoginPassword,
                decoration: InputDecoration(
                    labelText: 'စကားဝှက်',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                        onPressed: () => setState(() =>
                            _obscureLoginPassword = !_obscureLoginPassword),
                        icon: Icon(_obscureLoginPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined))),
                validator: _passwordValidator),
            const SizedBox(height: 20),
            AppPrimaryButton(
                label: _isSubmitting ? 'စစ်ဆေးနေပါသည်...' : 'ဝင်ရောက်မည်',
                onPressed: _isSubmitting ? null : _login),
            const SizedBox(height: 10),
            const Text(
                'အကောင့်မရှိသေးပါက Boss သည် တစ်ကြိမ်သာ မှတ်ပုံတင်နိုင်ပါသည်။',
                style: TextStyle(color: AppColors.mutedText, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildRegistrationForm() {
    return Form(
      key: _registerFormKey,
      child: AppCard(
        key: const ValueKey('registration'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Boss အကောင့် စတင်မှတ်ပုံတင်ရန်',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('တစ်ဆိုင်လျှင် Boss အကောင့်တစ်ခုသာ ဖန်တီးနိုင်ပါသည်။',
                style: TextStyle(color: AppColors.mutedText)),
            const SizedBox(height: 20),
            _field(
                controller: _shopNameController,
                label: 'ဆိုင်အမည်',
                icon: Icons.storefront_outlined),
            const SizedBox(height: 12),
            _field(
                controller: _fullNameController,
                label: 'Boss အမည်အပြည့်အစုံ',
                icon: Icons.person_outline),
            const SizedBox(height: 12),
            _field(
                controller: _phoneController,
                label: 'ဖုန်းနံပါတ်',
                icon: Icons.phone_outlined),
            const SizedBox(height: 12),
            _field(
                controller: _registerUsernameController,
                label: 'အသုံးပြုသူအမည်',
                icon: Icons.badge_outlined),
            const SizedBox(height: 12),
            TextFormField(
                controller: _registerPasswordController,
                obscureText: _obscureRegisterPassword,
                decoration: InputDecoration(
                    labelText: 'စကားဝှက်',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                        onPressed: () => setState(() =>
                            _obscureRegisterPassword =
                                !_obscureRegisterPassword),
                        icon: Icon(_obscureRegisterPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined))),
                validator: _passwordValidator),
            const SizedBox(height: 12),
            TextFormField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'စကားဝှက် ထပ်မံဖြည့်ပါ',
                    prefixIcon: Icon(Icons.lock_reset_outlined)),
                validator: (value) => value != _registerPasswordController.text
                    ? 'စကားဝှက် မတူညီပါ'
                    : null),
            const SizedBox(height: 12),
            TextFormField(
                controller: _registrationCodeController,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'တစ်ကြိမ်သုံး မှတ်ပုံတင်ကုဒ်',
                    prefixIcon: Icon(Icons.vpn_key_outlined)),
                validator: _required),
            const SizedBox(height: 20),
            AppPrimaryButton(
                label: _isSubmitting
                    ? 'ဖန်တီးနေပါသည်...'
                    : 'Boss အကောင့် ဖန်တီးမည်',
                onPressed: _isSubmitting ? null : _register),
            const SizedBox(height: 10),
            const Text('မှတ်ပုံတင်ကုဒ်ကို စနစ်တာဝန်ခံထံမှ လုံခြုံစွာ ရယူပါ။',
                style: TextStyle(color: AppColors.mutedText, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _field(
          {required TextEditingController controller,
          required String label,
          required IconData icon}) =>
      TextFormField(
          controller: controller,
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
          validator: _required);

  Future<void> _login() async {
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    await _submit(() => AuthScope.of(context).login(
        username: _usernameController.text.trim(),
        password: _passwordController.text));
  }

  Future<void> _register() async {
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;
    await _submit(() => AuthScope.of(context).registerBoss(
        shopName: _shopNameController.text.trim(),
        fullName: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        username: _registerUsernameController.text.trim(),
        password: _registerPasswordController.text,
        confirmPassword: _confirmPasswordController.text,
        registrationCode: _registrationCodeController.text.trim()));
  }

  Future<void> _submit(Future<void> Function() action) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted)
        setState(() =>
            _errorMessage = 'ဆာဗာနှင့် ချိတ်ဆက်၍ မရပါ။ Backend ကို စစ်ဆေးပါ။');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'ဖြည့်ရန်လိုအပ်ပါသည်' : null;

  String? _passwordValidator(String? value) => value == null || value.length < 8
      ? 'စကားဝှက်သည် အနည်းဆုံး ၈ လုံး ရှိရပါမည်'
      : null;
}

class _AuthBrandHeader extends StatelessWidget {
  const _AuthBrandHeader();

  @override
  Widget build(BuildContext context) => Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset(
            'assets/images/tea_stock_manager_logo.png',
            width: 92,
            height: 92,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 10),
        const Text('ZABUDIPA KYAWGYI',
            style: TextStyle(
                color: AppColors.forestGreen,
                fontSize: 24,
                fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        const Text('လက်ဖက်စတော့ စီမံခန့်ခွဲမှု',
            style: TextStyle(color: AppColors.mutedText)),
      ]);
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.isRegistration, required this.onChanged});

  final bool isRegistration;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('အကောင့်ဝင်ရန်')),
            ButtonSegment(value: true, label: Text('Boss မှတ်ပုံတင်ရန်'))
          ],
          selected: {
            isRegistration
          },
          onSelectionChanged: (selected) => onChanged(selected.first),
          showSelectedIcon: false);
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFFFE7E2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7B8AF))),
      child: Text(message, style: const TextStyle(color: AppColors.danger)));
}

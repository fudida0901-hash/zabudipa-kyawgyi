import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../data/price_repository.dart';
import '../domain/daily_price.dart';

class PriceManagementScreen extends StatefulWidget {
  const PriceManagementScreen({this.realtime, super.key});

  final RealtimeClient? realtime;

  @override
  State<PriceManagementScreen> createState() => _PriceManagementScreenState();
}

class _PriceManagementScreenState extends State<PriceManagementScreen> {
  late final PriceRepository _repository;
  late Future<List<PriceConfiguration>> _pricesFuture;
  late final StreamSubscription<Map<String, dynamic>> _priceChanges;
  StreamSubscription<RealtimeEvent>? _realtimeChanges;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _repository = PriceRepository(ApiClient());
    _reload();
    _priceChanges = _repository.changes().listen((_) {
      if (mounted) setState(_reload);
    }, onError: (_) {});
    _realtimeChanges = widget.realtime?.events.listen((event) {
      if (event.name == 'price.changed' && mounted) setState(_reload);
    });
  }

  @override
  void dispose() {
    _priceChanges.cancel();
    _realtimeChanges?.cancel();
    super.dispose();
  }

  void _reload() {
    _pricesFuture = _repository.list(date: _selectedDate);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('နေ့စဉ်စျေးနှုန်း'),
          actions: [
            IconButton(
              tooltip: 'စျေးနှုန်းမှတ်တမ်း',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PriceHistoryScreen(repository: _repository))),
              icon: const Icon(Icons.history_rounded),
            ),
          ],
        ),
        body: FutureBuilder<List<PriceConfiguration>>(
          future: _pricesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppLoadingIndicator();
            }
            if (snapshot.hasError) {
              return AppErrorState(onRetry: () => setState(_reload));
            }
            final prices = snapshot.data ?? const <PriceConfiguration>[];
            return RefreshIndicator(
              color: AppColors.forestGreen,
              onRefresh: () async => setState(_reload),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  _DateSelector(date: _selectedDate, onTap: _pickDate),
                  const SizedBox(height: 14),
                  Text('${prices.length} ထုပ်ပိုးအရွယ်အစား',
                      style: const TextStyle(
                          color: AppColors.mutedText,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  if (prices.isEmpty)
                    const AppCard(
                      child: AppEmptyState(
                        title: 'ထုတ်ကုန် မရှိသေးပါ',
                        message: 'ထုတ်ကုန်စာရင်းကို အရင်ဖွင့်ပါ',
                        icon: Icons.price_change_outlined,
                      ),
                    )
                  else
                    ...prices.map((price) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _PriceCard(
                              configuration: price,
                              onEdit: () => _openEditor(price, prices)),
                        )),
                ],
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.forestGreen,
          foregroundColor: Colors.white,
          onPressed: () async {
            final prices = await _pricesFuture;
            if (mounted && prices.isNotEmpty) _openEditor(prices.first, prices);
          },
          icon: const Icon(Icons.add),
          label: const Text('စျေးအသစ်သတ်မှတ်မည်'),
        ),
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _selectedDate,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _reload();
      });
    }
  }

  Future<void> _openEditor(
      PriceConfiguration initial, List<PriceConfiguration> prices) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => DailyPriceEditorScreen(
              repository: _repository,
              configurations: prices,
              initialConfiguration: initial,
              initialDate: _selectedDate,
            )));
    if (saved == true && mounted) setState(_reload);
  }
}

class _DateSelector extends StatelessWidget {
  const _DateSelector({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(
              backgroundColor: AppColors.paleGreen,
              child: Icon(Icons.calendar_month_outlined,
                  color: AppColors.forestGreen)),
          title: const Text('အကျိုးသက်ရောက်မည့် ရက်စွဲ',
              style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(_dateLabel(date)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      );
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.configuration, required this.onEdit});

  final PriceConfiguration configuration;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final current = configuration.current;
    final movement = configuration.sellingPriceMovement;
    final movementColor = movement == null || movement == 0
        ? AppColors.mutedText
        : movement > 0
            ? AppColors.forestGreen
            : AppColors.danger;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CircleAvatar(
              backgroundColor: AppColors.paleGreen,
              child: Icon(Icons.eco_outlined, color: AppColors.forestGreen)),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(configuration.productName,
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                Text(
                    '${_kg(configuration.weightKg)} ထုပ်ပိုး • ${configuration.sku}',
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 12)),
              ])),
          IconButton(
              onPressed: onEdit,
              color: AppColors.forestGreen,
              icon: const Icon(Icons.edit_outlined)),
        ]),
        const Divider(height: 20),
        if (current == null)
          const Text('ဈေးနှုန်း မသတ်မှတ်ရသေးပါ',
              style: TextStyle(
                  color: AppColors.danger, fontWeight: FontWeight.w700))
        else ...[
          Row(children: [
            Expanded(child: _PriceValue('ဝယ်ဈေး', current.purchasePricePerKg)),
            Expanded(
                child: _PriceValue('ရောင်းဈေး', current.sellingPricePerKg)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Icon(
                movement == null || movement == 0
                    ? Icons.remove_rounded
                    : movement > 0
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                size: 17,
                color: movementColor),
            const SizedBox(width: 5),
            Text(
                movement == null
                    ? 'ယခင်စျေး မရှိသေးပါ'
                    : movement == 0
                        ? 'ယခင်စျေးနှင့် မပြောင်းလဲပါ'
                        : 'ယခင်စျေးနှင့် ${_money(movement.abs())} ${movement > 0 ? 'မြင့်' : 'လျော့'}',
                style: TextStyle(color: movementColor, fontSize: 12)),
            const Spacer(),
            Text('ပြင်ဆင်သူ ${current.changedBy}',
                style:
                    const TextStyle(color: AppColors.mutedText, fontSize: 11)),
          ]),
        ],
      ]),
    );
  }
}

class _PriceValue extends StatelessWidget {
  const _PriceValue(this.label, this.value);

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.mutedText)),
          const SizedBox(height: 3),
          Text('${_money(value)} / ထုပ်',
              style: const TextStyle(
                  color: AppColors.forestGreen, fontWeight: FontWeight.w900)),
        ],
      );
}

class DailyPriceEditorScreen extends StatefulWidget {
  const DailyPriceEditorScreen({
    required this.repository,
    required this.configurations,
    required this.initialConfiguration,
    required this.initialDate,
    super.key,
  });

  final PriceRepository repository;
  final List<PriceConfiguration> configurations;
  final PriceConfiguration initialConfiguration;
  final DateTime initialDate;

  @override
  State<DailyPriceEditorScreen> createState() => _DailyPriceEditorScreenState();
}

class _DailyPriceEditorScreenState extends State<DailyPriceEditorScreen> {
  late PriceConfiguration _configuration;
  late DateTime _date;
  late final TextEditingController _purchaseController;
  late final TextEditingController _sellingController;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _configuration = widget.initialConfiguration;
    _date = widget.initialDate;
    _purchaseController = TextEditingController(
        text: _format(widget.initialConfiguration.current?.purchasePricePerKg));
    _sellingController = TextEditingController(
        text: _format(widget.initialConfiguration.current?.sellingPricePerKg));
  }

  @override
  void dispose() {
    _purchaseController.dispose();
    _sellingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('စျေးနှုန်း သတ်မှတ်ရန်')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            DropdownButtonFormField<PriceConfiguration>(
              value: _configuration,
              decoration: const InputDecoration(
                  labelText: 'ထုတ်ကုန်နှင့် ထုပ်ပိုးအရွယ်အစား',
                  prefixIcon: Icon(Icons.inventory_2_outlined)),
              items: widget.configurations
                  .map((item) => DropdownMenuItem(
                      value: item,
                      child:
                          Text('${item.productName} • ${_kg(item.weightKg)}')))
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _configuration = value;
                        _purchaseController.text =
                            _format(value.current?.purchasePricePerKg);
                        _sellingController.text =
                            _format(value.current?.sellingPricePerKg);
                      });
                    },
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined,
                  color: AppColors.forestGreen),
              title: const Text('အကျိုးသက်ရောက်မည့် ရက်စွဲ'),
              subtitle: Text(_dateLabel(_date)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _saving ? null : _pickDate,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _purchaseController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              enabled: !_saving,
              decoration: const InputDecoration(
                  labelText: 'ဝယ်ဈေး (ကျပ် / ထုပ်)',
                  prefixIcon: Icon(Icons.south_west_rounded)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _sellingController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              enabled: !_saving,
              decoration: const InputDecoration(
                  labelText: 'ရောင်းဈေး (ကျပ် / ထုပ်)',
                  prefixIcon: Icon(Icons.north_east_rounded)),
            ),
            const SizedBox(height: 16),
            const AppCard(
              child: Row(children: [
                Icon(Icons.lock_outline, color: AppColors.gold),
                SizedBox(width: 10),
                Expanded(
                    child: Text(
                        'ယခင်စျေးနှုန်းကို မပြောင်းလဲဘဲ မှတ်တမ်းအသစ်အဖြစ် သိမ်းမည်',
                        style: TextStyle(color: AppColors.mutedText))),
              ]),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                    _saving ? 'သိမ်းဆည်းနေပါသည်...' : 'စျေးနှုန်း သိမ်းမည်')),
          ],
        ),
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDate: _date);
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final purchase = double.tryParse(_purchaseController.text.trim());
    final selling = double.tryParse(_sellingController.text.trim());
    if (purchase == null || purchase < 0 || selling == null || selling <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ဝယ်ဈေးနှင့် ရောင်းဈေးကို မှန်ကန်စွာ ဖြည့်ပါ')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.create(
          configuration: _configuration,
          effectiveDate: _date,
          purchasePricePerKg: purchase,
          sellingPricePerKg: selling);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ဆာဗာနှင့် ချိတ်ဆက်၍ မရပါ')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class PriceHistoryScreen extends StatefulWidget {
  const PriceHistoryScreen({required this.repository, super.key});

  final PriceRepository repository;

  @override
  State<PriceHistoryScreen> createState() => _PriceHistoryScreenState();
}

class _PriceHistoryScreenState extends State<PriceHistoryScreen> {
  late Future<List<PriceHistoryItem>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _historyFuture = widget.repository.history();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('စျေးနှုန်း မှတ်တမ်း')),
        body: FutureBuilder<List<PriceHistoryItem>>(
          future: _historyFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppLoadingIndicator();
            }
            if (snapshot.hasError) {
              return AppErrorState(onRetry: () => setState(_reload));
            }
            final history = snapshot.data ?? const <PriceHistoryItem>[];
            if (history.isEmpty) {
              return const AppEmptyState(
                  title: 'မှတ်တမ်း မရှိသေးပါ',
                  message:
                      'စျေးနှုန်း ပြောင်းလဲမှုများကို ဤနေရာတွင် တွေ့ရပါမည်',
                  icon: Icons.history_rounded);
            }
            return RefreshIndicator(
              color: AppColors.forestGreen,
              onRefresh: () async => setState(_reload),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                itemCount: history.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${history[index].productName} • ${_kg(history[index].packagingWeightKg)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 6),
                          Text(
                              'အကျိုးသက်ရောက်ရက် ${_dateLabel(history[index].effectiveDate)}'),
                          Text(
                              'ဝယ် ${_money(history[index].purchasePricePerKg)} / ထုပ် • ရောင်း ${_money(history[index].sellingPricePerKg)} / ထုပ်',
                              style: const TextStyle(
                                  color: AppColors.forestGreen,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                              'ပြင်ဆင်သူ ${history[index].changedBy} • ${_dateLabel(history[index].createdAt)}',
                              style: const TextStyle(
                                  color: AppColors.mutedText, fontSize: 11)),
                        ]),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

String _dateLabel(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';
String _kg(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} kg';
String _money(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} ကျပ်';
String _format(double? value) => value == null ? '' : value.toString();

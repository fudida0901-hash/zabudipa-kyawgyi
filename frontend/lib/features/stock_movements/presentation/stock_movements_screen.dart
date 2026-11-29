import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/offline/local_database.dart';
import '../../../core/offline/offline_sync_service.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../products/domain/product.dart';
import '../data/stock_movements_repository.dart';
import '../domain/stock_movement.dart';

enum StockMovementMode { all, stockIn, stockOut }

class StockMovementsScreen extends StatefulWidget {
  const StockMovementsScreen({this.mode = StockMovementMode.all, this.realtime, super.key});

  final StockMovementMode mode;
  final RealtimeClient? realtime;

  @override
  State<StockMovementsScreen> createState() => _StockMovementsScreenState();
}

class _StockMovementsScreenState extends State<StockMovementsScreen> {
  late final StockMovementsRepository _repository;
  late final OfflineSyncService _offlineSync;
  late Future<List<StockMovement>> _movementsFuture;
  StreamSubscription<RealtimeEvent>? _realtimeEvents;

  String get _title => switch (widget.mode) {
        StockMovementMode.stockIn => 'စတော့အဝင်',
        StockMovementMode.stockOut => 'စတော့အထွက်',
        StockMovementMode.all => 'စတော့ရွှေ့ပြောင်းမှု',
      };

  @override
  void initState() {
    super.initState();
    _repository = StockMovementsRepository(ApiClient());
    _offlineSync = OfflineSyncService(
      repository: _repository,
      database: LocalDatabase(),
    );
    _reload();
    _realtimeEvents = widget.realtime?.events.listen((event) {
      if (event.name == 'stock.changed' && mounted) setState(_reload);
    });
  }

  void _reload() {
    _movementsFuture = _repository.list(
        type: switch (widget.mode) {
      StockMovementMode.stockIn => StockMovementType.stockIn,
      StockMovementMode.stockOut => StockMovementType.stockOut,
      StockMovementMode.all => null,
    });
  }

  @override
  void dispose() {
    _realtimeEvents?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: FutureBuilder<List<StockMovement>>(
        future: _movementsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const AppLoadingIndicator();
          if (snapshot.hasError)
            return AppErrorState(onRetry: () => setState(_reload));
          final movements = snapshot.data ?? const <StockMovement>[];
          return RefreshIndicator(
            color: AppColors.forestGreen,
            onRefresh: () async => setState(_reload),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (movements.isEmpty)
                  const AppCard(
                      child: AppEmptyState(
                          title: 'မှတ်တမ်း မရှိသေးပါ',
                          message:
                              'စတော့အဝင်နှင့် အထွက်လုပ်ဆောင်ချက်များကို ဤနေရာတွင် တွေ့ရပါမည်',
                          icon: Icons.swap_vert_rounded))
                else
                  ...movements.map((movement) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MovementCard(movement: movement))),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.forestGreen,
        foregroundColor: Colors.white,
        onPressed: () => _openCreate(context),
        icon: const Icon(Icons.add),
        label: Text(widget.mode == StockMovementMode.stockOut
            ? 'စတော့အထွက် မှတ်တမ်းတင်မည်'
            : 'စတော့အဝင် မှတ်တမ်းတင်မည်'),
      ),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    final type = widget.mode == StockMovementMode.stockOut
        ? StockMovementType.stockOut
        : StockMovementType.stockIn;
    final saved = await Navigator.of(context).push<StockSubmissionResult>(MaterialPageRoute(
        builder: (_) => StockMovementFormScreen(
              type: type,
              repository: _repository,
              offlineSync: _offlineSync,
            )));
    if (!mounted || saved == null) return;
    setState(_reload);
    if (saved.queued) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ချိတ်ဆက်မှု ပြန်ရသောအခါ စတော့မှတ်တမ်းကို အလိုအလျောက် ပို့ပါမည်')),
      );
    }
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final isIn = movement.type == StockMovementType.stockIn;
    final color = isIn ? AppColors.forestGreen : AppColors.gold;
    final typeLabel =
        isIn ? 'စတော့အဝင်' : movement.stockOutType?.label ?? 'စတော့အထွက်';
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
              backgroundColor: color.withValues(alpha: .12),
              child: Icon(
                  isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                  color: color)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(movement.product.name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('$typeLabel • ${_date(movement.transactionDate)}',
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 12)),
                const SizedBox(height: 3),
                Text(
                    '${_kg(movement.packaging.weightKg)} × ${movement.packageCount} ထုပ် = ${_kg(movement.quantityKg)}',
                    style: const TextStyle(fontSize: 12))
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(movement.createdBy,
                style:
                    const TextStyle(color: AppColors.mutedText, fontSize: 11)),
            if (movement.amount != null)
              Text(_money(movement.amount!),
                  style: const TextStyle(
                      color: AppColors.forestGreen,
                      fontWeight: FontWeight.w800))
          ]),
        ],
      ),
    );
  }
}

class StockMovementFormScreen extends StatefulWidget {
  const StockMovementFormScreen({required this.type, required this.repository, required this.offlineSync, super.key});

  final StockMovementType type;
  final StockMovementsRepository repository;
  final OfflineSyncService offlineSync;

  @override
  State<StockMovementFormScreen> createState() =>
      _StockMovementFormScreenState();
}

class _StockMovementFormScreenState extends State<StockMovementFormScreen> {
  late Future<List<Product>> _productsFuture;
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  Product? _product;
  ProductPackaging? _packaging;
  StockOutType _stockOutType = StockOutType.sale;
  DateTime _transactionDate = DateTime.now();
  late final String _idempotencyKey;
  var _saving = false;

  bool get _isStockOut => widget.type == StockMovementType.stockOut;

  @override
  void initState() {
    super.initState();
    _productsFuture =
        widget.repository.productsRepository().list(date: _transactionDate);
    _idempotencyKey = 'mobile-${DateTime.now().microsecondsSinceEpoch}';
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(_isStockOut
              ? 'စတော့အထွက် မှတ်တမ်းတင်ရန်'
              : 'စတော့အဝင် မှတ်တမ်းတင်ရန်')),
      body: FutureBuilder<List<Product>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const AppLoadingIndicator();
          if (snapshot.hasError)
            return AppErrorState(
                onRetry: () => setState(() => _productsFuture =
                    widget.repository.productsRepository().list()));
          final products = (snapshot.data ?? const <Product>[])
              .where((product) => product.isActive)
              .toList();
          if (products.isEmpty)
            return const AppEmptyState(
                title: 'ထုတ်ကုန် မရှိပါ',
                message: 'ထုတ်ကုန်စာရင်းကို အရင်ပြင်ဆင်ပါ');
          return ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: [_buildForm(products)]);
        },
      ),
    );
  }

  Widget _buildForm(List<Product> products) {
    final packaging =
        _product?.packaging.where((item) => item.isActive).toList() ??
            const <ProductPackaging>[];
    final available = _packaging?.packageCount ?? 0;
    final quantity = int.tryParse(_quantityController.text) ?? 0;
    final totalKg = (_packaging?.weightKg ?? 0) * quantity;
    final amount = _stockOutType == StockOutType.sale &&
            _packaging?.sellingPricePerKg != null
        ? quantity * _packaging!.sellingPricePerKg!
        : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DropdownButtonFormField<Product>(
          value: _product,
          decoration: const InputDecoration(
              labelText: 'ထုတ်ကုန်', prefixIcon: Icon(Icons.eco_outlined)),
          items: products
              .map((product) =>
                  DropdownMenuItem(value: product, child: Text(product.name)))
              .toList(),
          onChanged: _saving
              ? null
              : (value) => setState(() {
                    _product = value;
                    _packaging = null;
                  })),
      const SizedBox(height: 14),
      DropdownButtonFormField<ProductPackaging>(
          value: packaging.contains(_packaging) ? _packaging : null,
          decoration: const InputDecoration(
              labelText: 'ထုပ်ပိုးအရွယ်အစား',
              prefixIcon: Icon(Icons.inventory_2_outlined)),
          items: packaging
              .map((item) => DropdownMenuItem(
                  value: item,
                  child: Text(
                      '${_kg(item.weightKg)} • လက်ကျန် ${item.packageCount} ထုပ်')))
              .toList(),
          onChanged:
              _saving ? null : (value) => setState(() => _packaging = value)),
      const SizedBox(height: 14),
      TextField(
          controller: _quantityController,
          keyboardType: TextInputType.number,
          enabled: !_saving,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              labelText: 'ထုပ်အရေအတွက်',
              prefixIcon: const Icon(Icons.numbers),
              helperText: _isStockOut && _packaging != null
                  ? 'ရရှိနိုင်သော လက်ကျန်: $available ထုပ် (${_kg(available * _packaging!.weightKg)})'
                  : null)),
      if (_isStockOut) ...[
        const SizedBox(height: 14),
        DropdownButtonFormField<StockOutType>(
            value: _stockOutType,
            decoration: const InputDecoration(
                labelText: 'စတော့အထွက် အမျိုးအစား',
                prefixIcon: Icon(Icons.category_outlined)),
            items: StockOutType.values
                .map((type) =>
                    DropdownMenuItem(value: type, child: Text(type.label)))
                .toList(),
            onChanged: _saving
                ? null
                : (value) =>
                    setState(() => _stockOutType = value ?? StockOutType.sale)),
      ],
      const SizedBox(height: 14),
      ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined,
              color: AppColors.forestGreen),
          title: const Text('လုပ်ဆောင်သည့် ရက်စွဲ'),
          subtitle: Text(_date(_transactionDate)),
          trailing: const Icon(Icons.chevron_right),
          onTap: _saving ? null : _pickDate),
      const SizedBox(height: 6),
      AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('စုစုပေါင်း အလေးချိန်',
            style: const TextStyle(color: AppColors.mutedText)),
        const SizedBox(height: 5),
        Text(_kg(totalKg),
            style: const TextStyle(
                fontSize: 22,
                color: AppColors.forestGreen,
                fontWeight: FontWeight.w900)),
        if (_isStockOut && _stockOutType == StockOutType.sale) ...[
          const SizedBox(height: 8),
          Text(
              _packaging?.sellingPricePerKg == null
                  ? 'ရောင်းဈေး မသတ်မှတ်ရသေးပါ'
              : 'ရောင်းဈေး ${_money(_packaging!.sellingPricePerKg!)} / ထုပ်',
              style: TextStyle(
                  color: _packaging?.sellingPricePerKg == null
                      ? AppColors.danger
                      : AppColors.mutedText)),
          if (amount != null)
            Text('စုစုပေါင်းငွေ ${_money(amount)}',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))
        ]
      ])),
      const SizedBox(height: 14),
      TextField(
          controller: _noteController,
          maxLines: 3,
          enabled: !_saving,
          decoration: const InputDecoration(
              labelText: 'မှတ်ချက် / အကြောင်းပြချက်',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_outlined))),
      const SizedBox(height: 20),
      SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
              onPressed: _saving ? null : () => _save(totalKg),
              icon: const Icon(Icons.save_outlined),
              label:
                  Text(_saving ? 'သိမ်းဆည်းနေပါသည်...' : 'မှတ်တမ်း သိမ်းမည်'))),
    ]);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDate: _transactionDate);
    if (picked != null && mounted) {
      setState(() {
        _transactionDate = picked;
        _product = null;
        _packaging = null;
        _productsFuture =
            widget.repository.productsRepository().list(date: picked);
      });
    }
  }

  Future<void> _save(double totalKg) async {
    final packageCount = int.tryParse(_quantityController.text.trim());
    if (_product == null ||
        _packaging == null ||
        packageCount == null ||
        packageCount < 1) {
      _showMessage(
          'ထုတ်ကုန်၊ ထုပ်ပိုးအရွယ်အစားနှင့် ထုပ်အရေအတွက်ကို မှန်ကန်စွာ ဖြည့်ပါ');
      return;
    }
    if (_isStockOut && packageCount > _packaging!.packageCount) {
      _showMessage('ရရှိနိုင်သော လက်ကျန်ထက် ပို၍ ထုတ်မရပါ');
      return;
    }
    if (_isStockOut &&
        _stockOutType == StockOutType.sale &&
        _packaging!.sellingPricePerKg == null) {
      _showMessage('ဤထုပ်ပိုးအရွယ်အစားအတွက် ရောင်းဈေး မသတ်မှတ်ရသေးပါ');
      return;
    }
    if (_isStockOut &&
        _stockOutType != StockOutType.sale &&
        _noteController.text.trim().isEmpty) {
      _showMessage('ရောင်းချမှုမဟုတ်သော အထွက်အတွက် မှတ်ချက် ဖြည့်ရန်လိုပါသည်');
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await widget.offlineSync.submit(
          type: widget.type,
          product: _product!,
          packaging: _packaging!,
          packageCount: packageCount,
          transactionDate: _transactionDate,
          stockOutType: _isStockOut ? _stockOutType : null,
          note: _noteController.text,
          idempotencyKey: _idempotencyKey);
      if (mounted) Navigator.of(context).pop(result);
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('ဆာဗာနှင့် ချိတ်ဆက်၍ မရပါ');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

String _kg(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} kg';
String _money(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} ကျပ်';
String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';

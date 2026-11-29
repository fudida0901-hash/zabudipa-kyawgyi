import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/widgets/app_state_view.dart';
import '../data/products_repository.dart';
import '../domain/product.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({required this.isBoss, this.realtime, super.key});

  final bool isBoss;
  final RealtimeClient? realtime;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late final ProductsRepository _repository;
  final _searchController = TextEditingController();
  late Future<List<Product>> _productsFuture;
  StreamSubscription<RealtimeEvent>? _realtimeEvents;

  @override
  void initState() {
    super.initState();
    _repository = ProductsRepository(ApiClient());
    _reload();
    _realtimeEvents = widget.realtime?.events.listen((event) {
      if (event.name == 'stock.changed' && mounted) setState(_reload);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _realtimeEvents?.cancel();
    super.dispose();
  }

  void _reload() {
    _productsFuture = _repository.list(search: _searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ထုတ်ကုန်စာရင်း')),
      body: FutureBuilder<List<Product>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoadingIndicator();
          }
          if (snapshot.hasError) {
            return AppErrorState(onRetry: () => setState(_reload));
          }
          final products = snapshot.data ?? const <Product>[];
          return RefreshIndicator(
            color: AppColors.forestGreen,
            onRefresh: () async => setState(_reload),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                AppSearchField(
                    controller: _searchController,
                    onChanged: (_) => setState(_reload)),
                const SizedBox(height: 14),
                Text('${products.length} မျိုး',
                    style: const TextStyle(
                        color: AppColors.mutedText,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (products.isEmpty)
                  const AppCard(
                      child: AppEmptyState(
                          title: 'ထုတ်ကုန် မရှိပါ',
                          message: 'ရှာဖွေမှုနှင့် ကိုက်ညီသော ထုတ်ကုန် မတွေ့ပါ',
                          icon: Icons.inventory_2_outlined))
                else
                  ...products.map((product) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ProductTile(
                          product: product,
                          isBoss: widget.isBoss,
                          onTap: () => _openDetails(product, widget.isBoss)))),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openDetails(Product product, bool isBoss) async {
    final updated = await Navigator.of(context).push<Product>(MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(
            product: product, isBoss: isBoss, repository: _repository)));
    if (updated != null && mounted) setState(_reload);
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile(
      {required this.product, required this.isBoss, required this.onTap});

  final Product product;
  final bool isBoss;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                  backgroundColor: AppColors.paleGreen,
                  child:
                      Icon(Icons.eco_outlined, color: AppColors.forestGreen)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(product.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(_packagingSummary(product),
                        style: const TextStyle(
                            color: AppColors.mutedText, fontSize: 12)),
                    const SizedBox(height: 3),
                    Text(
                        '${_kg(product.totalStockKg)} • ${product.totalPackageCount} ထုပ်',
                        style: const TextStyle(fontWeight: FontWeight.w700))
                  ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Icon(
                    product.isActive
                        ? Icons.chevron_right_rounded
                        : Icons.pause_circle_outline,
                    color: product.isActive
                        ? AppColors.forestGreen
                        : AppColors.mutedText),
                if (isBoss)
                  Text(product.isActive ? 'အသုံးပြုနေ' : 'ပိတ်ထား',
                      style: TextStyle(
                          color: product.isActive
                              ? AppColors.forestGreen
                              : AppColors.mutedText,
                          fontSize: 11)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen(
      {required this.product,
      required this.isBoss,
      required this.repository,
      super.key});

  final Product product;
  final bool isBoss;
  final ProductsRepository repository;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late Product _product;
  late final TextEditingController _reorderController;
  late final Map<String, TextEditingController> _packageControllers;
  late final Map<String, TextEditingController> _thresholdControllers;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _reorderController =
        TextEditingController(text: _format(_product.reorderLevelKg));
    _packageControllers = {
      for (final item in _product.packaging)
        item.id: TextEditingController(text: item.packageCount.toString())
    };
    _thresholdControllers = {
      for (final item in _product.packaging)
        item.id: TextEditingController(text: _format(item.reorderLevelKg))
    };
  }

  @override
  void dispose() {
    _reorderController.dispose();
    for (final controller in _packageControllers.values) {
      controller.dispose();
    }
    for (final controller in _thresholdControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_product.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          AppCard(
              child: Column(children: [
            const Icon(Icons.eco_rounded,
                color: AppColors.forestGreen, size: 56),
            const SizedBox(height: 8),
            Text(_product.name,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
                'စုစုပေါင်း ${_kg(_product.totalStockKg)} • ${_product.totalPackageCount} ထုပ်',
                style: const TextStyle(color: AppColors.mutedText))
          ])),
          const SizedBox(height: 16),
          const Text('ထုပ်ပိုးမှု အရွယ်အစားများ',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          ..._product.packaging.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined,
                        color: AppColors.gold),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text('${_kg(item.weightKg)} ထုပ်ပိုး',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700))),
                    if (widget.isBoss)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 70,
                            child: TextField(
                              controller: _packageControllers[item.id],
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                  labelText: 'ထုပ်', isDense: true),
                              enabled: !_saving,
                            ),
                          ),
                          Text(
                              item.sellingPricePerKg == null
                                  ? 'ဈေး မသတ်မှတ်ရသေး'
                                  : '${_format(item.sellingPricePerKg!)} ကျပ်/ထုပ်',
                              style: const TextStyle(
                                  color: AppColors.mutedText, fontSize: 11)),
                          const SizedBox(height: 5),
                          SizedBox(
                            width: 92,
                            child: TextField(
                              controller: _thresholdControllers[item.id],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                  labelText: 'သတိပေး kg', isDense: true),
                              enabled: !_saving,
                            ),
                          ),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${item.packageCount} ထုပ်',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          Text(
                              item.sellingPricePerKg == null
                                  ? 'ဈေး မသတ်မှတ်ရသေး'
                                  : '${_format(item.sellingPricePerKg!)} ကျပ်/ထုပ်',
                              style: const TextStyle(
                                  color: AppColors.mutedText, fontSize: 11)),
                        ],
                      ),
                    const SizedBox(width: 10),
                    Text(_kg(item.stockKg),
                        style: const TextStyle(
                            color: AppColors.forestGreen,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('လက်ကျန်နည်း သတ်မှတ်ချက်',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                    '${_kg(_product.reorderLevelKg)} အောက်ရောက်လျှင် သတိပေးမည်',
                    style: const TextStyle(color: AppColors.mutedText))
              ])),
          if (widget.isBoss) ...[
            const SizedBox(height: 18),
            AppCard(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('ထုတ်ကုန် အသုံးပြုနေသည်',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text(
                        'Staff များမြင်နိုင်မှုကို ထိန်းချုပ်ပါ',
                        style: TextStyle(color: AppColors.mutedText)),
                    value: _product.isActive,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() =>
                            _product = _product.copyWith(isActive: value)),
                  ),
                  TextField(
                    controller: _reorderController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'သတိပေးမည့် လက်ကျန် (kg)',
                        prefixIcon: Icon(Icons.warning_amber_rounded)),
                    enabled: !_saving,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_saving
                              ? 'သိမ်းဆည်းနေပါသည်...'
                              : 'ပြင်ဆင်ချက် သိမ်းမည်'))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final reorder = double.tryParse(_reorderController.text.trim());
    if (reorder == null || reorder < 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('သတိပေးမည့် လက်ကျန်ကို မှန်ကန်စွာ ဖြည့်ပါ')));
      return;
    }
    setState(() => _saving = true);
    try {
      var updated = await widget.repository.updateProduct(_product,
          isActive: _product.isActive, reorderLevelKg: reorder);
      for (final item in updated.packaging) {
        final packageCount = int.tryParse(
            _packageControllers[item.id]?.text.trim() ??
                '${item.packageCount}');
        if (packageCount == null || packageCount < 0) {
          throw const FormatException('Invalid package count');
        }
        final threshold = double.tryParse(
            _thresholdControllers[item.id]?.text.trim() ??
                '${item.reorderLevelKg}');
        if (threshold == null || threshold < 0) {
          throw const FormatException('Invalid low-stock threshold');
        }
        updated = await widget.repository.updatePackaging(updated,
            packagingId: item.id,
            packageCount: packageCount,
            reorderLevelKg: threshold);
      }
      if (mounted) {
        Navigator.of(context).pop(updated);
      }
    } on FormatException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('ထုပ်အရေအတွက်ကို ၀ နှင့်အထက် မှန်ကန်စွာ ဖြည့်ပါ')));
      }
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

String _packagingSummary(Product product) =>
    product.packaging.map((item) => _kg(item.weightKg)).join(' နှင့် ');
String _kg(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} kg';
String _format(double value) => value == value.truncateToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

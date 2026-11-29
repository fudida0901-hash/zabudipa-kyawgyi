import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../../core/widgets/summary_card.dart';
import '../data/reports_repository.dart';
import '../domain/report.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({this.showAppBar = true, super.key});

  final bool showAppBar;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final ReportsRepository _repository;
  late Future<ReportData> _reportFuture;
  var _monthly = false;
  DateTime _selectedDate = DateTime.now();
  var _exporting = false;

  @override
  void initState() {
    super.initState();
    _repository = ReportsRepository(ApiClient());
    _reload();
  }

  void _reload() {
    _reportFuture = _monthly
        ? _repository.monthly(_selectedDate)
        : _repository.daily(_selectedDate);
  }

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<ReportData>(
      future: _reportFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const AppLoadingIndicator();
        }
        if (snapshot.hasError) {
          return AppErrorState(onRetry: () => setState(_reload));
        }
        final report = snapshot.data;
        if (report == null) {
          return AppErrorState(onRetry: () => setState(_reload));
        }
        return RefreshIndicator(
          color: AppColors.forestGreen,
          onRefresh: () async => setState(_reload),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: false,
                      label: Text('နေ့စဉ်'),
                      icon: Icon(Icons.today_outlined)),
                  ButtonSegment(
                      value: true,
                      label: Text('လစဉ်'),
                      icon: Icon(Icons.calendar_month_outlined)),
                ],
                selected: {_monthly},
                onSelectionChanged: (selection) => setState(() {
                  _monthly = selection.first;
                  _reload();
                }),
              ),
              const SizedBox(height: 14),
              _PeriodSelector(
                  date: _selectedDate, monthly: _monthly, onTap: _pickDate),
              const SizedBox(height: 16),
              _summary(report),
              const SizedBox(height: 20),
              _ExportBar(enabled: !_exporting, onExport: _export),
              const SizedBox(height: 22),
              const _Heading('ထုတ်ကုန် ခွဲခြမ်းစိတ်ဖြာမှု'),
              const SizedBox(height: 10),
              ...report.products.map((product) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ProductReportCard(product: product),
                  )),
              if (report.isMonthly) ...[
                const SizedBox(height: 12),
                const _Heading('နေ့စဉ် အကျဉ်းချုပ်'),
                const SizedBox(height: 10),
                _DailySummaryCard(items: report.dailySummaries),
              ],
              const SizedBox(height: 22),
              const _Heading('စျေးနှုန်း မှတ်တမ်း'),
              const SizedBox(height: 10),
              _PriceHistoryCard(items: report.priceHistory),
              const SizedBox(height: 22),
              const _Heading('လုပ်ဆောင်မှု မှတ်တမ်း'),
              const SizedBox(height: 10),
              _TransactionsCard(items: report.transactions),
            ],
          ),
        );
      },
    );
    return widget.showAppBar
        ? Scaffold(
            appBar: AppBar(title: const Text('အစီရင်ခံစာများ')),
            body: content,
          )
        : content;
  }

  Widget _summary(ReportData report) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.25,
        children: [
          SummaryCard(
              label: 'စတော့အဝင်',
              value: '${_number(report.stockIn.quantityKg)} kg',
              icon: Icons.south_west_rounded,
              accent: AppColors.forestGreen),
          SummaryCard(
              label: 'စတော့အထွက်',
              value: '${_number(report.stockOut.quantityKg)} kg',
              icon: Icons.north_east_rounded,
              accent: AppColors.gold),
          SummaryCard(
              label: 'ရောင်းအား',
              value: _money(report.salesRevenue),
              icon: Icons.payments_outlined,
              accent: AppColors.forestGreen),
          SummaryCard(
              label: 'လက်ရှိလက်ကျန်',
              value: '${_number(report.currentInventoryKg)} kg',
              icon: Icons.inventory_2_outlined,
              accent: AppColors.gold),
        ],
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _selectedDate,
      helpText: _monthly ? 'လကို ရွေးပါ' : 'ရက်စွဲ ရွေးပါ',
    );
    if (picked != null && mounted)
      setState(() {
        _selectedDate = picked;
        _reload();
      });
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final bytes = await _repository.export(
          monthly: _monthly, format: format, date: _selectedDate);
      final directory = await getTemporaryDirectory();
      final label = _monthly
          ? '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}'
          : '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      final file = File('${directory.path}/tea_report_$label.$format');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)], text: 'လက်ဖက်စတော့ အစီရင်ခံစာ'));
    } on ApiException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('အစီရင်ခံစာ ဖိုင်ပြုလုပ်၍ မရပါ')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector(
      {required this.date, required this.monthly, required this.onTap});
  final DateTime date;
  final bool monthly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
          child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(
            backgroundColor: AppColors.paleGreen,
            child:
                Icon(Icons.date_range_outlined, color: AppColors.forestGreen)),
        title: Text(monthly ? 'အစီရင်ခံမည့်လ' : 'အစီရင်ခံမည့်ရက်',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(monthly
            ? '${date.year}-${date.month.toString().padLeft(2, '0')}'
            : _date(date)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ));
}

class _ExportBar extends StatelessWidget {
  const _ExportBar({required this.enabled, required this.onExport});
  final bool enabled;
  final ValueChanged<String> onExport;

  @override
  Widget build(BuildContext context) => AppCard(
          child: Row(children: [
        const Icon(Icons.file_download_outlined, color: AppColors.forestGreen),
        const SizedBox(width: 10),
        const Expanded(
            child: Text('အစီရင်ခံစာ ထုတ်ယူရန်',
                style: TextStyle(fontWeight: FontWeight.w800))),
        SizedBox(
          width: 72,
          child: OutlinedButton(
              onPressed: enabled ? () => onExport('pdf') : null,
              child: const Text('PDF')),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 78,
          child: FilledButton(
              onPressed: enabled ? () => onExport('xlsx') : null,
              child: const Text('Excel')),
        ),
      ]));
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900));
}

class _ProductReportCard extends StatelessWidget {
  const _ProductReportCard({required this.product});
  final ReportProduct product;

  @override
  Widget build(BuildContext context) => AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CircleAvatar(
              backgroundColor: AppColors.paleGreen,
              child: Icon(Icons.eco_outlined, color: AppColors.forestGreen)),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(product.productName,
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                Text(product.sku,
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 12))
              ])),
          Text('${_number(product.currentStockKg)} kg',
              style: const TextStyle(
                  color: AppColors.forestGreen, fontWeight: FontWeight.w900)),
        ]),
        const Divider(height: 20),
        Wrap(spacing: 12, runSpacing: 6, children: [
          _Metric('လက်ကျန်ထုပ်', '${product.currentPackageCount}'),
          _Metric('အဝင်', '${_number(product.stockInKg)} kg'),
          _Metric('အထွက်', '${_number(product.stockOutKg)} kg'),
          _Metric('ရောင်းအား', _money(product.salesRevenue)),
        ]),
        const SizedBox(height: 12),
        ...product.packaging.map((pack) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
                '${_number(pack.weightKg)} kg • လက်ကျန် ${pack.currentPackageCount} ထုပ် • အဝင် ${_number(pack.stockInKg)} kg • အထွက် ${_number(pack.stockOutKg)} kg',
                style: const TextStyle(
                    color: AppColors.mutedText, fontSize: 12)))),
      ]));
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(color: AppColors.mutedText, fontSize: 11)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800))
      ]);
}

class _DailySummaryCard extends StatelessWidget {
  const _DailySummaryCard({required this.items});
  final List<DailySummary> items;
  @override
  Widget build(BuildContext context) => AppCard(
      child: Column(
          children: items
              .map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    SizedBox(
                        width: 78,
                        child: Text(_date(item.date),
                            style: const TextStyle(fontSize: 12))),
                    Expanded(
                        child: Text('အဝင် ${_number(item.stockInKg)} kg',
                            style: const TextStyle(
                                color: AppColors.forestGreen, fontSize: 12))),
                    Expanded(
                        child: Text('အထွက် ${_number(item.stockOutKg)} kg',
                            style: const TextStyle(
                                color: AppColors.gold, fontSize: 12))),
                    Text(_money(item.salesRevenue),
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700))
                  ])))
              .toList()));
}

class _PriceHistoryCard extends StatelessWidget {
  const _PriceHistoryCard({required this.items});
  final List<ReportPriceHistory> items;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty)
      return const AppCard(
          child: Text('ရွေးချယ်ထားသောကာလအတွင်း စျေးနှုန်းပြောင်းလဲမှု မရှိပါ',
              style: TextStyle(color: AppColors.mutedText)));
    return AppCard(
        child: Column(
            children: items
                .map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              '${item.productName} • ${_number(item.packagingWeightKg)} kg')),
                      Text('${_money(item.sellingPricePerKg)} / ထုပ်',
                          style: const TextStyle(
                              color: AppColors.forestGreen,
                              fontWeight: FontWeight.w700))
                    ])))
                .toList()));
  }
}

class _TransactionsCard extends StatelessWidget {
  const _TransactionsCard({required this.items});
  final List<ReportTransaction> items;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const AppCard(
          child: Text('လုပ်ဆောင်မှု မှတ်တမ်း မရှိသေးပါ',
              style: TextStyle(color: AppColors.mutedText)));
    }
    return AppCard(
      child: Column(
        children: items.take(20).map((item) {
          final icon = item.type == 'STOCK_IN'
              ? Icons.south_west_rounded
              : item.type == 'SALE'
                  ? Icons.payments_outlined
                  : Icons.north_east_rounded;
          final color =
              item.type == 'STOCK_IN' ? AppColors.forestGreen : AppColors.gold;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: color),
            title: Text(item.productName ?? 'ရောင်းချမှု',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
                '${_date(item.transactionDate)} • ${item.staffName} • ${_number(item.quantityKg ?? 0)} kg'),
            trailing: item.amount == null
                ? null
                : Text(_money(item.amount!),
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800)),
          );
        }).toList(),
      ),
    );
  }
}

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';
String _number(double value) => value == value.truncateToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);
String _money(double value) => '${_number(value)} ကျပ်';

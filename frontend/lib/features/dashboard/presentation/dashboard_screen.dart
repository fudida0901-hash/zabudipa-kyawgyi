import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app.dart';
import '../../../core/network/api_client.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../../../core/widgets/summary_card.dart';
import '../../price_management/presentation/price_management_screen.dart';
import '../../products/presentation/products_screen.dart';
import '../../reports/presentation/reports_screen.dart';
import '../../staff_management/presentation/staff_management_screen.dart';
import '../../stock_movements/presentation/stock_movements_screen.dart';
import '../data/dashboard_repository.dart';
import '../domain/dashboard_data.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({required this.onOpenInventory, required this.realtime, super.key});

  final VoidCallback onOpenInventory;
  final RealtimeClient realtime;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardRepository _repository;
  late Future<DashboardData> _dashboardFuture;
  late final StreamSubscription<RealtimeEvent> _realtimeEvents;

  @override
  void initState() {
    super.initState();
    _repository = DashboardRepository(ApiClient());
    _reload();
    _realtimeEvents = widget.realtime.events.listen((event) {
      if (event.name == 'stock.changed' || event.name == 'price.changed') {
        if (mounted) setState(_reload);
      }
    });
  }

  @override
  void dispose() {
    _realtimeEvents.cancel();
    super.dispose();
  }

  void _reload() => _dashboardFuture = _repository.fetch();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DashboardData>(
      future: _dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const AppLoadingIndicator();
        if (snapshot.hasError)
          return AppErrorState(onRetry: () => setState(_reload));

        final dashboard = snapshot.data;
        if (dashboard == null)
          return AppErrorState(onRetry: () => setState(_reload));
        return RefreshIndicator(
          color: AppColors.forestGreen,
          onRefresh: () async => setState(_reload),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              _GreetingHeader(isBoss: dashboard.isBoss),
              const SizedBox(height: 20),
              _SummarySection(data: dashboard),
              const SizedBox(height: 22),
              const _SectionHeading(title: 'အမြန်လုပ်ဆောင်ရန်'),
              const SizedBox(height: 10),
              _QuickActions(
                  actions: dashboard.quickActions,
                  isBoss: dashboard.isBoss,
                  realtime: widget.realtime,
                  onRefresh: () {
                    if (mounted) setState(_reload);
                  },
                  onOpenInventory: widget.onOpenInventory),
              if (dashboard.isBoss) ...[
                const SizedBox(height: 22),
                const _SectionHeading(title: 'လတ်တလော လုပ်ဆောင်ချက်များ'),
                const SizedBox(height: 10),
                _TransactionList(transactions: dashboard.recentTransactions),
                const SizedBox(height: 22),
                const _SectionHeading(title: 'လက်ကျန်နည်း သတိပေးချက်'),
                const SizedBox(height: 10),
                _LowStockList(alerts: dashboard.lowStockAlerts),
              ] else ...[
                const SizedBox(height: 22),
                const _SectionHeading(
                    title: 'ကျွန်ုပ်၏ လတ်တလော လုပ်ဆောင်ချက်များ'),
                const SizedBox(height: 10),
                _TransactionList(transactions: dashboard.recentActivities),
                const SizedBox(height: 22),
                const _SectionHeading(title: 'အသိပေးချက်များ'),
                const SizedBox(height: 10),
                _NotificationList(notifications: dashboard.notifications),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.isBoss});

  final bool isBoss;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).user;
    return Row(
      children: [
        const CircleAvatar(
            backgroundColor: AppColors.paleGreen,
            child: Icon(Icons.person_outline, color: AppColors.forestGreen)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('မင်္ဂလာပါ',
                  style: TextStyle(color: AppColors.mutedText)),
              const SizedBox(height: 3),
              Text(user?.fullName ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 17)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
              color: AppColors.paleGreen,
              borderRadius: BorderRadius.circular(20)),
          child: Text(isBoss ? 'BOSS' : 'STAFF',
              style: const TextStyle(
                  color: AppColors.forestGreen,
                  fontWeight: FontWeight.w800,
                  fontSize: 12)),
        ),
      ],
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final summary = data.summary;
    final cards = <Widget>[
      SummaryCard(
          label: 'လက်ရှိ စတော့',
          value: _kg(summary.currentInventoryKg),
          icon: Icons.inventory_2_outlined,
          accent: AppColors.forestGreen),
      SummaryCard(
          label: 'ထုပ်ပိုး အရေအတွက်',
          value: '${summary.packageCount} ခု',
          icon: Icons.inventory_outlined,
          accent: AppColors.gold),
      if (data.isBoss) ...[
        SummaryCard(
            label: 'ယနေ့ စတော့အဝင်',
            value: _kg(summary.stockReceivedKg ?? 0),
            icon: Icons.south_west_rounded,
            accent: AppColors.forestGreen),
        SummaryCard(
            label: 'ယနေ့ စတော့အထွက်',
            value: _kg(summary.stockIssuedKg ?? 0),
            icon: Icons.north_east_rounded,
            accent: AppColors.gold),
        SummaryCard(
            label: 'ယနေ့ ရောင်းအား',
            value: _money(summary.salesRevenue ?? 0),
            icon: Icons.payments_outlined,
            accent: AppColors.forestGreen),
      ],
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.28),
      itemBuilder: (_, index) => cards[index],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(title,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800));
}

class _QuickActions extends StatelessWidget {
  const _QuickActions(
      {required this.actions,
      required this.isBoss,
      required this.realtime,
      required this.onRefresh,
      required this.onOpenInventory});

  final List<String> actions;
  final bool isBoss;
  final RealtimeClient realtime;
  final VoidCallback onRefresh;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.5),
      itemBuilder: (context, index) {
        final action = _actionDefinition(actions[index]);
        return _QuickAction(
            icon: action.icon,
            label: action.label,
            color: action.color,
            onTap: () => _open(context, action.key));
      },
    );
  }

  _DashboardAction _actionDefinition(String key) {
    return switch (key) {
      'PRODUCTS' => const _DashboardAction('PRODUCTS', 'ထုတ်ကုန်များ',
          Icons.inventory_2_outlined, AppColors.forestGreen),
      'STOCK_IN' => const _DashboardAction(
          'STOCK_IN', 'စတော့အဝင်', Icons.south_west_rounded, AppColors.gold),
      'STOCK_OUT' => const _DashboardAction('STOCK_OUT', 'စတော့အထွက်',
          Icons.north_east_rounded, AppColors.forestGreen),
      'INVENTORY' => const _DashboardAction('INVENTORY', 'လက်ကျန်စတော့',
          Icons.warehouse_outlined, AppColors.gold),
      'DAILY_PRICES' => const _DashboardAction(
          'DAILY_PRICES',
          'နေ့စဉ်စျေးနှုန်း',
          Icons.price_change_outlined,
          AppColors.forestGreen),
      'REPORTS' => const _DashboardAction(
          'REPORTS', 'အစီရင်ခံစာ', Icons.assessment_outlined, AppColors.gold),
      'STAFF' => const _DashboardAction(
          'STAFF', 'ဝန်ထမ်းများ', Icons.groups_outlined, AppColors.forestGreen),
      _ => _DashboardAction(
          key, key, Icons.grid_view_rounded, AppColors.forestGreen),
    };
  }

  Future<void> _open(BuildContext context, String key) async {
    switch (key) {
      case 'INVENTORY':
        onOpenInventory();
        return;
      case 'PRODUCTS':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ProductsScreen(isBoss: isBoss, realtime: realtime)));
        onRefresh();
        return;
      case 'STOCK_IN':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StockMovementsScreen(mode: StockMovementMode.stockIn, realtime: realtime)));
        onRefresh();
        return;
      case 'STOCK_OUT':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StockMovementsScreen(mode: StockMovementMode.stockOut, realtime: realtime)));
        onRefresh();
        return;
      case 'DAILY_PRICES':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => PriceManagementScreen(realtime: realtime)));
        onRefresh();
        return;
      case 'REPORTS':
        await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ReportsScreen()));
        onRefresh();
        return;
      case 'STAFF':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const StaffManagementScreen()));
        onRefresh();
        return;
    }
  }
}

class _DashboardAction {
  const _DashboardAction(this.key, this.label, this.icon, this.color);

  final String key;
  final String label;
  final IconData icon;
  final Color color;
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
      child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))
          ])));
}

class _TransactionList extends StatelessWidget {
  const _TransactionList({required this.transactions});

  final List<DashboardTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty)
      return const AppCard(
          child: AppEmptyState(
              title: 'ဒေတာ မရှိသေးပါ',
              message: 'စတော့နှင့် ရောင်းအား လုပ်ဆောင်ချက်များ ပေါ်လာပါမည်',
              icon: Icons.history_toggle_off));
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: transactions.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final transaction = transactions[index];
          final isSale = transaction.type == 'SALE';
          final isIn = transaction.type == 'STOCK_IN';
          final icon = isSale
              ? Icons.receipt_long_outlined
              : isIn
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded;
          final color = isSale
              ? AppColors.gold
              : isIn
                  ? AppColors.forestGreen
                  : AppColors.danger;
          final detail = isSale
              ? _money(transaction.amount ?? 0)
              : '${transaction.productName ?? ''} • ${_packageDetail(transaction)}${isIn ? '' : ' • ${_stockOutLabel(transaction.stockOutType)}'}';
          return ListTile(
              leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: .12),
                  child: Icon(icon, color: color, size: 19)),
              title: Text(
                  isSale
                      ? 'ရောင်းအား'
                      : isIn
                          ? 'စတော့အဝင်'
                          : 'စတော့အထွက်',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('$detail • ${_date(transaction.createdAt)}',
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 12)),
              trailing: Text(transaction.actorName,
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 11)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4));
        },
      ),
    );
  }
}

String _packageDetail(DashboardTransaction transaction) {
  final weight = transaction.packagingWeightKg;
  final packages = transaction.packageCount;
  if (weight != null && packages != null) {
    return '${_kg(weight)} × $packages ထုပ် = ${_kg(transaction.quantityKg ?? 0)}';
  }
  return _kg(transaction.quantityKg ?? 0);
}

String _stockOutLabel(String? type) => switch (type) {
      'SALE' => 'ရောင်းချမှု',
      'INTERNAL_USE' => 'အတွင်းသုံး',
      'DAMAGED_LOST' => 'ပျက်စီး / ပျောက်ဆုံး',
      'OTHER_ADJUSTMENT' => 'အခြားပြင်ဆင်မှု',
      _ => 'စတော့အထွက်',
    };

class _LowStockList extends StatelessWidget {
  const _LowStockList({required this.alerts});

  final List<LowStockAlert> alerts;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty)
      return const AppCard(
          child: AppEmptyState(
              title: 'သတိပေးချက် မရှိပါ',
              message: 'လက်ကျန်နည်းသော ထုတ်ကုန် မရှိသေးပါ',
              icon: Icons.check_circle_outline));
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: alerts.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, index) {
          final alert = alerts[index];
          return ListTile(
              leading: const CircleAvatar(
                  backgroundColor: AppColors.paleGold,
                  child:
                      Icon(Icons.warning_amber_rounded, color: AppColors.gold)),
              title: Text(alert.productName,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                  'လက်ကျန် ${_kg(alert.currentStockKg)} • သတ်မှတ်အနည်းဆုံး ${_kg(alert.reorderLevelKg)}',
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 12)));
        },
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({required this.notifications});

  final List<DashboardNotification> notifications;

  @override
  Widget build(BuildContext context) {
    if (notifications.isEmpty)
      return const AppCard(
          child: AppEmptyState(
              title: 'အသိပေးချက် မရှိပါ',
              message: 'အသစ်သော အသိပေးချက်များ ရှိလာပါမည်',
              icon: Icons.notifications_none_rounded));
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: notifications.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, index) => ListTile(
            leading: const Icon(Icons.notifications_active_outlined,
                color: AppColors.gold),
            title: Text(notifications[index].title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(notifications[index].message,
                style:
                    const TextStyle(color: AppColors.mutedText, fontSize: 12))),
      ),
    );
  }
}

String _kg(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} kg';

String _money(double value) =>
    '${value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2)} ကျပ်';

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';

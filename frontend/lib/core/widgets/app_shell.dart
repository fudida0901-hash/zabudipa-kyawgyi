import 'package:flutter/material.dart';

import '../../app.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/products/presentation/products_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/notifications/domain/notification_item.dart';
import '../../features/notifications/presentation/notification_center_screen.dart';
import '../../features/price_management/presentation/price_management_screen.dart';
import '../../features/stock_movements/presentation/stock_movements_screen.dart';
import '../realtime/realtime_client.dart';

class AppShell extends StatefulWidget {
  const AppShell({required this.realtime, super.key});

  final RealtimeClient realtime;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  var _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final user = AuthScope.of(context).user;
    final isBoss = user?.isBoss ?? false;
    final titles = <String>[
      'မူလစာမျက်နှာ',
      'လက်ကျန်စတော့',
      if (isBoss) 'အစီရင်ခံစာ',
      'ပရိုဖိုင်'
    ];
    final screens = <Widget>[
      DashboardScreen(
          realtime: widget.realtime,
          onOpenInventory: () => setState(() => _selectedIndex = 1)),
      ProductsScreen(isBoss: isBoss, realtime: widget.realtime),
      if (isBoss) const ReportsScreen(showAppBar: false),
      const ProfileScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex],
            style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
              tooltip: 'အသိပေးချက်များ',
              onPressed: () => _showNotifications(context),
              icon: const Icon(Icons.notifications_none_rounded)),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'မူလ'),
          const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'စတော့'),
          if (isBoss)
            const NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'အစီရင်ခံစာ'),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'ပရိုဖိုင်'),
        ],
      ),
    );
  }

  void _showNotifications(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => NotificationCenterScreen(
              realtime: widget.realtime,
              onOpen: _openNotification,
            )));
  }

  void _openNotification(BuildContext context, NotificationItem notification) {
    final route = notification.data['route'];
    if (route == 'stock_movements') {
      final movementType = notification.data['movementType'];
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => StockMovementsScreen(
                mode: movementType == 'OUT'
                    ? StockMovementMode.stockOut
                    : StockMovementMode.stockIn,
                realtime: widget.realtime,
              )));
    } else if (route == 'prices') {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PriceManagementScreen(realtime: widget.realtime)));
    } else if (route == 'reports') {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ReportsScreen()));
    } else {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProductsScreen(
                isBoss: AuthScope.of(context).user?.isBoss ?? false,
                realtime: widget.realtime,
              )));
    }
  }
}

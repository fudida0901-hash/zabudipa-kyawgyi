import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_state_view.dart';
import '../data/notifications_repository.dart';
import '../domain/notification_item.dart';

typedef NotificationOpenCallback = void Function(
    BuildContext context, NotificationItem notification);

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen(
      {required this.realtime, this.onOpen, super.key});

  final RealtimeClient realtime;
  final NotificationOpenCallback? onOpen;

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  late final NotificationsRepository _repository;
  late Future<List<NotificationItem>> _notificationsFuture;
  StreamSubscription<RealtimeEvent>? _events;
  var _filter = NotificationFilter.all;
  var _markingAll = false;

  @override
  void initState() {
    super.initState();
    _repository = NotificationsRepository(ApiClient());
    _reload();
    _events = widget.realtime.events.listen((event) {
      if (event.name == 'notification.created' && mounted) setState(_reload);
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  void _reload() => _notificationsFuture = _repository.list(_filter);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('အသိပေးချက်များ'),
          actions: [
            IconButton(
              tooltip: 'အသိပေးချက် ဆက်တင်များ',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      NotificationPreferencesScreen(repository: _repository))),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: SegmentedButton<NotificationFilter>(
                segments: const [
                  ButtonSegment(
                      value: NotificationFilter.all, label: Text('အားလုံး')),
                  ButtonSegment(
                      value: NotificationFilter.unread,
                      label: Text('မဖတ်ရသေး')),
                  ButtonSegment(
                      value: NotificationFilter.important,
                      label: Text('အရေးကြီး')),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) => setState(() {
                  _filter = selection.first;
                  _reload();
                }),
                showSelectedIcon: false,
              ),
            ),
            Expanded(
              child: FutureBuilder<List<NotificationItem>>(
                future: _notificationsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting)
                    return const AppLoadingIndicator();
                  if (snapshot.hasError)
                    return AppErrorState(onRetry: () => setState(_reload));
                  final notifications =
                      snapshot.data ?? const <NotificationItem>[];
                  if (notifications.isEmpty) {
                    return const AppEmptyState(
                        title: 'အသိပေးချက် မရှိသေးပါ',
                        message:
                            'စတော့၊ စျေးနှုန်းနှင့် အခြားစနစ်အသိပေးချက်များ ဤနေရာတွင် ပေါ်လာပါမည်',
                        icon: Icons.notifications_none_rounded);
                  }
                  return RefreshIndicator(
                    color: AppColors.forestGreen,
                    onRefresh: () async => setState(_reload),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      itemCount: notifications.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, index) => _NotificationCard(
                          notification: notifications[index],
                          onTap: () => _open(notifications[index])),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.forestGreen,
          foregroundColor: Colors.white,
          onPressed: _markingAll ? null : _markAllRead,
          icon: _markingAll
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.done_all_rounded),
          label: const Text('အားလုံး ဖတ်ပြီးပြီ'),
        ),
      );

  Future<void> _open(NotificationItem notification) async {
    try {
      if (!notification.isRead) await _repository.markRead(notification.id);
    } catch (_) {
      // The detail route is still useful while offline; it will be marked on
      // the next successful refresh.
    }
    if (!mounted) return;
    widget.onOpen?.call(context, notification);
    setState(_reload);
  }

  Future<void> _markAllRead() async {
    setState(() => _markingAll = true);
    try {
      await _repository.markAllRead();
      if (mounted) setState(_reload);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('အသိပေးချက်များကို ဖတ်ပြီးဟု မှတ်သား၍ မရပါ')));
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final NotificationItem notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = notification.priority == 'CRITICAL'
        ? AppColors.danger
        : notification.priority == 'IMPORTANT'
            ? AppColors.gold
            : AppColors.forestGreen;
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                  backgroundColor: accent.withValues(alpha: .12),
                  foregroundColor: accent,
                  child: Icon(notification.priority == 'CRITICAL'
                      ? Icons.warning_amber_rounded
                      : notification.type == 'LOW_STOCK'
                          ? Icons.inventory_2_outlined
                          : notification.type == 'PRICE_CHANGED'
                              ? Icons.sell_outlined
                              : Icons.notifications_none_rounded)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(notification.title,
                                style: TextStyle(
                                    fontWeight: notification.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w900))),
                        if (!notification.isRead)
                          Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                  color: AppColors.forestGreen,
                                  shape: BoxShape.circle)),
                      ]),
                      const SizedBox(height: 5),
                      Text(notification.message,
                          style: const TextStyle(color: AppColors.mutedText)),
                      const SizedBox(height: 7),
                      Text(_timestamp(notification.createdAt),
                          style: const TextStyle(
                              color: AppColors.mutedText, fontSize: 11)),
                    ]),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({required this.repository, super.key});

  final NotificationsRepository repository;

  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  late Future<List<NotificationPreference>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.preferences();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('အသိပေးချက် ဆက်တင်များ')),
        body: FutureBuilder<List<NotificationPreference>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const AppLoadingIndicator();
            if (snapshot.hasError)
              return AppErrorState(
                  onRetry: () => setState(
                      () => _future = widget.repository.preferences()));
            final items = snapshot.data ?? const <NotificationPreference>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const AppCard(
                    child: Text(
                        'အသိပေးချက်အမျိုးအစားအလိုက် အက်ပ်အတွင်းနှင့် Push အသိပေးချက်များကို သင်ကိုယ်တိုင် ထိန်းချုပ်နိုင်ပါသည်။',
                        style: TextStyle(color: AppColors.mutedText))),
                const SizedBox(height: 12),
                ...items.map((item) => _PreferenceCard(
                    preference: item,
                    repository: widget.repository,
                    onSaved: (updated) => setState(() => _future = Future.value(
                        items
                            .map((value) =>
                                value.type == updated.type ? updated : value)
                            .toList())))),
              ],
            );
          },
        ),
      );
}

class _PreferenceCard extends StatefulWidget {
  const _PreferenceCard(
      {required this.preference,
      required this.repository,
      required this.onSaved});

  final NotificationPreference preference;
  final NotificationsRepository repository;
  final ValueChanged<NotificationPreference> onSaved;

  @override
  State<_PreferenceCard> createState() => _PreferenceCardState();
}

class _PreferenceCardState extends State<_PreferenceCard> {
  late var _inApp = widget.preference.inAppEnabled;
  late var _push = widget.preference.pushEnabled;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_label(widget.preference.type),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('အက်ပ်အတွင်း'),
              value: _inApp,
              onChanged: (value) => _save(inApp: value)),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Push အသိပေးချက်'),
              value: _push,
              onChanged: (value) => _save(push: value)),
        ]),
      );

  Future<void> _save({bool? inApp, bool? push}) async {
    setState(() {
      _inApp = inApp ?? _inApp;
      _push = push ?? _push;
    });
    try {
      final updated = await widget.repository.updatePreference(
          widget.preference.type,
          inAppEnabled: _inApp,
          pushEnabled: _push);
      if (mounted) widget.onSaved(updated);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('အသိပေးချက် ဆက်တင်ကို မသိမ်းနိုင်ပါ')));
    }
  }
}

String _label(String type) => switch (type) {
      'LOW_STOCK' => 'လက်ကျန်နည်း သတိပေးချက်',
      'PRICE_CHANGED' => 'စျေးနှုန်း ပြောင်းလဲမှု',
      'STOCK_MOVEMENT' => 'စတော့ရွှေ့ပြောင်းမှု',
      _ => 'စနစ်အသိပေးချက်',
    };

String _timestamp(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}-${local.month.toString().padLeft(2, '0')}-${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

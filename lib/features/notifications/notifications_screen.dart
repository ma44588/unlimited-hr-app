import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/push.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';

bool isRead(Map n) => n['read'] == true || n['is_read'] == true;

IconData notifIcon(String? kind) => switch (kind) {
      'advance' => Icons.account_balance_wallet_outlined,
      'leave' => Icons.event_available_outlined,
      'attendance' => Icons.fingerprint_rounded,
      'payslip' => Icons.receipt_long_outlined,
      'permission' => Icons.timer_outlined,
      'attendance_fix' => Icons.edit_calendar_outlined,
      'expense' => Icons.receipt_outlined,
      'letter' => Icons.description_outlined,
      _ => Icons.notifications_none_rounded,
    };

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider);
    final unread = (list.valueOrNull ?? const []).where((n) => !isRead(n)).toList();
    return AuraPage(
      back: true,
      title: 'الإشعارات',
      subtitle: unread.isEmpty ? 'كل الإشعارات مقروءة' : '${unread.length} غير مقروء',
      actions: [
        if (unread.isNotEmpty)
          GlassButton(
            label: 'قراءة الكل',
            onTap: () async {
              try {
                await ref.read(apiProvider).post('/notifications/read', {'all': true});
              } catch (_) {}
              ref.invalidate(notificationsProvider);
            },
          ),
      ],
      onRefresh: () async => ref.invalidate(notificationsProvider),
      children: list.when(
        loading: () => [const LoadingCard()],
        error: (e, _) => [ErrorCard(e, onRetry: () => ref.invalidate(notificationsProvider))],
        data: (rows) => [
          ListCard(
            empty: 'مفيش إشعارات لسه. هيوصلك هنا رد الموارد البشرية على طلباتك.',
            children: [
              for (final n in rows)
                ListRow(
                  leading: Stack(clipBehavior: Clip.none, children: [
                    IconTile(icon: notifIcon(n['kind'] as String?)),
                    if (!isRead(n))
                      const Positioned(top: -2, left: -2, child: CircleAvatar(radius: 5, backgroundColor: Color(0xFFE0457B))),
                  ]),
                  title: '${n['title']}',
                  subtitle: [
                    if ('${n['body'] ?? ''}'.isNotEmpty) '${n['body']}',
                    if (parseDt(n['created_at']) != null) '${shortDate(parseDt(n['created_at'])!)} · ${time12(parseDt(n['created_at'])!)}',
                  ].join('\n'),
                  onTap: () async {
                    if (!isRead(n)) {
                      try {
                        await ref.read(apiProvider).post('/notifications/read', {
                          'ids': [n['id']]
                        });
                      } catch (_) {}
                      ref.invalidate(notificationsProvider);
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Checks the server for new notifications every 45 s and when the app comes back to the
/// foreground, and shows each new one as a system notification on the phone.
class NotificationWatcher extends ConsumerStatefulWidget {
  const NotificationWatcher({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<NotificationWatcher> createState() => _NotificationWatcherState();
}

class _NotificationWatcherState extends ConsumerState<NotificationWatcher> with WidgetsBindingObserver {
  Timer? _timer;
  StreamSubscription<Object?>? _push;
  static const _store = FlutterSecureStorage();
  static const _key = 'notif_last_seen_id';
  final _seen = <dynamic>{};
  int? _lastSeen; // highest notification id already announced on this phone

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppNotify.requestPermission();
    Push.register(ref.read(apiProvider)).whenComplete(() => _poll(announce: !Push.active));
    _push = Push.onForeground.listen((_) => _poll());
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => _poll());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _push?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // With real push the phone already showed what arrived while the app was closed.
    if (state == AppLifecycleState.resumed) _poll(announce: !Push.active);
  }

  Future<void> _poll({bool announce = true}) async {
    List<Map<String, dynamic>> rows;
    try {
      rows = await ref.read(apiProvider).fetchNotifications();
    } catch (_) {
      return;
    }
    _lastSeen ??= int.tryParse(await _store.read(key: _key) ?? '') ?? -1;
    int idOf(Map n) => n['id'] is int ? n['id'] as int : int.tryParse('${n['id']}'.split(':').last) ?? 0;
    // Announce every unread one this phone has not announced yet, also those that arrived while
    // the app was closed (they are shown the next time it opens).
    final fresh = rows.where((n) => !isRead(n) && !_seen.contains(n['id']) && idOf(n) > _lastSeen!).toList();
    for (final n in rows) {
      _seen.add(n['id']);
    }
    for (final n in announce ? fresh.reversed : const <Map<String, dynamic>>[]) {
      await AppNotify.show('${n['title']}', '${n['body'] ?? ''}');
    }
    final top = rows.fold<int>(_lastSeen!, (m, n) => idOf(n) > m ? idOf(n) : m);
    if (top != _lastSeen) {
      _lastSeen = top;
      await _store.write(key: _key, value: '$top');
    }
    if (fresh.isNotEmpty && mounted) {
      ref.invalidate(notificationsProvider);
      refreshAll(ref);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart';

Map<String, dynamic> _m(dynamic v) => Map<String, dynamic>.from(v as Map);
List<Map<String, dynamic>> _l(dynamic v) => [for (final x in (v as List? ?? const [])) _m(x)];

final meProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return _m(await ref.watch(apiProvider).get('/me'));
});

final attendanceProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final now = DateTime.now();
  final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  return _l(await ref.watch(apiProvider).get('/attendance', query: {'month': month}));
});

final requestsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return _l(await ref.watch(apiProvider).get('/requests'));
});

final leaveTypesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return _l(await ref.watch(apiProvider).get('/leaves/types'));
});

final advancesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return _l(await ref.watch(apiProvider).get('/advances'));
});

final payslipsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return _l(await ref.watch(apiProvider).get('/payslips'));
});

const _currencySymbols = {'SAR': 'ر.س', 'OMR': 'ر.ع', 'AED': 'د.إ', 'KWD': 'د.ك', 'QAR': 'ر.ق', 'BHD': 'د.ب', 'EGP': 'ج.م', 'USD': '\$'};

String currencySymbol(dynamic code) => _currencySymbols['$code'] ?? '${code ?? ''}';

/// Company currency symbol from /me (company.currency), e.g. "ر.س".
final currencyProvider = Provider.autoDispose<String>((ref) {
  final c = (ref.watch(meProvider).valueOrNull?['company'] as Map?)?['currency'];
  if (c is Map) {
    final s = '${c['symbol'] ?? ''}';
    return s.isNotEmpty ? s : currencySymbol(c['code']);
  }
  return 'ر.س';
});

final notificationsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(apiProvider).fetchNotifications();
});

/// What the employee may use, from /me.permissions (set in Odoo ▸ Employee ▸ Mobile app).
/// Missing keys default to allowed, so older servers keep working.
class Perms {
  Perms(this.raw);
  final Map<String, dynamic> raw;
  bool _b(String k) => raw[k] != false;
  bool get attendance => _b('attendance');
  bool get timeoff => _b('timeoff');
  bool get advances => _b('advances');
  bool get requests => _b('requests');
  bool get payslips => _b('payslips');
  bool get schedule => _b('schedule');
  bool get approvals => raw['approvals'] == true;
  bool get mustChangePin => raw['must_change_pin'] == true;
  String get checkinMethod => '${raw['checkin_method'] ?? 'location'}';
}

final permsProvider = Provider.autoDispose<Perms>((ref) {
  final me = ref.watch(meProvider).valueOrNull;
  return Perms(Map<String, dynamic>.from((me?['permissions'] as Map?) ?? const {}));
});

/// Refresh everything that a punch or a new request changes.
void refreshAll(WidgetRef ref) {
  ref.invalidate(meProvider);
  ref.invalidate(attendanceProvider);
  ref.invalidate(requestsProvider);
  ref.invalidate(advancesProvider);
}

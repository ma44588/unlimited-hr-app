import 'api_client.dart';

/// Demo server used when the server URL is "demo".
/// Same response shapes as the real Odoo API (docs/api.md).
class FakeBackend {
  FakeBackend._() {
    _seedAttendance();
    _advances.add(_advance(2000, 4, 'ظروف عائلية', 'approved', 'paid', daysAgo: 40));
    _leaves.add(_leave(1, 'إجازة سنوية', 18, 3, 'validate'));
    _leaves.add(_leave(2, 'إجازة مرضية', 6, 1, 'refuse'));
  }
  static final instance = FakeBackend._();

  Map<String, dynamic>? _open;
  final List<Map<String, dynamic>> _attendance = [];
  final List<Map<String, dynamic>> _advances = [];
  final List<Map<String, dynamic>> _leaves = [];
  final List<Map<String, dynamic>> _other = [];
  final List<Map<String, dynamic>> _notifs = [];
  final List<(DateTime, Map<String, dynamic>, String, String)> _pendingReplies = [];

  /// Demo: HR "answers" every new request 20 seconds after it is sent.
  void _queueReply(Map<String, dynamic> rec, String kind, String label) =>
      _pendingReplies.add((DateTime.now().add(const Duration(seconds: 20)), rec, kind, label));

  void _deliverReplies() {
    final now = DateTime.now();
    for (final r in _pendingReplies.where((r) => !r.$1.isAfter(now)).toList()) {
      _pendingReplies.remove(r);
      final rec = r.$2;
      if (rec['status'] != 'pending') continue;
      final approve = r.$3 != 'expense' || ((rec['amount'] as num?) ?? 0) <= 1000;
      rec['status'] = approve ? 'approved' : 'rejected';
      if (rec.containsKey('state')) rec['state'] = approve ? (r.$3 == 'leave' ? 'validate' : 'approved') : 'refuse';
      _notifs.insert(0, {
        'id': _id++,
        'kind': r.$3,
        'title': approve ? 'تمت الموافقة على ${r.$4}' : 'تم رفض ${r.$4}',
        'body': approve ? 'طلبك ${rec['ref'] ?? rec['title'] ?? ''} اتعتمد.' : 'السبب: المبلغ أكبر من حد المصروفات المسموح.',
        'ref': {'kind': r.$3, 'id': rec['id']},
        'created_at': _iso(now),
        'read': false,
      });
    }
  }
  int _id = 100;

  static const _employee = {
    'id': 142,
    'code': 'EMP-0142',
    'name': 'أحمد العتيبي',
    'job_title': 'مهندس مبيعات',
    'department': 'إدارة المبيعات',
    'manager': 'سارة القحطاني',
    'work_location': 'الرياض – المقر الرئيسي',
    'company': {'id': 1, 'name': 'مجموعة الأفق القابضة', 'currency': {'code': 'SAR', 'symbol': 'ر.س'}},
    'role': 'employee',
    'allow_outside': false,
  };

  String _iso(DateTime d) => d.toUtc().toIso8601String();

  void _seedAttendance() {
    final now = DateTime.now();
    for (var i = 1; i <= 22; i++) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      if (day.weekday == DateTime.friday || day.weekday == DateTime.saturday) continue;
      final late = i % 6 == 0 ? 14 : (i % 3) * 2;
      final extra = i % 5 == 0 ? 120 : 0;
      final inT = day.add(Duration(hours: 8, minutes: late));
      final outT = day.add(Duration(hours: 17, minutes: extra + 4));
      _attendance.add({
        'id': _id++,
        'check_in': _iso(inT),
        'check_out': _iso(outT),
        'worked_hours': outT.difference(inT).inMinutes / 60,
      });
    }
  }

  Map<String, dynamic> _advance(double amount, int n, String reason, String status, String state, {int daysAgo = 0}) => {
        'id': _id++,
        'ref': 'ADV/2026/${(_advances.length + 1).toString().padLeft(4, '0')}',
        'amount': amount,
        'currency': 'SAR',
        'installments': n,
        'installment_amount': amount / n,
        'reason': reason,
        'state': state,
        'status': status,
        'reject_reason': '',
        'request_date': _iso(DateTime.now().subtract(Duration(days: daysAgo))).substring(0, 10),
        '_created': _iso(DateTime.now().subtract(Duration(days: daysAgo))),
      };

  Map<String, dynamic> _leave(int typeId, String typeName, int daysAgo, int days, String state) {
    final from = DateTime.now().subtract(Duration(days: daysAgo));
    return {
      'id': _id++,
      'type': {'id': typeId, 'name': typeName},
      'date_from': _iso(from).substring(0, 10),
      'date_to': _iso(from.add(Duration(days: days - 1))).substring(0, 10),
      'days': days.toDouble(),
      'state': state,
      'status': const {'confirm': 'pending', 'validate': 'approved', 'refuse': 'rejected'}[state] ?? state,
      '_created': _iso(from.subtract(const Duration(days: 5))),
    };
  }

  Map<String, dynamic> _clean(Map<String, dynamic> m) => {for (final e in m.entries) if (!e.key.startsWith('_')) e.key: e.value};

  Future<dynamic> handle(String method, String path, Map<String, dynamic>? body) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final b = body ?? const <String, dynamic>{};
    final now = _iso(DateTime.now());
    _deliverReplies();

    if (path == '/notifications' && method == 'GET') return _notifs;
    if (path == '/notifications/read' && method == 'POST') {
      final ids = (b['ids'] as List?) ?? const [];
      for (final n in _notifs) {
        if (b['all'] == true || ids.contains(n['id'])) n['read'] = true;
      }
      return true;
    }

    if (method == 'POST' && path.startsWith('/requests/') && path.endsWith('/cancel')) {
      final id = int.tryParse(path.split('/')[2]);
      final req = _other.firstWhere((a) => a['id'] == id, orElse: () => <String, dynamic>{});
      if (req.isEmpty) throw ApiException('not_found', 'الطلب غير موجود', 404);
      if (req['status'] != 'pending') throw ApiException('validation', 'لا يمكن إلغاء طلب تمت معالجته', 422);
      req['status'] = 'cancelled';
      return req;
    }

    if (method == 'POST' && path.startsWith('/advances/') && path.endsWith('/cancel')) {
      final id = int.tryParse(path.split('/')[2]);
      final adv = _advances.firstWhere((a) => a['id'] == id, orElse: () => <String, dynamic>{});
      if (adv.isEmpty) throw ApiException('not_found', 'الطلب غير موجود', 404);
      if (adv['status'] != 'pending') throw ApiException('validation', 'لا يمكن إلغاء طلب تمت معالجته', 422);
      adv['state'] = 'cancelled';
      adv['status'] = 'cancelled';
      return _clean(adv);
    }

    switch ('$method $path') {
      case 'GET /info':
        return {
          'api_version': 1,
          'server_version': 'demo',
          'company': {'id': 1, 'name': 'مجموعة الأفق القابضة', 'logo_url': ''},
          'features': {'attendance': true, 'leaves': true, 'payroll': true, 'expenses': false, 'advances': true},
        };

      case 'POST /auth/login':
        final code = '${b['employee_code']}'.toUpperCase();
        if ('${b['pin']}' == '000000') throw ApiException('invalid_credentials', 'الرقم الوظيفي أو الرمز غلط', 401);
        return {
          'token': 'demo-token',
          'expires_at': _iso(DateTime.now().add(const Duration(days: 30))),
          'employee': {..._employee, 'code': code, 'role': code.startsWith('MGR') ? 'manager' : 'employee'},
        };

      case 'POST /auth/logout':
        return true;

      case 'POST /auth/change-pin':
        if ('${b['current_pin']}' == '000000') throw ApiException('invalid_credentials', 'الرمز الحالي غلط', 401);
        return true;

      case 'GET /me':
        return {
          ..._employee,
          'last_attendance': _open == null ? null : {..._open!, 'is_open': true},
          'permissions': {
            'attendance': true, 'visits': false, 'timeoff': true, 'advances': true, 'requests': true,
            'payslips': true, 'schedule': true, 'notifications': true, 'approvals': false, 'team_map': false,
            'manager_scope': 'direct', 'checkin_method': 'location',
            'tracking': {'mode': 'shift', 'minutes': 10}, 'biometric': true, 'must_change_pin': false,
          },
        };

      case 'POST /attendance/check':
        if (b['action'] == 'in') {
          if (_open != null) throw ApiException('already_checked_in', 'أنت مسجّل حضور بالفعل', 409);
          _open = {'id': _id++, 'check_in': now, 'check_out': null, 'worked_hours': 0.0};
          return {..._open!, 'distance': 38};
        }
        if (_open == null) throw ApiException('not_checked_in', 'لم تسجّل حضورك بعد', 409);
        final start = DateTime.parse(_open!['check_in'] as String);
        final done = {..._open!, 'check_out': now, 'worked_hours': DateTime.now().toUtc().difference(start).inMinutes / 60};
        _attendance.insert(0, done);
        _open = null;
        return {...done, 'distance': 40};

      case 'GET /attendance':
        return [if (_open != null) _open, ..._attendance];

      case 'GET /leaves/types':
        return [
          {'id': 1, 'name': 'إجازة سنوية', 'requires_allocation': true, 'remaining_days': 18.0},
          {'id': 2, 'name': 'إجازة مرضية', 'requires_allocation': false, 'remaining_days': null},
          {'id': 3, 'name': 'إجازة بدون راتب', 'requires_allocation': false, 'remaining_days': null},
        ];

      case 'GET /leaves':
        return _leaves.map(_clean).toList();

      case 'POST /leaves':
        final from = DateTime.parse('${b['date_from']}');
        final to = DateTime.parse('${b['date_to'] ?? b['date_from']}');
        final typeId = (b['type_id'] as num).toInt();
        const names = {1: 'إجازة سنوية', 2: 'إجازة مرضية', 3: 'إجازة بدون راتب'};
        final leave = <String, dynamic>{
          'id': _id++,
          'type': {'id': typeId, 'name': names[typeId] ?? 'إجازة'},
          'date_from': b['date_from'],
          'date_to': b['date_to'] ?? b['date_from'],
          'days': (to.difference(from).inDays + 1).toDouble(),
          'state': 'confirm',
          'status': 'pending',
          '_created': now,
        };
        _leaves.insert(0, leave);
        _queueReply(leave, 'leave', 'طلب الإجازة');
        return _clean(leave);

      case 'GET /advances':
        return _advances.map(_clean).toList();

      case 'POST /advances':
        final amount = (b['amount'] as num).toDouble();
        if (_advances.any((a) => a['status'] == 'pending')) {
          throw ApiException('validation', 'عندك سلفة مفتوحة بالفعل', 422);
        }
        if (amount > 4500) throw ApiException('validation', 'أقصى سلفة 50% من الراتب الأساسي (4,500 ر.س)', 422);
        final adv = _advance(amount, (b['installments'] as num?)?.toInt() ?? 1, '${b['reason'] ?? ''}', 'pending', 'submitted');
        _advances.insert(0, adv);
        _queueReply(adv, 'advance', 'طلب السلفة');
        return _clean(adv);

      case 'POST /requests':
        const titles = {'permission': 'استئذان', 'attendance_fix': 'تصحيح بصمة', 'expense': 'مصروفات', 'letter': 'خطاب تعريف'};
        final kind = '${b['kind']}';
        if (!titles.containsKey(kind)) throw ApiException('invalid_field', 'نوع طلب غير معروف', 422);
        final seq = 'REQ/2026/${(_other.length + 1).toString().padLeft(4, '0')}';
        final req = <String, dynamic>{
          'kind': kind,
          'id': _id++,
          'title': seq,
          'status': 'pending',
          'created_at': now,
          if (kind == 'expense') 'amount': b['amount'],
          'subtitle': switch (kind) {
            'permission' => '${b['date']} · ${b['hour_from']} – ${b['hour_to']}',
            'attendance_fix' => '${b['date']}',
            'letter' => '${b['addressed_to']}',
            _ => '${b['date']}',
          },
        };
        _other.insert(0, req);
        _queueReply(req, kind, 'طلب ${titles[kind]}');
        return req;

      case 'GET /requests':
        final items = <Map<String, dynamic>>[
          ..._other,
          for (final a in _advances)
            {'kind': 'advance', 'id': a['id'], 'title': a['ref'], 'status': a['status'], 'amount': a['amount'], 'created_at': a['_created']},
          for (final l in _leaves)
            {'kind': 'leave', 'id': l['id'], 'title': (l['type'] as Map)['name'], 'status': l['status'], 'days': l['days'], 'created_at': l['_created']},
        ];
        items.sort((x, y) => '${y['created_at']}'.compareTo('${x['created_at']}'));
        return items;

      case 'GET /payslips':
        final n = DateTime.now();
        return [
          for (var i = 1; i <= 6; i++)
            {
              'id': i,
              'year': DateTime(n.year, n.month - i).year,
              'month': DateTime(n.year, n.month - i).month,
              'name': 'قسيمة راتب ${DateTime(n.year, n.month - i).month}/${DateTime(n.year, n.month - i).year}',
              'structure': 'الراتب الشهري',
              'state': 'paid',
              'currency': 'SAR',
              'lines': [
                {'type': 'earning', 'name': 'الراتب الأساسي', 'amount': 9000.0},
                {'type': 'earning', 'name': 'بدل سكن', 'amount': 2250.0},
                {'type': 'earning', 'name': 'بدل نقل', 'amount': 900.0},
                if (i % 2 == 0) {'type': 'earning', 'name': 'عمل إضافي', 'amount': 420.0 + i * 15},
                {'type': 'deduction', 'name': 'التأمينات الاجتماعية', 'amount': 877.5},
                if (i <= 4) {'type': 'deduction', 'name': 'قسط سلفة', 'amount': 500.0},
                if (i == 3) {'type': 'deduction', 'name': 'تأخير', 'amount': 85.0},
              ],
            }
        ];
    }
    throw ApiException('not_found', 'الخاصية دي لسه مش متاحة: $method $path', 404);
  }
}

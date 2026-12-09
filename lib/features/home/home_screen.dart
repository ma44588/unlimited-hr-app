import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../notifications/notifications_screen.dart' show isRead;
import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';
import '../attendance/check_in_service.dart';
import '../requests/requests_screen.dart';
import '../shell/main_shell.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _checkout() async {
    setState(() => _busy = true);
    try {
      await CheckInService(ref.read(apiProvider)).punch(checkIn: false);
      final now = DateTime.now();
      AppNotify.show('تم تسجيل انصرافك', 'الساعة ${time12(now)} · يومك موفّق');
      if (mounted) toast(context, 'تم تسجيل انصرافك');
      refreshAll(ref);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final att = ref.watch(attendanceProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final reqs = ref.watch(requestsProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final types = ref.watch(leaveTypesProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final name = me.valueOrNull?['name'] as String? ?? ref.watch(sessionProvider).employeeName ?? '';
    final unread = (ref.watch(notificationsProvider).valueOrNull ?? const []).where((n) => !isRead(n)).length;
    final perms = ref.watch(permsProvider);

    return AuraPage(
      bottomPadding: 110,
      onRefresh: () async {
        refreshAll(ref);
        await ref.read(meProvider.future);
      },
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0x29FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x40FFFFFF)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Avatar(me: me.valueOrNull, name: name, size: 48, radius: 15),
      ),
      title: name,
      subtitle: greeting(),
      actions: [
        GlassButton(
          icon: Icons.notifications_none_rounded,
          tooltip: 'الإشعارات',
          badge: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      children: [
        if (perms.attendance)
          me.when(
            loading: () => const LoadingCard(),
            error: (e, _) => ErrorCard(e, onRetry: () => ref.invalidate(meProvider)),
            data: _attendanceCard,
          ),
        _statsCard(att, types),
        _quickActions(perms),
        if (reqs.isNotEmpty) ...[
          Row(children: [
            const Expanded(child: Text('آخر الطلبات', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            TextButton(onPressed: () => ref.read(tabProvider.notifier).state = 2, child: const Text('عرض الكل')),
          ]),
          ListCard(children: [for (final r in reqs.take(3)) RequestRow(r)]),
        ],
      ],
    );
  }

  Widget _attendanceCard(Map<String, dynamic> me) {
    final last = me['last_attendance'] as Map?;
    final open = last != null && last['is_open'] == true;
    final now = DateTime.now();
    final location = '${me['work_location'] ?? ''}';
    final lastIn = parseDt(last?['check_in']);
    final lastOut = parseDt(last?['check_out']);
    final doneToday = !open && lastIn != null && lastOut != null && DateUtils.isSameDay(lastIn, now);
    Widget body;
    if (doneToday) {
      final worked = lastOut.difference(lastIn);
      body = Column(children: [
        const Muted('إجمالي ساعات اليوم'),
        ShaderMask(
          shaderCallback: (r) => Brand.grad.createShader(r),
          child: Text(hm(worked), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w700, color: Colors.white, height: 1.15)),
        ),
        const SizedBox(height: 10),
        ProgressBar(worked.inMinutes / (9 * 60)),
        const SizedBox(height: 6),
        Row(children: [Muted('حضور ${time12(lastIn)}', size: 12), const Spacer(), Muted('انصراف ${time12(lastOut)}', size: 12)]),
        const SizedBox(height: 14),
        const Tag('انتهى دوامك · يومك موفّق', kind: TagKind.ok, icon: Icons.check_rounded),
        TextButton(onPressed: () => context.push('/checkin'), child: const Text('تسجيل حضور جديد')),
      ]);
    } else if (!open) {
      body = Column(children: [
        _PunchButton(onTap: () => context.push('/checkin')),
        const SizedBox(height: 16),
        const Divider(height: 1, color: Brand.line),
        const SizedBox(height: 14),
        const Row(children: [
          Expanded(child: Column(children: [Muted('الحضور'), Num('--:--')])),
          Expanded(child: Column(children: [Muted('الانصراف'), Num('--:--')])),
          Expanded(child: Column(children: [Muted('ساعات اليوم'), Num('0:00')])),
        ]),
      ]);
    } else {
      final start = parseDt(last['check_in']) ?? now;
      final worked = now.difference(start);
      body = Column(children: [
        const Muted('وقت العمل حتى الآن'),
        ShaderMask(
          shaderCallback: (r) => Brand.grad.createShader(r),
          child: Text(hm(worked), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w700, color: Colors.white, height: 1.15)),
        ),
        const SizedBox(height: 10),
        ProgressBar(worked.inMinutes / (9 * 60)),
        const SizedBox(height: 6),
        Row(children: [Muted('حضور ${time12(start)}', size: 12), const Spacer(), const Muted('الوردية 9 ساعات', size: 12)]),
        const SizedBox(height: 14),
        OutlineBtn(label: 'تسجيل الانصراف', icon: Icons.logout_rounded, busy: _busy, onPressed: _checkout),
      ]);
    }
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Muted(fullDate(now)),
              Text(location.isEmpty ? 'يوم عمل' : location, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ]),
          ),
          open
              ? const Tag('داخل الدوام')
              : doneToday
                  ? const Tag('انتهى الدوام', kind: TagKind.grey)
                  : const Tag('جاهز', kind: TagKind.ok, icon: Icons.location_on_rounded),
        ]),
        const SizedBox(height: 18),
        body,
      ]),
    );
  }

  Widget _statsCard(List<Map<String, dynamic>> att, List<Map<String, dynamic>> types) {
    final done = att.where((a) => a['check_out'] != null).toList();
    final hours = done.fold<double>(0, (s, a) => s + ((a['worked_hours'] as num?)?.toDouble() ?? 0));
    final late = done.where((a) {
      final d = parseDt(a['check_in']);
      return d != null && (d.hour > 8 || (d.hour == 8 && d.minute > 10));
    }).length;
    final alloc = types.where((t) => t['requires_allocation'] == true && t['remaining_days'] != null);
    final annual = alloc.isEmpty ? null : alloc.fold<num>(0, (s, t) => s + (t['remaining_days'] as num)).round();
    Widget stat(String v, String l, {Color c = Brand.deep}) => Expanded(child: Column(children: [Num(v, size: 22, color: c), Muted(l)]));
    Widget sep() => Container(width: 1, height: 36, color: Brand.line);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(children: [
        stat('${done.length}', 'يوم حضور'),
        sep(),
        stat(annual == null ? '—' : '$annual', 'رصيد إجازة'),
        sep(),
        stat(hours.round().toString(), 'ساعة'),
        sep(),
        stat('$late', 'تأخير', c: Brand.no),
      ]),
    );
  }

  Widget _quickActions(Perms perms) {
    Widget qa(IconData i, String l, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                IconTile(icon: i, size: 50),
                const SizedBox(height: 8),
                Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    return Row(children: [
      if (perms.advances) qa(Icons.account_balance_wallet_outlined, 'سلفة', () => context.push('/form/advance')),
      if (perms.timeoff) qa(Icons.event_available_outlined, 'إجازة', () => context.push('/form/leave')),
      if (perms.payslips) qa(Icons.receipt_long_outlined, 'الراتب', () => context.push('/payslip')),
      if (perms.attendance) qa(Icons.history_rounded, 'سجل الحضور', () => ref.read(tabProvider.notifier).state = 1),
    ]);
  }
}

class _PunchButton extends StatefulWidget {
  const _PunchButton({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_PunchButton> createState() => _PunchButtonState();
}

class _PunchButtonState extends State<_PunchButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'تسجيل الحضور',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Container(
          width: 156,
          height: 156,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Brand.tint,
            boxShadow: [BoxShadow(color: Color.fromRGBO(122, 71, 147, .35 * (1 - _c.value)), spreadRadius: 18 * _c.value)],
          ),
          child: child,
        ),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 136,
            height: 136,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: Brand.grad,
              boxShadow: [BoxShadow(color: Color(0xB36A3A88), blurRadius: 36, offset: Offset(0, 18), spreadRadius: -12)],
            ),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.fingerprint_rounded, color: Colors.white, size: 40),
              SizedBox(height: 6),
              Text('تسجيل الحضور', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
        ),
      ),
    );
  }
}

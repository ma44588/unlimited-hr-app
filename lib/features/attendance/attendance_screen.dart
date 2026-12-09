import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../widgets/ui.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});
  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String _filter = 'all';

  bool _late(Map a) {
    final d = parseDt(a['check_in']);
    return d != null && (d.hour > 8 || (d.hour == 8 && d.minute > 10));
  }

  bool _ot(Map a) => ((a['worked_hours'] as num?) ?? 0) > 9.5;

  @override
  Widget build(BuildContext context) {
    final att = ref.watch(attendanceProvider);
    final now = DateTime.now();
    return AuraPage(
      title: 'سجل الحضور',
      subtitle: 'الحضور والانصراف',
      bottomPadding: 110,
      actions: [GlassButton(label: '${months[now.month - 1]} ${now.year}', onTap: () {})],
      onRefresh: () async => ref.invalidate(attendanceProvider),
      children: att.when(
        loading: () => [const LoadingCard()],
        error: (e, _) => [ErrorCard(e, onRetry: () => ref.invalidate(attendanceProvider))],
        data: (rows) {
          final done = rows.where((a) => a['check_out'] != null).toList();
          final open = rows.where((a) => a['check_out'] == null).toList();
          final late = done.where(_late).length;
          final ot = done.where(_ot).fold<double>(0, (s, a) => s + ((a['worked_hours'] as num) - 9));
          final workdays = _workdaysSoFar(now);
          final thisMonth = done.where((a) => parseDt(a['check_in'])?.month == now.month).length;
          final rate = workdays == 0 ? 1.0 : math.min(1.0, thisMonth / workdays);
          final filtered = done.where((a) => switch (_filter) { 'late' => _late(a), 'ot' => _ot(a), _ => true }).toList();
          return [
            AppCard(
              child: Row(children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: CustomPaint(
                    painter: _Ring(rate),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Num('${(rate * 100).round()}%', size: 22, color: Brand.deep),
                        const Muted('التزام', size: 11),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Wrap(runSpacing: 12, children: [
                    _kv('$thisMonth', 'يوم حضور', Brand.ok),
                    _kv('${math.max(0, workdays - thisMonth)}', 'غياب', Brand.no),
                    _kv('$late', 'تأخير', Brand.wait),
                    _kv(hoursStr(ot), 'إضافي', Brand.tintInk),
                  ]),
                ),
              ]),
            ),
            Segmented<String>(
              options: const [('all', 'الكل'), ('late', 'تأخير'), ('ot', 'إضافي')],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
            ListCard(
              empty: 'لا توجد أيام بهذا التصنيف',
              children: [
                if (_filter == 'all')
                  if (open.isNotEmpty)
                    _todayRow(parseDt(open.first['check_in']) ?? now)
                  else
                    ListRow(
                      leading: IconTile(text: '${now.day}', gradient: true),
                      title: '${dayName(now)} · ${shortDate(now)}',
                      subtitle: 'لم تسجّل حضورك بعد',
                      trailing: GestureDetector(onTap: () => context.push('/checkin'), child: const Tag('سجّل الآن')),
                    ),
                for (final a in filtered) _row(a),
              ],
            ),
          ];
        },
      ),
    );
  }

  int _workdaysSoFar(DateTime now) {
    var n = 0;
    for (var d = 1; d < now.day; d++) {
      final w = DateTime(now.year, now.month, d).weekday;
      if (w != DateTime.friday && w != DateTime.saturday) n++;
    }
    return n;
  }

  Widget _kv(String v, String l, Color c) => SizedBox(
        width: 90,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Num(v, size: 21, color: c), Muted(l)]),
      );

  Widget _todayRow(DateTime start) => ListRow(
        leading: IconTile(text: '${start.day}', gradient: true),
        title: '${dayName(start)} · ${shortDate(start)}',
        subtitle: '${time12(start)} ← جارٍ الآن',
        trailing: const Tag('داخل الدوام'),
      );

  Widget _row(Map<String, dynamic> a) {
    final i = parseDt(a['check_in'])!;
    final o = parseDt(a['check_out']);
    final h = (a['worked_hours'] as num?)?.toDouble() ?? 0;
    final tag = _ot(a)
        ? Tag('إضافي ${hoursStr(h - 9)}')
        : _late(a)
            ? Tag('متأخر ${(i.hour - 8) * 60 + i.minute} د', kind: TagKind.wait)
            : const Tag('منتظم', kind: TagKind.ok);
    return ListRow(
      leading: IconTile(text: '${i.day}'),
      title: '${dayName(i)} · ${shortDate(i)}',
      subtitle: '${time12(i)} ← ${o == null ? '—' : time12(o)} · ${hoursStr(h)} س',
      trailing: tag,
      onTap: () => showAppSheet<void>(context, children: [
        Text('${dayName(i)}، ${shortDate(i)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        AppCard(
          child: Row(children: [
            Expanded(child: Column(children: [const Muted('الحضور'), Num(time12(i))])),
            Expanded(child: Column(children: [const Muted('الانصراف'), Num(o == null ? '—' : time12(o))])),
            Expanded(child: Column(children: [const Muted('الساعات'), Num(hoursStr(h))])),
          ]),
        ),
        Center(child: tag),
        OutlineBtn(
          label: 'طلب تصحيح بصمة',
          icon: Icons.edit_calendar_outlined,
          onPressed: () {
            Navigator.of(context).pop();
            context.push('/form/fix', extra: i);
          },
        ),
      ]),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(8, 8, s.width - 16, s.height - 16);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFFF0EBF4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      Paint()
        ..shader = Brand.grad.createShader(r)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 10,
    );
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => oldDelegate.v != v;
}

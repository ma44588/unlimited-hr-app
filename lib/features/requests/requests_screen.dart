import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';

const requestTypes = [
  ('advance', 'سلفة', Icons.account_balance_wallet_outlined, true),
  ('leave', 'إجازة', Icons.event_available_outlined, true),
  ('perm', 'استئذان', Icons.timer_outlined, true),
  ('fix', 'تصحيح بصمة', Icons.edit_calendar_outlined, true),
  ('expense', 'مصروفات', Icons.receipt_outlined, true),
  ('letter', 'خطاب تعريف', Icons.description_outlined, true),
];

/// API kind -> (label, icon, approval stages)
const kindInfo = {
  'advance': ('سلفة', Icons.account_balance_wallet_outlined, ['المدير المباشر', 'الموارد البشرية', 'المالية']),
  'leave': ('إجازة', Icons.event_available_outlined, ['المدير المباشر', 'الموارد البشرية']),
  'permission': ('استئذان', Icons.timer_outlined, ['المدير المباشر']),
  'attendance_fix': ('تصحيح بصمة', Icons.edit_calendar_outlined, ['المدير المباشر', 'الموارد البشرية']),
  'expense': ('مصروفات', Icons.receipt_outlined, ['المدير المباشر', 'المالية']),
  'letter': ('خطاب تعريف', Icons.description_outlined, ['الموارد البشرية']),
};

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});
  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);
    final perms = ref.watch(permsProvider);
    bool allowed(String key) => switch (key) { 'advance' => perms.advances, 'leave' => perms.timeoff, _ => perms.requests };
    return AuraPage(
      title: 'الطلبات',
      subtitle: 'قدّم وتابع طلباتك',
      bottomPadding: 110,
      onRefresh: () async => ref.invalidate(requestsProvider),
      children: [
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.05,
          children: [
            for (final (key, label, icon, enabled) in requestTypes.where((t) => allowed(t.$1)))
              AppCard(
                padding: const EdgeInsets.all(14),
                onTap: enabled ? () => context.push('/form/$key') : () => toast(context, '$label قريباً'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconTile(icon: icon, size: 40),
                  const Spacer(),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (!enabled) const Muted('قريباً', size: 11),
                ]),
              ),
          ],
        ),
        Segmented<String>(
          options: const [('all', 'الكل'), ('pending', 'قيد الاعتماد'), ('approved', 'معتمدة'), ('rejected', 'مرفوضة')],
          value: _filter,
          onChanged: (v) => setState(() => _filter = v),
        ),
        reqs.when(
          loading: () => const LoadingCard(),
          error: (e, _) => ErrorCard(e, onRetry: () => ref.invalidate(requestsProvider)),
          data: (rows) => ListCard(
            empty: 'لا توجد طلبات هنا',
            children: [for (final r in rows.where((r) => _filter == 'all' || r['status'] == _filter)) RequestRow(r)],
          ),
        ),
      ],
    );
  }
}

/// One row in a requests list. Opens a details sheet.
class RequestRow extends ConsumerWidget {
  const RequestRow(this.r, {super.key});
  final Map<String, dynamic> r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = '${r['kind']}';
    final info = kindInfo[kind] ?? ('طلب', Icons.inbox_outlined, const ['الموارد البشرية']);
    final created = parseDt(r['created_at']);
    final cur = ref.watch(currencyProvider);
    final sub = r['amount'] != null
        ? '${money(r['amount'] as num)} $cur'
        : r['days'] != null
            ? '${(r['days'] as num).toStringAsFixed(0)} يوم'
            : '${r['subtitle'] ?? info.$1}';
    return ListRow(
      leading: IconTile(icon: info.$2),
      title: kind == 'leave' ? '${r['title']}' : '${info.$1} · ${r['title']}',
      subtitle: created == null ? sub : '$sub · ${shortDate(created)}',
      trailing: statusTag(r['status'] as String?),
      onTap: () => _details(context, ref),
    );
  }

  Future<void> _details(BuildContext context, WidgetRef ref) async {
    final kind = '${r['kind']}';
    final isAdv = kind == 'advance';
    final info = kindInfo[kind] ?? ('طلب', Icons.inbox_outlined, const ['الموارد البشرية']);
    final stages = info.$3;
    final status = r['status'] as String?;
    final cur = ref.read(currencyProvider);
    final cancelPath = isAdv ? '/advances/${r['id']}/cancel' : '/requests/${r['id']}/cancel';
    final canCancel = status == 'pending' && kind != 'leave';
    final reached = switch (status) { 'approved' => stages.length, 'pending' => 0, _ => 0 };
    await showAppSheet<void>(context, children: [
      Row(children: [
        IconTile(icon: info.$2, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kind == 'leave' ? '${r['title']}' : 'طلب ${info.$1}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Muted(kind == 'leave' ? '${(r['days'] as num?)?.toStringAsFixed(0)} يوم' : '${r['title']}'),
          ]),
        ),
        statusTag(status),
      ]),
      if (r['amount'] != null) AppCard(child: Row(children: [const Muted('المبلغ'), const Spacer(), Num('${money(r['amount'] as num)} $cur', color: Brand.deep)])),
      const Text('مسار الاعتماد', style: TextStyle(fontWeight: FontWeight.w700)),
      for (var i = 0; i < stages.length; i++) _stage(stages[i], done: i < reached, rejected: status == 'rejected' && i == 0, current: status == 'pending' && i == 0),
      if (canCancel)
        OutlineBtn(
          label: 'إلغاء الطلب',
          danger: true,
          icon: Icons.close_rounded,
          onPressed: () async {
            final nav = Navigator.of(context);
            try {
              await ref.read(apiProvider).post(cancelPath, {});
              refreshAll(ref);
              nav.pop();
              if (context.mounted) toast(context, 'تم إلغاء الطلب');
            } on ApiException catch (e) {
              if (context.mounted) toast(context, e.message, error: true);
            }
          },
        ),
    ]);
  }

  Widget _stage(String name, {required bool done, required bool rejected, required bool current}) {
    final (bg, fg, icon) = rejected
        ? (Brand.noBg, Brand.no, Icons.close_rounded)
        : done
            ? (Brand.okBg, Brand.ok, Icons.check_rounded)
            : current
                ? (Brand.waitBg, Brand.wait, Icons.schedule_rounded)
                : (const Color(0xFFF1EEF4), Brand.muted, Icons.more_horiz_rounded);
    return Row(children: [
      Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 16, color: fg),
      ),
      const SizedBox(width: 10),
      Text(name),
      const Spacer(),
      if (current) const Muted('بانتظار الاعتماد', size: 12),
    ]);
  }
}

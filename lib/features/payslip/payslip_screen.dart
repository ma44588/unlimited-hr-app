import 'package:flutter/material.dart';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';

class PayslipScreen extends ConsumerStatefulWidget {
  const PayslipScreen({super.key});
  @override
  ConsumerState<PayslipScreen> createState() => _PayslipScreenState();
}

class _PayslipScreenState extends ConsumerState<PayslipScreen> {
  int _index = 0;
  String _tab = 'e';

  double _sum(Map p, String type) =>
      (p['lines'] as List).where((l) => l['type'] == type).fold<double>(0, (s, l) => s + (l['amount'] as num).toDouble());

  /// Net from the server when it sends it (the payroll's own NET), else earnings - deductions.
  double _net(Map p) => p['net'] is num ? (p['net'] as num).toDouble() : _sum(p, 'earning') - _sum(p, 'deduction');

  bool _busy = false;

  Future<void> _downloadPdf(Map p) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(apiProvider).download('/payslips/${p['id']}/pdf');
      final dir = await getTemporaryDirectory();
      final safe = '${p['name'] ?? 'payslip-${p['id']}'}'.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      final file = File('${dir.path}/$safe.pdf');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        title: '${p['name'] ?? 'قسيمة الراتب'}',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & const Size(1, 1),
      ));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) toast(context, 'تعذّر فتح الملف');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slips = ref.watch(payslipsProvider);
    final cur = ref.watch(currencyProvider);
    return AuraPage(
      back: true,
      title: 'الراتب',
      subtitle: 'قسيمة الراتب',
      actions: [
        if ((slips.valueOrNull ?? const []).isNotEmpty)
          GlassButton(
            icon: _busy ? Icons.hourglass_top_rounded : Icons.download_rounded,
            tooltip: 'تحميل PDF',
            onTap: () {
              final list = slips.value!;
              _downloadPdf(list[_index.clamp(0, list.length - 1)]);
            },
          ),
      ],
      children: slips.when(
        loading: () => [const LoadingCard()],
        error: (e, _) => [
          if (e is ApiException && e.code == 'not_found')
            const AppCard(
              padding: EdgeInsets.all(24),
              child: Column(children: [
                IconTile(icon: Icons.receipt_long_outlined, size: 54),
                SizedBox(height: 10),
                Text('قسائم الراتب قريباً', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                SizedBox(height: 4),
                Muted('هتظهر هنا أول ما الرواتب تتفعّل على السيرفر', align: TextAlign.center),
              ]),
            )
          else
            ErrorCard(e, onRetry: () => ref.invalidate(payslipsProvider)),
        ],
        data: (list) {
          if (list.isEmpty) return [const AppCard(child: Center(child: Muted('لا توجد قسائم بعد')))];
          final p = list[_index.clamp(0, list.length - 1)];
          final e = _sum(p, 'earning'), d = _sum(p, 'deduction');
          final hist = list.take(6).toList().reversed.toList();
          final maxNet = hist.map(_net).fold<double>(1, (a, b) => b > a ? b : a);
          final lines = (p['lines'] as List).where((l) => l['type'] == (_tab == 'e' ? 'earning' : 'deduction')).toList();
          return [
            FilterChips<int>(
              onAura: true,
              options: [for (var i = 0; i < list.length && i < 3; i++) (i, '${months[(list[i]['month'] as int) - 1]} ${list[i]['year']}')],
              value: _index,
              onChanged: (v) => setState(() => _index = v),
            ),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Muted('صافي الراتب', size: 13),
                  const Spacer(),
                  p['state'] == 'validated' ? const Tag('معتمد', kind: TagKind.purple) : const Tag('مدفوع', kind: TagKind.ok),
                ]),
                if ('${p['structure'] ?? ''}'.isNotEmpty) Muted('${p['structure']}', size: 12),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Num(money(_net(p), digits: 2), size: 38, color: Brand.deep),
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(p['currency'] != null ? currencySymbol(p['currency']) : cur,
                        style: const TextStyle(color: Brand.muted, fontWeight: FontWeight.w600)),
                  ),
                ]),
                if ((p['lines'] as List).isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: Brand.line),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Muted('المستحقات'), Num(money(e, digits: 2))])),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Muted('الاستقطاعات'), Num(money(d, digits: 2), color: Brand.no)]),
                  ),
                ]),
                ],
              ]),
            ),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Row(children: [Text('آخر 6 أشهر', style: TextStyle(fontWeight: FontWeight.w700)), Spacer(), Muted('اضغط شهر لعرضه')]),
                const SizedBox(height: 12),
                SizedBox(
                  height: 120,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final x in hist)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _index = list.indexOf(x)),
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            Container(
                              height: 80 * (_net(x) / maxNet).clamp(.15, 1).toDouble(),
                              margin: const EdgeInsets.symmetric(horizontal: 7),
                              decoration: BoxDecoration(
                                gradient: identical(x, p) ? Brand.grad : null,
                                color: identical(x, p) ? null : const Color(0xFFE9E0F1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Muted(months[(x['month'] as int) - 1], size: 11),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
            if ((p['lines'] as List).isEmpty)
              const AppCard(child: Center(child: Muted('القسيمة دي مفيهاش بنود تفصيلية. حمّل الـ PDF لعرضها كاملة.', align: TextAlign.center)))
            else
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Column(children: [
                Segmented<String>(options: const [('e', 'المستحقات'), ('d', 'الاستقطاعات')], value: _tab, onChanged: (v) => setState(() => _tab = v)),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(children: [
                      Text('${l['name']}', style: const TextStyle(fontSize: 14)),
                      const Spacer(),
                      Num(money(l['amount'] as num, digits: 2), size: 14, color: _tab == 'e' ? Brand.ink : Brand.no),
                    ]),
                  ),
              ]),
            ),
          ];
        },
      ),
    );
  }
}

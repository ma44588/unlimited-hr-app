import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';

import '../../core/session.dart';
import '../../widgets/ui.dart';

final _prefsProvider = StateProvider<Map<String, bool>>((ref) => {'notif': true, 'bio': true});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final session = ref.watch(sessionProvider);
    final prefs = ref.watch(_prefsProvider);
    return AuraPage(
      auraHeight: 380,
      bottomPadding: 110,
      onRefresh: () async => ref.invalidate(meProvider),
      children: me.when(
        loading: () => [const LoadingCard()],
        error: (e, _) => [ErrorCard(e, onRetry: () => ref.invalidate(meProvider))],
        data: (m) => [
          const SizedBox(height: 10),
          Column(children: [
            Container(
              width: 88,
              height: 88,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: const LinearGradient(colors: [Color(0xFFF6C1DC), Color(0xFFB58BD6)]),
              ),
              child: Container(
                decoration: BoxDecoration(color: const Color(0xFF4E2470), borderRadius: BorderRadius.circular(27)),
                clipBehavior: Clip.antiAlias,
                child: Avatar(me: m, name: '${m['name']}', size: 82, radius: 27, fontSize: 28),
              ),
            ),
            const SizedBox(height: 8),
            Text('${m['name']}', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
            Text(
              [m['job_title'], m['department'], m['code']].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xD1FFFFFF), fontSize: 13),
            ),
          ]),
          AppCard(
            child: Wrap(runSpacing: 14, children: [
              _info('المدير المباشر', m['manager']),
              _info('موقع العمل', m['work_location']),
              _info('الشركة', (m['company'] as Map?)?['name']),
              _info('الصلاحية', m['role'] == 'manager' ? 'مدير' : 'موظف'),
            ]),
          ),
          ListCard(children: [
            if (ref.watch(permsProvider).payslips)
            ListRow(
              leading: const IconTile(icon: Icons.receipt_long_outlined),
              title: 'قسائم الراتب',
              subtitle: 'آخر 6 أشهر',
              trailing: const Icon(Icons.chevron_left_rounded, color: Color(0xFFA49CB0)),
              onTap: () => context.push('/payslip'),
            ),
            ListRow(
              leading: const IconTile(icon: Icons.password_rounded),
              title: 'تغيير الرمز (PIN)',
              subtitle: '6 أرقام',
              trailing: const Icon(Icons.chevron_left_rounded, color: Color(0xFFA49CB0)),
              onTap: () => _changePin(context, ref),
            ),
          ]),
          ListCard(children: [
            ListRow(
              leading: const IconTile(icon: Icons.notifications_none_rounded),
              title: 'الإشعارات',
              subtitle: 'الطلبات والرواتب والتنبيهات',
              trailing: Switch(
                value: prefs['notif']!,
                activeTrackColor: Brand.purple,
                onChanged: (v) => ref.read(_prefsProvider.notifier).state = {...prefs, 'notif': v},
              ),
            ),
            ListRow(
              leading: const IconTile(icon: Icons.face_rounded),
              title: 'الدخول بالبصمة / Face ID',
              subtitle: 'بدل كتابة الرمز كل مرة',
              trailing: Switch(
                value: prefs['bio']!,
                activeTrackColor: Brand.purple,
                onChanged: (v) => ref.read(_prefsProvider.notifier).state = {...prefs, 'bio': v},
              ),
            ),
          ]),
          ListCard(children: [
            ListRow(
              leading: const IconTile(icon: Icons.dns_outlined),
              title: session.companyName ?? 'السيرفر',
              subtitle: session.isDemo ? 'وضع تجريبي (demo)' : session.serverUrl,
            ),
          ]),
          OutlineBtn(
            label: 'تسجيل الخروج',
            icon: Icons.logout_rounded,
            danger: true,
            onPressed: () async {
              try {
                await ref.read(apiProvider).post('/auth/logout', {});
              } catch (_) {}
              await ref.read(sessionProvider).signOut();
            },
          ),
          const Muted('Unlimited HR · v1.0.0', align: TextAlign.center, size: 11.5),
        ],
      ),
    );
  }

  Widget _info(String label, dynamic value) => SizedBox(
        width: 150,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Muted(label),
          Text(value == null || '$value'.isEmpty ? '—' : '$value', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        ]),
      );

  Future<void> _changePin(BuildContext context, WidgetRef ref) async {
    final cur = TextEditingController(), nw = TextEditingController();
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('تغيير الرمز', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            AppField(
              label: 'الرمز الحالي',
              controller: cur,
              obscure: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 12),
            AppField(
              label: 'الرمز الجديد',
              controller: nw,
              obscure: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              error: err,
            ),
            const SizedBox(height: 16),
            GradButton(
              label: 'حفظ',
              onPressed: () async {
                if (!RegExp(r'^\d{6}$').hasMatch(nw.text)) return set(() => err = 'الرمز 6 أرقام');
                try {
                  await ref.read(apiProvider).post('/auth/change-pin', {'current_pin': cur.text, 'new_pin': nw.text});
                  if (c.mounted) Navigator.of(c).pop();
                  if (context.mounted) toast(context, 'تم تغيير الرمز');
                } on ApiException catch (e) {
                  set(() => err = e.message);
                }
              },
            ),
          ]),
        ),
      ),
    );
  }
}

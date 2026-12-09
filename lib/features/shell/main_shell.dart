import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/session.dart';
import '../attendance/attendance_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_screen.dart';
import '../../widgets/ui.dart';
import '../requests/requests_screen.dart';

final tabProvider = StateProvider<int>((ref) => 0);

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const _items = [
    (Icons.home_rounded, 'الرئيسية'),
    (Icons.fingerprint_rounded, 'الحضور'),
    (Icons.inbox_rounded, 'الطلبات'),
    (Icons.person_rounded, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perms = ref.watch(permsProvider);
    if (perms.mustChangePin) return const ForcedPinChange();
    // tab index -> (screen index in the stack); hidden tabs are dropped from the bar
    final visible = [0, if (perms.attendance) 1, if (perms.requests || perms.timeoff || perms.advances) 2, 3];
    var tab = ref.watch(tabProvider);
    if (!visible.contains(tab)) tab = 0;
    final pending = ref.watch(requestsProvider).valueOrNull?.where((r) => r['status'] == 'pending').length ?? 0;
    return Scaffold(
      backgroundColor: Brand.bg,
      extendBody: true,
      body: IndexedStack(index: tab, children: const [HomeScreen(), AttendanceScreen(), RequestsScreen(), ProfileScreen()]),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 74,
              decoration: BoxDecoration(
                color: const Color(0xF2FFFFFF),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x523A1758), blurRadius: 40, offset: Offset(0, 16), spreadRadius: -12)],
              ),
              child: Row(children: [
                for (final i in visible)
                  Expanded(
                    child: _NavItem(
                      icon: _items[i].$1,
                      label: _items[i].$2,
                      on: tab == i,
                      badge: i == 2 ? pending : 0,
                      onTap: () => ref.read(tabProvider.notifier).state = i,
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.on, required this.onTap, this.badge = 0});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  final int badge;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Stack(clipBehavior: Clip.none, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 54,
            height: 30,
            decoration: BoxDecoration(gradient: on ? Brand.grad : null, borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, size: 22, color: on ? Colors.white : const Color(0xFF6A6374)),
          ),
          if (badge > 0)
            Positioned(
              top: -4,
              left: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                decoration: BoxDecoration(color: const Color(0xFFF48CC0), borderRadius: BorderRadius.circular(9)),
                alignment: Alignment.center,
                child: Text('$badge', style: const TextStyle(color: Brand.p9, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w700 : FontWeight.w600, color: on ? Brand.deep : const Color(0xFF6A6374))),
      ]),
    );
  }
}


/// Shown instead of the app when HR ticked "Change PIN at next login".
class ForcedPinChange extends ConsumerStatefulWidget {
  const ForcedPinChange({super.key});
  @override
  ConsumerState<ForcedPinChange> createState() => _ForcedPinChangeState();
}

class _ForcedPinChangeState extends ConsumerState<ForcedPinChange> {
  final _cur = TextEditingController(), _new = TextEditingController(), _again = TextEditingController();
  String? _err;
  bool _busy = false;

  Future<void> _save() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_new.text)) return setState(() => _err = 'الرمز الجديد 6 أرقام');
    if (_new.text != _again.text) return setState(() => _err = 'الرمزين مش متطابقين');
    setState(() { _busy = true; _err = null; });
    try {
      await ref.read(apiProvider).post('/auth/change-pin', {'current_pin': _cur.text, 'new_pin': _new.text});
      ref.invalidate(meProvider);
    } on ApiException catch (e) {
      setState(() { _busy = false; _err = e.message; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuraPage(
      title: 'غيّر رمزك',
      subtitle: 'الموارد البشرية طلبت تغيير الرمز قبل ما تكمل',
      children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppField(label: 'الرمز الحالي', controller: _cur, obscure: true, keyboardType: TextInputType.number, maxLength: 6),
            const SizedBox(height: 12),
            AppField(label: 'الرمز الجديد', controller: _new, obscure: true, keyboardType: TextInputType.number, maxLength: 6),
            const SizedBox(height: 12),
            AppField(label: 'أكّد الرمز الجديد', controller: _again, obscure: true, keyboardType: TextInputType.number, maxLength: 6, error: _err),
          ]),
        ),
        GradButton(label: 'حفظ ومتابعة', busy: _busy, onPressed: _save),
      ],
    );
  }
}

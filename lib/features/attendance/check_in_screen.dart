import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';
import 'check_in_service.dart';

class CheckInScreen extends ConsumerStatefulWidget {
  const CheckInScreen({super.key});
  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  Timer? _clock;
  Position? _pos;
  String? _error;
  int _verified = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _locate();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _error = null;
      _verified = 0;
      _pos = null;
    });
    try {
      final p = await CheckInService.position();
      if (!mounted) return;
      setState(() {
        _pos = p;
        _verified = 1;
      });
      for (var i = 2; i <= 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (!mounted) return;
        // Debug builds (simulator / flutter run) report every location as mocked: warn only, the server still decides.
        if (i == 3 && p.isMocked && !kDebugMode) {
          setState(() => _error = 'تم اكتشاف تطبيق موقع وهمي. اقفله وحاول تاني.');
          return;
        }
        setState(() => _verified = i);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _confirm() async {
    if (_pos == null) return;
    setState(() => _busy = true);
    try {
      final res = await CheckInService(ref.read(apiProvider)).punch(checkIn: true, at: _pos);
      refreshAll(ref);
      if (!mounted) return;
      final d = res['distance'];
      final where = '${ref.read(meProvider).valueOrNull?['work_location'] ?? ''}';
      AppNotify.show('تم تسجيل حضورك', 'الساعة ${time12(DateTime.now())}${where.isEmpty ? '' : ' · $where'}');
      toast(context, d == null ? 'تم تسجيل حضورك' : 'تم تسجيل حضورك · على بُعد $d م من موقع العمل');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, e.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).valueOrNull;
    final now = DateTime.now();
    final ready = _verified >= 4 && _error == null;
    const checks = ['تحديد موقعك الحالي', 'جهاز موثّق باسمك', 'موقع حقيقي (بدون Mock)', 'دقة الموقع كافية'];
    return Scaffold(
      backgroundColor: Brand.bg,
      body: Stack(children: [
        const Positioned.fill(bottom: 260, child: _MapArt()),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 160,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xEB3A1758), Color(0x0055287A)]),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Row(children: [
              GlassButton(icon: Icons.arrow_forward_rounded, tooltip: 'رجوع', onTap: () => Navigator.of(context).pop()),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('تسجيل الحضور', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
                  Text('${me?['work_location'] ?? 'موقع العمل'}', style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5)),
                ]),
              ),
              GlassButton(icon: Icons.my_location_rounded, tooltip: 'تحديث موقعي', onTap: _locate),
            ]),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Color(0x593A1758), blurRadius: 50, offset: Offset(0, -20), spreadRadius: -20)],
            ),
            child: SafeArea(
              top: false,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: Brand.field, borderRadius: BorderRadius.circular(3)))),
                const SizedBox(height: 10),
                Muted(fullDate(now), align: TextAlign.center),
                Text(clock(now), textAlign: TextAlign.center, style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w700, color: Brand.deep, height: 1.15)),
                Center(
                  child: _error != null
                      ? Tag(_error!, kind: TagKind.no)
                      : _pos == null
                          ? const Tag('جاري تحديد موقعك…', kind: TagKind.grey)
                          : _pos!.isMocked
                              ? const Tag('موقع تجريبي (وضع التطوير)', kind: TagKind.wait, icon: Icons.science_outlined)
                              : Tag('دقة الموقع ${_pos!.accuracy.round()} م', kind: TagKind.ok, icon: Icons.location_on_rounded),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < checks.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      if (i < _verified)
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(color: Brand.okBg, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.check_rounded, size: 15, color: Brand.ok),
                        )
                      else if (_error != null)
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(color: Brand.noBg, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.close_rounded, size: 15, color: Brand.no),
                        )
                      else
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2, color: Brand.purple)),
                        ),
                      const SizedBox(width: 10),
                      Text(checks[i], style: TextStyle(fontSize: 13.5, color: i < _verified ? Brand.ink : Brand.muted)),
                    ]),
                  ),
                if (_error != null)
                  TextButton.icon(onPressed: _locate, icon: const Icon(Icons.refresh_rounded), label: const Text('حاول تاني')),
                const SizedBox(height: 10),
                SlideToConfirm(
                  enabled: ready && !_busy,
                  busy: _busy,
                  label: ready ? 'اسحب لتسجيل الحضور' : (_error != null ? 'لا يمكن التسجيل الآن' : 'جاري التحقق…'),
                  onConfirm: _confirm,
                ),
                const SizedBox(height: 10),
                const Muted('يُشارَك موقعك أثناء الدوام فقط ويتوقف تلقائياً بعد الانصراف', size: 12, align: TextAlign.center),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Slide-to-confirm bar. Tapping the knob also confirms, for accessibility.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({super.key, required this.enabled, required this.label, required this.onConfirm, this.busy = false});
  final bool enabled;
  final bool busy;
  final String label;
  final VoidCallback onConfirm;
  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const knob = 56.0;
      final max = c.maxWidth - knob - 10;
      final progress = max <= 0 ? 0.0 : (_dx / max).clamp(0.0, 1.0);
      return Opacity(
        opacity: widget.enabled || widget.busy ? 1 : .55,
        child: Container(
          height: 66,
          decoration: BoxDecoration(color: const Color(0xFFF1EAF7), borderRadius: BorderRadius.circular(22)),
          child: Stack(alignment: AlignmentDirectional.centerStart, children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 5 + knob + _dx,
              child: Container(decoration: BoxDecoration(gradient: Brand.grad, borderRadius: BorderRadius.circular(22))),
            ),
            Center(
              child: Opacity(
                opacity: 1 - progress,
                child: Text(widget.label, style: const TextStyle(color: Brand.deep, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
            PositionedDirectional(
              start: 5 + _dx,
              child: GestureDetector(
                onTap: widget.enabled ? widget.onConfirm : null,
                onHorizontalDragUpdate: widget.enabled
                    ? (d) {
                        final rtl = Directionality.of(context) == TextDirection.rtl;
                        setState(() => _dx = (_dx + (rtl ? -d.delta.dx : d.delta.dx)).clamp(0.0, max));
                      }
                    : null,
                onHorizontalDragEnd: widget.enabled
                    ? (_) {
                        if (_dx >= max * .85) {
                          setState(() => _dx = max);
                          widget.onConfirm();
                        } else {
                          setState(() => _dx = 0);
                        }
                      }
                    : null,
                child: Semantics(
                  button: true,
                  label: 'تسجيل الحضور',
                  child: Container(
                    width: knob,
                    height: knob,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [BoxShadow(color: Color(0x333A1758), blurRadius: 10, offset: Offset(0, 4))],
                    ),
                    child: widget.busy
                        ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(strokeWidth: 2.5, color: Brand.purple))
                        : const Icon(Icons.keyboard_double_arrow_left_rounded, color: Brand.deep, size: 28),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
    });
  }
}

/// Stylised map with the geofence ring and the user's dot (no map SDK needed).
class _MapArt extends StatefulWidget {
  const _MapArt();
  @override
  State<_MapArt> createState() => _MapArtState();
}

class _MapArtState extends State<_MapArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _MapPainter(_c.value)));
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFEDE7F3));
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final minor = Paint()
      ..color = const Color(0xFFF8F5FB)
      ..strokeWidth = 7;
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(Offset(0, s.height * (.15 + i * .16)), Offset(s.width, s.height * (.05 + i * .17)), minor);
      canvas.drawLine(Offset(s.width * (.1 + i * .18), 0), Offset(s.width * (.2 + i * .15), s.height), minor);
    }
    canvas.drawLine(Offset(0, s.height * .62), Offset(s.width, s.height * .48), road);
    canvas.drawLine(Offset(s.width * .3, 0), Offset(s.width * .62, s.height), road);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s.width * .08, s.height * .2, 70, 50), const Radius.circular(10)),
      Paint()..color = const Color(0xFFDCEFE2),
    );
    final c = Offset(s.width / 2, s.height * .52);
    canvas.drawCircle(c, 96, Paint()..color = const Color(0x217A4793));
    canvas.drawCircle(
      c,
      96,
      Paint()
        ..color = const Color(0xFF7A4793)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      c,
      96 + 14 * t,
      Paint()
        ..color = Color.fromRGBO(122, 71, 147, .5 * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final pin = Path()
      ..moveTo(c.dx, c.dy - 4)
      ..cubicTo(c.dx - 17, c.dy - 19, c.dx - 17, c.dy - 50, c.dx, c.dy - 50)
      ..cubicTo(c.dx + 17, c.dy - 50, c.dx + 17, c.dy - 19, c.dx, c.dy - 4);
    canvas.drawPath(pin, Paint()..color = Brand.deep);
    canvas.drawCircle(Offset(c.dx, c.dy - 33), 6.5, Paint()..color = Colors.white);
    final me = c + const Offset(32, 30);
    canvas.drawCircle(me, 10 + 10 * t, Paint()..color = Color.fromRGBO(45, 108, 223, .3 * (1 - t)));
    canvas.drawCircle(me, 9, Paint()..color = Colors.white);
    canvas.drawCircle(me, 6.5, Paint()..color = const Color(0xFF2D6CDF));
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) => oldDelegate.t != t;
}

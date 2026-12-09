import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';

/// One screen: company box, then the sign-in box, stacked glass cards on the brand gradient.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _server = TextEditingController();
  final _code = TextEditingController();
  final _pin = TextEditingController();
  bool _verifying = false, _busy = false, _showPin = false;
  String? _company, _serverVersion;
  String? _errServer, _errCode, _errPin;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    _server.text = s.serverUrl ?? '';
    _company = s.companyName;
  }

  Future<bool> _verify() async {
    if (_server.text.trim().isEmpty) {
      setState(() => _errServer = 'اكتب رابط سيرفر أودو، أو demo للتجربة');
      return false;
    }
    setState(() {
      _verifying = true;
      _errServer = null;
    });
    try {
      final url = ApiClient.normalizeUrl(_server.text);
      final info = await ref.read(apiProvider).info(url);
      final company = (info['company'] as Map)['name'] as String;
      await ref.read(sessionProvider).setServer(url, company);
      setState(() {
        _company = company;
        _serverVersion = '${info['server_version']}';
        _server.text = url;
      });
      return true;
    } on ApiException catch (e) {
      setState(() {
        _company = null;
        _errServer = e.message;
      });
      return false;
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _login() async {
    setState(() {
      _errCode = _code.text.trim().isEmpty ? 'اكتب رقمك الوظيفي' : null;
      _errPin = RegExp(r'^\d{6}$').hasMatch(_pin.text) ? null : 'الرمز 6 أرقام';
    });
    if (_errCode != null || _errPin != null) return;
    if (_company == null && !await _verify()) return;
    setState(() => _busy = true);
    final session = ref.read(sessionProvider);
    final deviceName = await _deviceName();
    try {
      final data = await ref.read(apiProvider).post('/auth/login', {
        'employee_code': _code.text.trim(),
        'pin': _pin.text,
        'device_id': session.deviceId,
        'device_name': deviceName,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'app_version': '1.0.0',
      }) as Map;
      await session.signIn(data['token'] as String, (data['employee'] as Map)['name'] as String);
    } on ApiException catch (e) {
      setState(() => _errPin = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _deviceName() async {
    if (kIsWeb) return 'Browser';
    try {
      final info = DeviceInfoPlugin();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final i = await info.iosInfo;
        return '${i.name} (${i.utsname.machine})';
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final a = await info.androidInfo;
        return '${a.manufacturer} ${a.model}';
      }
    } catch (_) {}
    return defaultTargetPlatform.name;
  }

  Widget _glass({required Widget child}) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0x1AFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: child,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ok = _company != null;
    final now = DateTime.now();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: Brand.loginBg),
        child: Stack(children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(-0.9, -1), radius: 0.8, colors: [Color(0x73E879B0), Color(0x00E879B0)]),
            ),
          ),
          const Positioned(
            right: -120,
            top: -30,
            child: Opacity(opacity: .08, child: Icon(Icons.all_inclusive_rounded, size: 420, color: Colors.white)),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
              children: [
                Row(children: [
                  const Icon(Icons.all_inclusive_rounded, color: Colors.white, size: 30),
                  const SizedBox(width: 8),
                  const Text('Unlimited HR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  const Spacer(),
                  GlassButton(label: 'EN', onTap: () => toast(context, 'الإنجليزي قريباً')),
                ]),
                const SizedBox(height: 16),
                _glass(
                  child: Row(children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Color(ok ? 0x24FFFFFF : 0x1AFFFFFF),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: const Color(0x66FFFFFF), width: ok ? 1 : 1.5),
                      ),
                      alignment: Alignment.center,
                      child: ok
                          ? Text(initials(_company!), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 19))
                          : const Icon(Icons.apartment_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (ok) const Text('بوابة الموظف', style: TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
                        Text(ok ? _company! : 'بوابة الموظف',
                            style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, height: 1.35)),
                        if (!ok) const Text('اكتب رابط شركتك عشان تبدأ', style: TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
                      ]),
                    ),
                    if (ok)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0x2E6EE7A8), borderRadius: BorderRadius.circular(999)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.verified_user_rounded, size: 12, color: Color(0xFFB6F0CF)),
                          SizedBox(width: 4),
                          Text('موثّق', style: TextStyle(color: Color(0xFFB6F0CF), fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 10),
                _glass(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AppField(
                      dark: true,
                      label: 'رابط سيرفر أودو',
                      controller: _server,
                      icon: Icons.public_rounded,
                      hint: 'https://erp.company.com',
                      ltr: true,
                      keyboardType: TextInputType.url,
                      error: _errServer,
                      onChanged: (_) {
                        if (_company != null) setState(() => _company = null);
                      },
                      helper: Text(
                        ok ? 'Odoo ${_serverVersion ?? ''} · متصل' : 'تكتبه مرة واحدة ويتحفظ على جهازك',
                        style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12),
                      ),
                      suffix: _verifying
                          ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                          : ok
                              ? const Icon(Icons.check_circle_rounded, color: Brand.ok)
                              : Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 6),
                                  child: TextButton(
                                    onPressed: _verify,
                                    style: TextButton.styleFrom(
                                      backgroundColor: Brand.tint,
                                      foregroundColor: Brand.deep,
                                      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                    ),
                                    child: const Text('تحقق'),
                                  ),
                                ),
                    ),
                    const SizedBox(height: 14),
                    AppField(dark: true, label: 'الرقم الوظيفي', controller: _code, icon: Icons.badge_outlined, ltr: true, error: _errCode),
                    const SizedBox(height: 14),
                    AppField(
                      dark: true,
                      label: 'كلمة المرور (PIN)',
                      controller: _pin,
                      icon: Icons.lock_outline_rounded,
                      hint: '••••••',
                      obscure: !_showPin,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      error: _errPin,
                      labelTrailing: GestureDetector(
                        onTap: () => toast(context, 'تواصل مع الموارد البشرية لإعادة تعيين الرمز'),
                        child: const Text('نسيت الرمز؟', style: TextStyle(color: Color(0xFFE9D8F7), fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ),
                      suffix: IconButton(
                        tooltip: _showPin ? 'إخفاء الرمز' : 'إظهار الرمز',
                        icon: Icon(_showPin ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: const Color(0xFF837B8E)),
                        onPressed: () => setState(() => _showPin = !_showPin),
                      ),
                    ),
                    const SizedBox(height: 18),
                    GradButton(label: 'تسجيل الدخول', busy: _busy, onPressed: _login),
                  ]),
                ),
                const SizedBox(height: 16),
                Text('${fullDate(now)} · ${time12(now)}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12)),
                const SizedBox(height: 6),
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.lock_rounded, size: 13, color: Color(0x99FFFFFF)),
                  SizedBox(width: 4),
                  Text('اتصال مشفّر · Odoo 18 · 19 · 20 · v1.0', style: TextStyle(color: Color(0x99FFFFFF), fontSize: 11.5)),
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

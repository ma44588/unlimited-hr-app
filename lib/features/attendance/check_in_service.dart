import 'package:geolocator/geolocator.dart';

import '../../core/api_client.dart';

/// Gets the current position and sends a check-in or check-out to Odoo.
class CheckInService {
  CheckInService(this._api);
  final ApiClient _api;

  static Future<Position> position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw ApiException('location_off', 'شغّل خدمة الموقع في الموبايل');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.deniedForever) {
      throw ApiException('location_denied', 'إذن الموقع مقفول. افتح الإعدادات ← Unlimited HR ← الموقع واختار "أثناء الاستخدام".');
    }
    if (perm == LocationPermission.denied) {
      throw ApiException('location_denied', 'اسمح للتطبيق باستخدام الموقع عشان تسجّل حضورك');
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
    } catch (_) {
      // No fix in time (common indoors or on a simulator with no location set): use the last known one if recent.
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && DateTime.now().difference(last.timestamp).inMinutes < 5) return last;
      throw ApiException('location_timeout', 'مش قادر أحدد موقعك. اتأكد إن الـ GPS شغال وجرّب تاني في مكان مفتوح.');
    }
  }

  Future<Map<String, dynamic>> punch({required bool checkIn, Position? at}) async {
    final p = at ?? await position();
    final data = await _api.post('/attendance/check', {
      'action': checkIn ? 'in' : 'out',
      'latitude': p.latitude,
      'longitude': p.longitude,
      'accuracy': p.accuracy,
      'is_mock': p.isMocked,
    });
    return Map<String, dynamic>.from(data as Map);
  }
}

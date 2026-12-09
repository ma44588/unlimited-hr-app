import 'package:dio/dio.dart';

import 'fake_backend.dart';
import 'session.dart';

class ApiException implements Exception {
  ApiException(this.code, this.message, [this.status]);
  final String code;
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Talks to the us_hr_mobile_api addon (/api/hr/v1). See docs/api.md.
/// Type "demo" as the server URL to use [FakeBackend] instead of a real Odoo.
class ApiClient {
  ApiClient(this._session);
  final Session _session;
  Session get session => _session;

  static const demo = 'demo';

  static String normalizeUrl(String input) {
    var url = input.trim();
    if (url.toLowerCase() == demo) return demo;
    if (!url.startsWith('http://') && !url.startsWith('https://')) url = 'https://$url';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  Dio _dio(String serverUrl) {
    final dio = Dio(BaseOptions(
      baseUrl: '$serverUrl/api/hr/v1',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 25),
      contentType: 'application/json',
    ));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final token = _session.token;
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      options.headers['X-Device-Id'] = _session.deviceId;
      handler.next(options);
    }));
    return dio;
  }

  Future<dynamic> _call(String method, String path,
      {Map<String, dynamic>? body, Map<String, dynamic>? query, String? server}) async {
    final url = server ?? _session.serverUrl;
    if (url == null) throw ApiException('no_server', 'اكتب رابط سيرفر أودو أولاً');
    if (url == demo) return FakeBackend.instance.handle(method, path, body);
    try {
      final dio = _dio(url);
      final res = method == 'GET'
          ? await dio.get(path, queryParameters: query)
          : await dio.post(path, data: body);
      final payload = res.data;
      if (payload is! Map) throw ApiException('bad_response', 'رد غير متوقع من السيرفر');
      return payload['data'];
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 404 && data is! Map) {
        throw ApiException('not_found', 'الخاصية دي مش متاحة على السيرفر ده لسه', 404);
      }
      if (data is Map && data['error'] is Map) {
        final err = data['error'] as Map;
        if (e.response?.statusCode == 401 && err['code'] == 'unauthorized') await _session.signOut();
        final code = '${err['code']}';
        throw ApiException(code, _arabic(code, err) ?? '${err['message']}', e.response?.statusCode);
      }
      throw ApiException('network', 'تعذّر الاتصال بالسيرفر. تأكد من الرابط والإنترنت.');
    }
  }

  /// Arabic text for the API's known error codes (the server answers in the company language).
  static String? _arabic(String code, Map err) => switch (code) {
        'mock_location' => 'تم رفض الموقع لأنه موقع وهمي. اقفل أي تطبيق بيغيّر الموقع وحاول تاني.',
        'outside_geofence' => err['distance'] != null
            ? 'أنت برا نطاق موقع العمل (على بُعد ${err['distance']} م، والمسموح ${err['radius'] ?? ''} م).'
            : 'أنت برا نطاق موقع العمل.',
        'already_checked_in' => 'أنت مسجّل حضور بالفعل.',
        'not_checked_in' => 'لم تسجّل حضورك بعد.',
        'photo_required' => 'لازم تصوّر سيلفي عشان تسجّل الحضور.',
        'invalid_credentials' => 'الرقم الوظيفي أو الرمز غلط.',
        'locked' => 'الحساب اتقفل مؤقتاً بسبب محاولات غلط كتير. جرّب بعد شوية أو كلّم الموارد البشرية.',
        'device_not_allowed' => 'الحساب ده مربوط بموبايل تاني. اطلب من الموارد البشرية فك الربط.',
        'unauthorized' => 'انتهت الجلسة. سجّل دخولك تاني.',
        'feature_disabled' => 'الخاصية دي مش مفعّلة لحسابك.',
        'forbidden' => 'مش مسموح لك بالإجراء ده.',
        'server_error' => 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.',
        _ => null,
      };

  /// Notifications inbox. Servers without the endpoint yet return an empty list.
  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    try {
      final data = await get('/notifications');
      return [for (final x in (data as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    } on ApiException catch (e) {
      if (e.code == 'not_found') return const [];
      rethrow;
    }
  }

  Future<Map<String, dynamic>> info(String serverUrl) async =>
      Map<String, dynamic>.from(await _call('GET', '/info', server: serverUrl) as Map);

  /// Raw file download (e.g. a payslip PDF). Errors are mapped like every other call.
  Future<List<int>> download(String path) async {
    final url = _session.serverUrl;
    if (url == null) throw ApiException('no_server', 'اكتب رابط سيرفر أودو أولاً');
    if (url == demo) throw ApiException('demo', 'التحميل غير متاح في الوضع التجريبي');
    try {
      final res = await _dio(url).get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      return res.data ?? const [];
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404) throw ApiException('not_found', 'الملف غير موجود', 404);
      if (code == 401) {
        await _session.signOut();
        throw ApiException('unauthorized', 'انتهت الجلسة. سجّل دخولك تاني.', 401);
      }
      throw ApiException('network', 'تعذّر تحميل الملف. حاول تاني.');
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _call('GET', path, query: query);

  Future<dynamic> post(String path, Map<String, dynamic> body) => _call('POST', path, body: body);
}

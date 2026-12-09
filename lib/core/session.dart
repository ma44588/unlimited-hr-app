import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';

/// Server URL, token and device id, kept in secure storage.
class Session extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();

  String? serverUrl;
  String? companyName;
  String? token;
  String? employeeName;
  String deviceId = '';

  bool get isSignedIn => token != null && serverUrl != null;
  bool get isDemo => serverUrl == ApiClient.demo;

  Future<void> load() async {
    serverUrl = await _storage.read(key: 'server_url');
    companyName = await _storage.read(key: 'company_name');
    token = await _storage.read(key: 'token');
    employeeName = await _storage.read(key: 'employee_name');
    deviceId = await _storage.read(key: 'device_id') ?? _newDeviceId();
    await _storage.write(key: 'device_id', value: deviceId);
  }

  static String _newDeviceId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> setServer(String url, String company) async {
    serverUrl = url;
    companyName = company;
    await _storage.write(key: 'server_url', value: url);
    await _storage.write(key: 'company_name', value: company);
    notifyListeners();
  }

  Future<void> signIn(String newToken, String name) async {
    token = newToken;
    employeeName = name;
    await _storage.write(key: 'token', value: newToken);
    await _storage.write(key: 'employee_name', value: name);
    notifyListeners();
  }

  Future<void> signOut() async {
    token = null;
    await _storage.delete(key: 'token');
    notifyListeners();
  }
}

final sessionProvider = ChangeNotifierProvider<Session>((ref) => Session());
final apiProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(sessionProvider)));

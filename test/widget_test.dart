import 'package:flutter_test/flutter_test.dart';
import 'package:unlimited_hr/core/api_client.dart';
import 'package:unlimited_hr/core/format.dart';

void main() {
  test('demo server url stays demo', () {
    expect(ApiClient.normalizeUrl(' DEMO '), 'demo');
    expect(ApiClient.normalizeUrl('erp.example.com/'), 'https://erp.example.com');
  });

  test('money formatting', () {
    expect(money(4500), '4,500');
    expect(money(11272.5, digits: 2), '11,272.50');
  });

  test('initials', () {
    expect(initials('أحمد العتيبي'), 'أا');
  });
}

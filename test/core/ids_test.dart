import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/core/ids.dart';

void main() {
  test('room id is 12 url-safe chars', () {
    final id = generateId(12);
    expect(id.length, 12);
    expect(RegExp(r'^[A-Za-z0-9]+$').hasMatch(id), true);
  });
  test('ids are unique across many calls', () {
    final ids = {for (var i = 0; i < 1000; i++) generateId(12)};
    expect(ids.length, 1000);
  });
}

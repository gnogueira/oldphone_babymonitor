import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/core/result.dart';

void main() {
  test('ok holds a value', () {
    final r = Result.ok(42);
    expect(r.isOk, true);
    expect(r.valueOrNull, 42);
  });
  test('err holds a message', () {
    final r = Result<int>.err('boom');
    expect(r.isOk, false);
    expect(r.errorOrNull, 'boom');
    expect(r.valueOrNull, null);
  });
}

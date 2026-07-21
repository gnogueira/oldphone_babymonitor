import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/common/connection_state.dart';

void main() {
  test('backoff doubles then caps', () {
    final b = Backoff(base: Duration(seconds: 1), max: Duration(seconds: 8));
    expect(b.next().inSeconds, 1);
    expect(b.next().inSeconds, 2);
    expect(b.next().inSeconds, 4);
    expect(b.next().inSeconds, 8);
    expect(b.next().inSeconds, 8); // capped
  });
  test('reset returns to base', () {
    final b = Backoff(base: Duration(seconds: 1), max: Duration(seconds: 8));
    b.next();
    b.next();
    b.reset();
    expect(b.next().inSeconds, 1);
  });
}

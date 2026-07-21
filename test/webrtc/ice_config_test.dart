import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/webrtc/ice_config.dart';

void main() {
  test('includes at least one STUN server', () {
    final servers = iceServers();
    expect(servers.any((s) => (s['urls'] as String).startsWith('stun:')), true);
  });
}

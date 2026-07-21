import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/signaling/signaling_models.dart';

void main() {
  test('SdpMessage round-trips through JSON', () {
    const m = SdpMessage(type: 'offer', sdp: 'v=0...');
    expect(SdpMessage.fromJson(m.toJson()), m);
  });
  test('IceCandidateMessage round-trips through JSON', () {
    const c = IceCandidateMessage(
        candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0);
    expect(IceCandidateMessage.fromJson(c.toJson()), c);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/receiver/talk_back_controller.dart';

class _FakeTrack implements ToggleableTrack {
  bool enabled = false;
  @override
  set enabledState(bool v) => enabled = v;
}

void main() {
  test('press enables, release disables the mic track', () {
    final track = _FakeTrack();
    final c = TalkBackController(track);
    c.press();
    expect(track.enabled, true);
    c.release();
    expect(track.enabled, false);
  });
}

abstract class ToggleableTrack {
  set enabledState(bool value);
}

class TalkBackController {
  final ToggleableTrack _track;
  TalkBackController(this._track) {
    _track.enabledState = false;
  }
  void press() => _track.enabledState = true;
  void release() => _track.enabledState = false;
}

import 'package:flutter_webrtc/flutter_webrtc.dart';

class Capture {
  MediaStream? _stream;
  MediaStream? get stream => _stream;

  Future<MediaStream> start({bool front = false}) async {
    _stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {
        'facingMode': front ? 'user' : 'environment',
        'width': 640,
        'height': 480,
      },
    });
    return _stream!;
  }

  Future<void> setTorch(bool on) async {
    final track = _stream?.getVideoTracks().firstOrNull;
    if (track != null) await track.setTorch(on);
  }

  Future<void> stop() async {
    await _stream?.dispose();
    _stream = null;
  }
}

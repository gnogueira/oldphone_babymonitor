import 'dart:math';
import 'dart:typed_data';

class CryDetector {
  final double threshold;
  final int sustainedFrames;
  int _count = 0;
  CryDetector({required this.threshold, required this.sustainedFrames});

  /// Returns true on the frame where sustained loudness crosses the threshold.
  bool process(Float32List frame) {
    final rms = _rms(frame);
    if (rms >= threshold) {
      _count++;
      if (_count >= sustainedFrames) {
        _count = 0;
        return true;
      }
    } else {
      _count = 0;
    }
    return false;
  }

  double _rms(Float32List f) {
    if (f.isEmpty) return 0;
    var sum = 0.0;
    for (final s in f) {
      sum += s * s;
    }
    return sqrt(sum / f.length);
  }
}

import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/transmitter/motion_detector.dart';

void main() {
  test('identical frames report no motion', () {
    final det = MotionDetector(changedPixelFraction: 0.1, pixelDelta: 20);
    final a = Uint8List.fromList(List.filled(100, 100));
    det.process(a);
    expect(det.process(a), false);
  });
  test('large change reports motion', () {
    final det = MotionDetector(changedPixelFraction: 0.1, pixelDelta: 20);
    final a = Uint8List.fromList(List.filled(100, 0));
    final b = Uint8List.fromList(List.filled(100, 255));
    det.process(a);
    expect(det.process(b), true);
  });
}

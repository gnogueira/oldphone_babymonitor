import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/transmitter/cry_detector.dart';

void main() {
  final det = CryDetector(threshold: 0.3, sustainedFrames: 3);

  test('quiet frames do not trigger', () {
    final quiet = Float32List.fromList(List.filled(128, 0.01));
    for (var i = 0; i < 5; i++) {
      expect(det.process(quiet), false);
    }
  });

  test('loud sustained frames trigger after threshold count', () {
    final loud = Float32List.fromList(List.filled(128, 0.9));
    expect(det.process(loud), false); // 1
    expect(det.process(loud), false); // 2
    expect(det.process(loud), true); // 3 -> triggers
  });

  test('resets when it goes quiet', () {
    final loud = Float32List.fromList(List.filled(128, 0.9));
    final quiet = Float32List.fromList(List.filled(128, 0.0));
    det.process(loud);
    det.process(quiet); // resets counter
    expect(det.process(loud), false);
  });
}

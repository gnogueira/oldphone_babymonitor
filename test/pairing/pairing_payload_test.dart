import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/pairing/pairing_payload.dart';

void main() {
  test('encodes and decodes room + secret', () {
    const p = PairingPayload(roomId: 'room1', secret: 's3cr3t');
    final decoded = PairingPayload.decode(p.encode());
    expect(decoded, p);
  });
  test('returns null on malformed input', () {
    expect(PairingPayload.decode('not-json'), null);
  });
}

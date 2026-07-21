import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:baby_monitor/pairing/pairing_payload.dart';
import 'package:baby_monitor/pairing/qr_display_screen.dart';

void main() {
  testWidgets('renders a QR keyed to the encoded payload', (tester) async {
    const payload = PairingPayload(roomId: 'room1', secret: 's');
    await tester.pumpWidget(
        MaterialApp(home: QrDisplayScreen(payload: payload)));
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.byKey(ValueKey(payload.encode())), findsOneWidget);
  });
}

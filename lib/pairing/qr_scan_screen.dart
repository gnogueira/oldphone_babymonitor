import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'pairing_payload.dart';

class QrScanScreen extends StatelessWidget {
  final void Function(PairingPayload) onPaired;
  const QrScanScreen({super.key, required this.onPaired});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan the crib camera')),
        body: MobileScanner(onDetect: (capture) {
          for (final b in capture.barcodes) {
            final raw = b.rawValue;
            if (raw == null) continue;
            final payload = PairingPayload.decode(raw);
            if (payload != null) {
              onPaired(payload);
              break;
            }
          }
        }),
      );
}

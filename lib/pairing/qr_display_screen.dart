import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'pairing_payload.dart';

class QrDisplayScreen extends StatelessWidget {
  final PairingPayload payload;
  const QrDisplayScreen({super.key, required this.payload});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pair a parent phone')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Scan this with the parent phone'),
              const SizedBox(height: 24),
              QrImageView(
                key: ValueKey(payload.encode()),
                data: payload.encode(),
                size: 260,
              ),
            ],
          ),
        ),
      );
}

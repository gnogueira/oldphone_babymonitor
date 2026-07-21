import 'dart:convert';
import 'package:flutter/foundation.dart';

@immutable
class PairingPayload {
  final String roomId;
  final String secret;
  const PairingPayload({required this.roomId, required this.secret});

  String encode() => 'babymon:${jsonEncode({'r': roomId, 's': secret})}';

  static PairingPayload? decode(String raw) {
    if (!raw.startsWith('babymon:')) return null;
    try {
      final j = jsonDecode(raw.substring('babymon:'.length));
      return PairingPayload(roomId: j['r'] as String, secret: j['s'] as String);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is PairingPayload && other.roomId == roomId && other.secret == secret;
  @override
  int get hashCode => Object.hash(roomId, secret);
}

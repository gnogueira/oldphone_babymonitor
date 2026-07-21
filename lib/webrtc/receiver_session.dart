import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../signaling/signaling_client.dart';
import 'peer_connection.dart';

class ReceiverSession {
  final SignalingClient signaling;
  final String roomId;
  final String participantId;
  final void Function(MediaStream) onRemoteStream;

  late final PeerConnection _pc;
  final List<Function> _subs = [];

  ReceiverSession({
    required this.signaling,
    required this.roomId,
    required this.participantId,
    required this.onRemoteStream,
  });

  Future<void> connect(MediaStream localMicOnly) async {
    _pc = PeerConnection(
      onLocalCandidate: (c) =>
          signaling.addAnswerCandidate(roomId, participantId, c),
      onRemoteStream: onRemoteStream,
    );
    await _pc.init();
    await _pc.addLocalStream(localMicOnly); // for talk-back; muted initially
    final offer = await _pc.createOffer();
    await signaling.setOffer(roomId, participantId, offer);

    _subs.add(signaling.watchAnswer(roomId, participantId).listen((a) async {
      await _pc.setRemote(a);
    }).cancel);
    _subs.add(signaling
        .watchOfferCandidates(roomId, participantId)
        .listen((c) => _pc.addRemoteCandidate(c))
        .cancel);
  }

  Future<void> dispose() async {
    for (final cancel in _subs) {
      cancel();
    }
    await _pc.dispose();
  }
}

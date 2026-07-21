import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../signaling/signaling_client.dart';
import 'peer_connection.dart';

class TransmitterSession {
  final SignalingClient signaling;
  final String roomId;
  final MediaStream localStream; // camera + mic
  final void Function(String participantId, MediaStream talkBack)? onTalkBack;

  final Map<String, PeerConnection> _peers = {};
  final List<Function> _subs = [];

  TransmitterSession({
    required this.signaling,
    required this.roomId,
    required this.localStream,
    this.onTalkBack,
  });

  Future<void> start() async {
    _subs.add(
        signaling.watchParticipants(roomId).listen(_onParticipant).cancel);
  }

  Future<void> _onParticipant(String participantId) async {
    if (_peers.containsKey(participantId)) return;
    final pc = PeerConnection(
      onLocalCandidate: (c) =>
          signaling.addOfferCandidate(roomId, participantId, c),
      onRemoteStream: (s) => onTalkBack?.call(participantId, s),
    );
    _peers[participantId] = pc;
    await pc.init();
    await pc.addLocalStream(localStream);

    signaling.watchOffer(roomId, participantId).listen((offer) async {
      await pc.setRemote(offer);
      final answer = await pc.createAnswer();
      await signaling.setAnswer(roomId, participantId, answer);
    });
    signaling
        .watchAnswerCandidates(roomId, participantId)
        .listen((c) => pc.addRemoteCandidate(c));
  }

  Future<void> dispose() async {
    for (final cancel in _subs) {
      cancel();
    }
    for (final pc in _peers.values) {
      await pc.dispose();
    }
    _peers.clear();
  }
}

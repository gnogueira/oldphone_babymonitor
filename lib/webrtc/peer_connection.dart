import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'ice_config.dart';
import '../signaling/signaling_models.dart';

class PeerConnection {
  RTCPeerConnection? _pc;
  final void Function(IceCandidateMessage) onLocalCandidate;
  final void Function(MediaStream) onRemoteStream;

  PeerConnection({required this.onLocalCandidate, required this.onRemoteStream});

  Future<void> init() async {
    _pc = await createPeerConnection({'iceServers': iceServers()});
    _pc!.onIceCandidate = (c) {
      if (c.candidate == null) return;
      onLocalCandidate(IceCandidateMessage(
        candidate: c.candidate!,
        sdpMid: c.sdpMid,
        sdpMLineIndex: c.sdpMLineIndex,
      ));
    };
    _pc!.onTrack = (e) {
      if (e.streams.isNotEmpty) onRemoteStream(e.streams.first);
    };
  }

  Future<void> addLocalStream(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      await _pc!.addTrack(track, stream);
    }
  }

  Future<SdpMessage> createOffer() async {
    final o = await _pc!.createOffer();
    await _pc!.setLocalDescription(o);
    return SdpMessage(type: o.type!, sdp: o.sdp!);
  }

  Future<SdpMessage> createAnswer() async {
    final a = await _pc!.createAnswer();
    await _pc!.setLocalDescription(a);
    return SdpMessage(type: a.type!, sdp: a.sdp!);
  }

  Future<void> setRemote(SdpMessage m) =>
      _pc!.setRemoteDescription(RTCSessionDescription(m.sdp, m.type));

  Future<void> addRemoteCandidate(IceCandidateMessage c) =>
      _pc!.addCandidate(RTCIceCandidate(c.candidate, c.sdpMid, c.sdpMLineIndex));

  Future<void> dispose() async {
    await _pc?.close();
    _pc = null;
  }
}

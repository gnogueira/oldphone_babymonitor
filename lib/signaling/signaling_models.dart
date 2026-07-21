import 'package:flutter/foundation.dart';

@immutable
class SdpMessage {
  final String type; // 'offer' | 'answer'
  final String sdp;
  const SdpMessage({required this.type, required this.sdp});
  Map<String, dynamic> toJson() => {'type': type, 'sdp': sdp};
  factory SdpMessage.fromJson(Map<String, dynamic> j) =>
      SdpMessage(type: j['type'] as String, sdp: j['sdp'] as String);
  @override
  bool operator ==(Object other) =>
      other is SdpMessage && other.type == type && other.sdp == sdp;
  @override
  int get hashCode => Object.hash(type, sdp);
}

@immutable
class IceCandidateMessage {
  final String candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;
  const IceCandidateMessage(
      {required this.candidate, this.sdpMid, this.sdpMLineIndex});
  Map<String, dynamic> toJson() =>
      {'candidate': candidate, 'sdpMid': sdpMid, 'sdpMLineIndex': sdpMLineIndex};
  factory IceCandidateMessage.fromJson(Map<String, dynamic> j) =>
      IceCandidateMessage(
        candidate: j['candidate'] as String,
        sdpMid: j['sdpMid'] as String?,
        sdpMLineIndex: j['sdpMLineIndex'] as int?,
      );
  @override
  bool operator ==(Object other) =>
      other is IceCandidateMessage &&
      other.candidate == candidate &&
      other.sdpMid == sdpMid &&
      other.sdpMLineIndex == sdpMLineIndex;
  @override
  int get hashCode => Object.hash(candidate, sdpMid, sdpMLineIndex);
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'signaling_models.dart';

class SignalingClient {
  final FirebaseFirestore _db;
  SignalingClient(this._db);

  DocumentReference<Map<String, dynamic>> _room(String r) =>
      _db.collection('rooms').doc(r);
  DocumentReference<Map<String, dynamic>> _participant(String r, String p) =>
      _room(r).collection('participants').doc(p);

  Future<void> createRoom(String roomId, String secret) => _room(roomId)
      .set({'secret': secret, 'createdAt': FieldValue.serverTimestamp()});

  Future<void> setOffer(String r, String p, SdpMessage o) =>
      _participant(r, p).set({'offer': o.toJson()}, SetOptions(merge: true));

  Future<SdpMessage?> getOffer(String r, String p) async {
    final snap = await _participant(r, p).get();
    final data = snap.data()?['offer'];
    return data == null ? null : SdpMessage.fromJson(Map.from(data));
  }

  Future<void> setAnswer(String r, String p, SdpMessage a) =>
      _participant(r, p).set({'answer': a.toJson()}, SetOptions(merge: true));

  Stream<SdpMessage> watchAnswer(String r, String p) => _participant(r, p)
      .snapshots()
      .map((s) => s.data()?['answer'])
      .where((a) => a != null)
      .map((a) => SdpMessage.fromJson(Map.from(a)));

  Stream<SdpMessage> watchOffer(String r, String p) => _participant(r, p)
      .snapshots()
      .map((s) => s.data()?['offer'])
      .where((o) => o != null)
      .map((o) => SdpMessage.fromJson(Map.from(o)));

  Future<void> addOfferCandidate(String r, String p, IceCandidateMessage c) =>
      _participant(r, p).collection('offerCandidates').add(c.toJson());
  Future<void> addAnswerCandidate(
          String r, String p, IceCandidateMessage c) =>
      _participant(r, p).collection('answerCandidates').add(c.toJson());

  Stream<IceCandidateMessage> watchOfferCandidates(String r, String p) =>
      _candidateStream(_participant(r, p).collection('offerCandidates'));
  Stream<IceCandidateMessage> watchAnswerCandidates(String r, String p) =>
      _candidateStream(_participant(r, p).collection('answerCandidates'));

  Stream<IceCandidateMessage> _candidateStream(
          CollectionReference<Map<String, dynamic>> col) =>
      col.snapshots().expand((snap) => snap.docChanges
          .where((c) => c.type == DocumentChangeType.added)
          .map((c) => IceCandidateMessage.fromJson(c.doc.data()!)));

  /// Emits the id of each participant added to the room (transmitter side).
  Stream<String> watchParticipants(String r) => _room(r)
      .collection('participants')
      .snapshots()
      .expand((snap) => snap.docChanges
          .where((c) => c.type == DocumentChangeType.added)
          .map((c) => c.doc.id));
}

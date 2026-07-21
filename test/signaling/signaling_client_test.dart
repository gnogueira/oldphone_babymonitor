import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/signaling/signaling_client.dart';
import 'package:baby_monitor/signaling/signaling_models.dart';

void main() {
  test('creates room and stores offer', () async {
    final db = FakeFirebaseFirestore();
    final client = SignalingClient(db);
    await client.createRoom('room1', 'secret1');
    await client.setOffer('room1', 'p1',
        const SdpMessage(type: 'offer', sdp: 'v=0'));
    final offer = await client.getOffer('room1', 'p1');
    expect(offer, const SdpMessage(type: 'offer', sdp: 'v=0'));
  });

  test('streams participant answers', () async {
    final db = FakeFirebaseFirestore();
    final client = SignalingClient(db);
    await client.createRoom('room1', 'secret1');
    final future = client.watchAnswer('room1', 'p1').first;
    await client.setAnswer('room1', 'p1',
        const SdpMessage(type: 'answer', sdp: 'v=1'));
    expect(await future, const SdpMessage(type: 'answer', sdp: 'v=1'));
  });
}

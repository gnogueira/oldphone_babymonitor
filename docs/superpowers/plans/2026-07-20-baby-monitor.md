# Baby Monitor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Flutter app that turns two old phones into a baby monitor — one phone (Transmitter) streams live video+audio from the crib to one or more parent phones (Receivers), with QR pairing, remote/internet access, two-way talk-back, cry/motion alerts, and local clip recording.

**Architecture:** A single Flutter app that can run in either role. Signaling and presence go through Firebase Firestore (free tier); live media flows peer-to-peer over WebRTC (`flutter_webrtc`) using STUN for NAT traversal. The transmitter holds one peer connection per receiver (one-to-many). Cry/motion detection runs locally on the transmitter and raises alerts to receivers via a Firestore alert document. Recordings are saved to local storage on the receiver.

**Tech Stack:** Flutter (Dart), `flutter_webrtc`, `cloud_firestore` + `firebase_core`, `mobile_scanner` (QR scan), `qr_flutter` (QR gen), `wakelock_plus` (keep screen on), `permission_handler`, `path_provider` + `shared_preferences`, `flutter_riverpod` (state), `flutter_test`/`mocktail` (tests).

---

## Reference Spec

Design spec: `docs/superpowers/specs/2026-07-20-baby-monitor-design.md`. Read it before starting — it records every product decision and the open questions (TURN fallback, alert transport, iOS background) resolved below.

## Resolved Open Questions (for this plan)

- **TURN:** v1 ships **STUN-only** (Google public STUN servers). TURN is deferred; the WebRTC wrapper exposes an `iceServers` list so a TURN entry can be added later without code changes. Manual cross-network testing (Task 21) validates whether STUN-only is sufficient.
- **Alerts:** v1 uses a **Firestore alert document** the receiver listens to (no Cloud Functions, stays in free tier). FCM/background push is out of scope for v1 (receiver must have the app open — consistent with "always-on while app is open").
- **iOS background:** Transmitter runs **foreground, screen-on (wakelock), plugged in**. The app detects backgrounding and shows a "streaming paused" banner.

## File Structure

```
lib/
  main.dart                         # app entry, Firebase init, Riverpod scope
  app.dart                          # MaterialApp + routing by role
  core/
    result.dart                     # Result<T> type for error handling
    ids.dart                        # room/participant id generation
  role/
    role.dart                       # Role enum (transmitter/receiver)
    role_repository.dart            # persist chosen role (shared_preferences)
    role_selection_screen.dart      # first-run role picker
  pairing/
    pairing_payload.dart            # {roomId, secret} encode/decode to QR string
    qr_display_screen.dart          # transmitter shows QR
    qr_scan_screen.dart             # receiver scans QR
  signaling/
    signaling_models.dart           # SdpMessage, IceCandidateMessage, ParticipantState
    signaling_client.dart           # Firestore read/write of room + participants
  webrtc/
    ice_config.dart                 # iceServers list (STUN now, TURN later)
    peer_connection.dart            # thin wrapper over RTCPeerConnection lifecycle
    transmitter_session.dart        # N peer connections, one per receiver
    receiver_session.dart           # single peer connection to transmitter
  transmitter/
    capture.dart                    # camera+mic MediaStream acquisition
    cry_detector.dart               # audio RMS threshold detection
    motion_detector.dart            # frame-diff detection
    alert_dispatcher.dart           # write alert doc to Firestore
    transmitter_screen.dart         # crib UI: preview, keep-awake, status
  receiver/
    receiver_screen.dart            # parent UI: video, controls
    talk_back_controller.dart       # push-to-talk mic enable/disable
    alert_listener.dart             # listen for alert docs, raise local notification
    recording_controller.dart       # record current stream to local file
  storage/
    recording_repository.dart       # list/save/delete local clips
  common/
    connection_state.dart           # shared connection status enum + reconnect backoff
    permissions.dart                # request camera/mic/notification permissions
test/
  ... mirrors lib/ for unit + widget tests
integration_test/
  webrtc_handshake_test.dart        # two-session handshake vs Firebase emulator
```

Split by responsibility: detection logic is isolated from capture; signaling transport is isolated from WebRTC negotiation; UI screens are thin over controllers. This keeps each file focused and testable.

---

## Phase 0 — Project scaffold & Firebase

### Task 1: Scaffold the Flutter project

**Files:**
- Create: whole Flutter project under repo root

- [ ] **Step 1: Create the project in place**

Run:
```bash
cd /Users/gustavo/OldPhoneRemoteMonitor
flutter create --org com.oldphone.babymonitor --project-name baby_monitor .
```
Expected: project files created; `.superpowers/` and `docs/` preserved.

- [ ] **Step 2: Add dependencies**

Run:
```bash
flutter pub add flutter_riverpod flutter_webrtc cloud_firestore firebase_core \
  mobile_scanner qr_flutter wakelock_plus permission_handler path_provider \
  shared_preferences
flutter pub add --dev mocktail
```

- [ ] **Step 3: Verify the app builds and default test passes**

Run: `flutter test`
Expected: PASS (the default counter widget test).

- [ ] **Step 4: Commit**

```bash
git init && git add -A && git commit -m "chore: scaffold Flutter baby monitor project"
```

### Task 2: Configure Firebase

**Files:**
- Create: `firebase_options.dart` (via CLI), Android/iOS Firebase config files

- [ ] **Step 1: Create a Firebase project and register the app**

Manual (documented for the engineer):
1. In the Firebase console create a project (Spark/free plan).
2. Enable **Cloud Firestore** in test-then-locked mode (rules added in Task 3).
3. Install FlutterFire CLI: `dart pub global activate flutterfire_cli`.
4. Run `flutterfire configure` and select the project + Android/iOS apps. This
   writes `lib/firebase_options.dart` and platform config files.

- [ ] **Step 2: Initialize Firebase in `main.dart`**

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: BabyMonitorApp()));
}
```

- [ ] **Step 3: Minimal `app.dart` placeholder**

```dart
import 'package:flutter/material.dart';

class BabyMonitorApp extends StatelessWidget {
  const BabyMonitorApp({super.key});
  @override
  Widget build(BuildContext context) => const MaterialApp(
        home: Scaffold(body: Center(child: Text('Baby Monitor'))),
      );
}
```

- [ ] **Step 4: Run on a device to confirm Firebase init works**

Run: `flutter run` (on a connected phone)
Expected: app launches, no Firebase init exception in console.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "chore: configure Firebase core"
```

### Task 3: Firestore security rules

**Files:**
- Create: `firestore.rules`

- [ ] **Step 1: Write rules scoping access to a room by its secret**

Rooms are ephemeral and identified by an unguessable id; the secret gates writes. For v1, allow read/write to a room document and its `participants` subcollection when the request carries the matching secret field. (Refined during testing; start permissive-but-scoped.)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    match /rooms/{roomId} {
      allow read, write: if request.resource.data.secret is string
        || resource.data.secret is string;
      match /participants/{pid} { allow read, write: if true; }
      match /alerts/{aid} { allow read, write: if true; }
    }
  }
}
```

Note for engineer: these rules are intentionally minimal for a private-use app relying on unguessable room ids. Tighten before any public release.

- [ ] **Step 2: Deploy rules**

Run: `firebase deploy --only firestore:rules` (or paste in console).

- [ ] **Step 3: Commit**

```bash
git add firestore.rules && git commit -m "chore: add firestore security rules"
```

---

## Phase 1 — Core types & role selection

### Task 4: Result type

**Files:**
- Create: `lib/core/result.dart`
- Test: `test/core/result_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/core/result.dart';

void main() {
  test('ok holds a value', () {
    final r = Result.ok(42);
    expect(r.isOk, true);
    expect(r.valueOrNull, 42);
  });
  test('err holds a message', () {
    final r = Result<int>.err('boom');
    expect(r.isOk, false);
    expect(r.errorOrNull, 'boom');
    expect(r.valueOrNull, null);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/core/result_test.dart`
Expected: FAIL — `result.dart` missing.

- [ ] **Step 3: Implement**

```dart
class Result<T> {
  final T? _value;
  final String? _error;
  final bool isOk;
  const Result._(this._value, this._error, this.isOk);
  factory Result.ok(T value) => Result._(value, null, true);
  factory Result.err(String message) => Result._(null, message, false);
  T? get valueOrNull => _value;
  String? get errorOrNull => _error;
}
```

- [ ] **Step 4: Run test, verify pass**

Run: `flutter test test/core/result_test.dart` → PASS

- [ ] **Step 5: Commit**

```bash
git add lib/core/result.dart test/core/result_test.dart
git commit -m "feat: add Result type"
```

### Task 5: ID generation

**Files:**
- Create: `lib/core/ids.dart`
- Test: `test/core/ids_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/core/ids.dart';

void main() {
  test('room id is 12 url-safe chars', () {
    final id = generateId(12);
    expect(id.length, 12);
    expect(RegExp(r'^[A-Za-z0-9]+$').hasMatch(id), true);
  });
  test('ids are unique across many calls', () {
    final ids = {for (var i = 0; i < 1000; i++) generateId(12)};
    expect(ids.length, 1000);
  });
}
```

- [ ] **Step 2: Run, verify fail.** Run: `flutter test test/core/ids_test.dart` → FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:math';

const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
final _rng = Random.secure();

String generateId(int length) => List.generate(
      length,
      (_) => _alphabet[_rng.nextInt(_alphabet.length)],
    ).join();
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Commit.** `git commit -am "feat: add secure id generator"`

### Task 6: Role enum & repository

**Files:**
- Create: `lib/role/role.dart`, `lib/role/role_repository.dart`
- Test: `test/role/role_repository_test.dart`

- [ ] **Step 1: Write the failing test** (uses in-memory SharedPreferences)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baby_monitor/role/role.dart';
import 'package:baby_monitor/role/role_repository.dart';

void main() {
  test('returns null when no role saved', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoleRepository(await SharedPreferences.getInstance());
    expect(repo.currentRole(), null);
  });
  test('persists and reads back the role', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = RoleRepository(await SharedPreferences.getInstance());
    await repo.setRole(Role.transmitter);
    expect(repo.currentRole(), Role.transmitter);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
// role.dart
enum Role { transmitter, receiver }
```
```dart
// role_repository.dart
import 'package:shared_preferences/shared_preferences.dart';
import 'role.dart';

class RoleRepository {
  static const _key = 'role';
  final SharedPreferences _prefs;
  RoleRepository(this._prefs);

  Role? currentRole() {
    final v = _prefs.getString(_key);
    return switch (v) {
      'transmitter' => Role.transmitter,
      'receiver' => Role.receiver,
      _ => null,
    };
  }

  Future<void> setRole(Role role) => _prefs.setString(_key, role.name);
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Commit.** `git commit -am "feat: add role model + repository"`

### Task 7: Role selection screen + routing

**Files:**
- Create: `lib/role/role_selection_screen.dart`
- Modify: `lib/app.dart`
- Test: `test/role/role_selection_screen_test.dart`

- [ ] **Step 1: Write the failing widget test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/role/role.dart';
import 'package:baby_monitor/role/role_selection_screen.dart';

void main() {
  testWidgets('tapping a role invokes onSelected', (tester) async {
    Role? picked;
    await tester.pumpWidget(MaterialApp(
      home: RoleSelectionScreen(onSelected: (r) => picked = r),
    ));
    await tester.tap(find.text('This is the crib camera'));
    await tester.pump();
    expect(picked, Role.transmitter);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement screen**

```dart
import 'package:flutter/material.dart';
import 'role.dart';

class RoleSelectionScreen extends StatelessWidget {
  final void Function(Role) onSelected;
  const RoleSelectionScreen({super.key, required this.onSelected});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Set up this phone')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton(
                onPressed: () => onSelected(Role.transmitter),
                child: const Text('This is the crib camera'),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => onSelected(Role.receiver),
                child: const Text('This is the parent viewer'),
              ),
            ],
          ),
        ),
      );
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Wire routing in `app.dart`** — read persisted role via a Riverpod provider; if null show `RoleSelectionScreen`, else route to the role's home screen (stubs for now). Commit.

```bash
git commit -am "feat: role selection screen + role-based routing"
```

---

## Phase 2 — Signaling

### Task 8: Signaling models

**Files:**
- Create: `lib/signaling/signaling_models.dart`
- Test: `test/signaling/signaling_models_test.dart`

- [ ] **Step 1: Write the failing test** (round-trip JSON for each message type)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/signaling/signaling_models.dart';

void main() {
  test('SdpMessage round-trips through JSON', () {
    const m = SdpMessage(type: 'offer', sdp: 'v=0...');
    expect(SdpMessage.fromJson(m.toJson()), m);
  });
  test('IceCandidateMessage round-trips through JSON', () {
    const c = IceCandidateMessage(
        candidate: 'candidate:1', sdpMid: '0', sdpMLineIndex: 0);
    expect(IceCandidateMessage.fromJson(c.toJson()), c);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement** value classes with `==`/`hashCode`, `toJson`/`fromJson`:

```dart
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
  bool operator ==(Object o) =>
      o is SdpMessage && o.type == type && o.sdp == sdp;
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
  bool operator ==(Object o) =>
      o is IceCandidateMessage &&
      o.candidate == candidate &&
      o.sdpMid == sdpMid &&
      o.sdpMLineIndex == sdpMLineIndex;
  @override
  int get hashCode => Object.hash(candidate, sdpMid, sdpMLineIndex);
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Commit.** `git commit -am "feat: signaling message models"`

### Task 9: Signaling client (Firestore)

**Files:**
- Create: `lib/signaling/signaling_client.dart`
- Test: `test/signaling/signaling_client_test.dart` (uses `fake_cloud_firestore`)

- [ ] **Step 1: Add dev dep**

Run: `flutter pub add --dev fake_cloud_firestore`

- [ ] **Step 2: Write the failing test** — create a room, write an offer, read it back; add a participant answer and stream it.

```dart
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
```

- [ ] **Step 3: Run, verify fail.** → FAIL.

- [ ] **Step 4: Implement** the client. Layout: `rooms/{roomId}` holds `{secret}`; per-receiver signaling lives at `rooms/{roomId}/participants/{participantId}` with fields `offer`, `answer`, and subcollections `offerCandidates`, `answerCandidates`.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'signaling_models.dart';

class SignalingClient {
  final FirebaseFirestore _db;
  SignalingClient(this._db);

  DocumentReference<Map<String, dynamic>> _room(String r) =>
      _db.collection('rooms').doc(r);
  DocumentReference<Map<String, dynamic>> _participant(String r, String p) =>
      _room(r).collection('participants').doc(p);

  Future<void> createRoom(String roomId, String secret) =>
      _room(roomId).set({'secret': secret, 'createdAt': FieldValue.serverTimestamp()});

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
  Future<void> addAnswerCandidate(String r, String p, IceCandidateMessage c) =>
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
```

- [ ] **Step 5: Run, verify pass.** → PASS.

- [ ] **Step 6: Commit.** `git commit -am "feat: Firestore signaling client"`

---

## Phase 3 — Pairing (QR)

### Task 10: Pairing payload encode/decode

**Files:**
- Create: `lib/pairing/pairing_payload.dart`
- Test: `test/pairing/pairing_payload_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/pairing/pairing_payload.dart';

void main() {
  test('encodes and decodes room + secret', () {
    const p = PairingPayload(roomId: 'room1', secret: 's3cr3t');
    final decoded = PairingPayload.decode(p.encode());
    expect(decoded, p);
  });
  test('returns null on malformed input', () {
    expect(PairingPayload.decode('not-json'), null);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement** (JSON string, prefixed to distinguish from stray QR codes):

```dart
import 'dart:convert';
import 'package:flutter/foundation.dart';

@immutable
class PairingPayload {
  final String roomId;
  final String secret;
  const PairingPayload({required this.roomId, required this.secret});

  String encode() =>
      'babymon:${jsonEncode({'r': roomId, 's': secret})}';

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
  bool operator ==(Object o) =>
      o is PairingPayload && o.roomId == roomId && o.secret == secret;
  @override
  int get hashCode => Object.hash(roomId, secret);
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Commit.** `git commit -am "feat: pairing payload codec"`

### Task 11: QR display screen (transmitter)

**Files:**
- Create: `lib/pairing/qr_display_screen.dart`
- Test: `test/pairing/qr_display_screen_test.dart`

- [ ] **Step 1: Write the failing widget test** — renders a `QrImageView` containing the payload string.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:baby_monitor/pairing/pairing_payload.dart';
import 'package:baby_monitor/pairing/qr_display_screen.dart';

void main() {
  testWidgets('renders a QR with the payload', (tester) async {
    const payload = PairingPayload(roomId: 'room1', secret: 's');
    await tester.pumpWidget(
        MaterialApp(home: QrDisplayScreen(payload: payload)));
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.data, payload.encode());
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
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
              QrImageView(data: payload.encode(), size: 260),
            ],
          ),
        ),
      );
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Commit.** `git commit -am "feat: transmitter QR display"`

### Task 12: QR scan screen (receiver)

**Files:**
- Create: `lib/pairing/qr_scan_screen.dart`
- Test: manual (camera plugin can't run in widget tests); decode logic already covered by Task 10.

- [ ] **Step 1: Implement scanner** using `mobile_scanner`; on a detected barcode, decode with `PairingPayload.decode`, ignore nulls, and call `onPaired` with the first valid payload.

```dart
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
```

- [ ] **Step 2: Add platform camera permission strings** — iOS `Info.plist` `NSCameraUsageDescription`, Android already covered by plugin. Document exact keys.

- [ ] **Step 3: Manual verify on device** — scanning the transmitter's QR fires `onPaired` with the right room/secret (log it).

- [ ] **Step 4: Commit.** `git commit -am "feat: receiver QR scanner"`

---

## Phase 4 — WebRTC core

### Task 13: ICE config

**Files:**
- Create: `lib/webrtc/ice_config.dart`
- Test: `test/webrtc/ice_config_test.dart`

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/webrtc/ice_config.dart';

void main() {
  test('includes at least one STUN server', () {
    final servers = iceServers();
    expect(servers.any((s) => (s['urls'] as String).startsWith('stun:')), true);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement** (TURN entry can be appended here later):

```dart
List<Map<String, dynamic>> iceServers() => const [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];
```

- [ ] **Step 4: Run, verify pass.** → PASS. **Step 5: Commit.** `git commit -am "feat: ice server config"`

### Task 14: Peer connection wrapper

**Files:**
- Create: `lib/webrtc/peer_connection.dart`
- Test: covered indirectly by the integration test (Task 21); unit-testable seams below.

This wraps `RTCPeerConnection` so sessions don't touch the plugin directly. Real peer connections need a device/emulator, so verification is via the integration test. Keep the wrapper thin and side-effect-explicit.

- [ ] **Step 1: Implement** with injectable callbacks:

```dart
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
```

- [ ] **Step 2: Commit.** `git commit -am "feat: peer connection wrapper"`

### Task 15: Receiver session

**Files:**
- Create: `lib/webrtc/receiver_session.dart`
- Test: exercised in integration test (Task 21).

Ties signaling + peer connection together for one receiver: create offer, publish it, listen for the answer + candidates, expose the remote stream.

- [ ] **Step 1: Implement**

```dart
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
```

Note: naming above deliberately mirrors the transmitter side — the *receiver* writes the offer and answer-candidates in this design because it initiates; the transmitter answers. (This convention is what the integration test asserts; keep it consistent across Tasks 15–16.)

- [ ] **Step 2: Commit.** `git commit -am "feat: receiver webrtc session"`

### Task 16: Transmitter session (one-to-many)

**Files:**
- Create: `lib/webrtc/transmitter_session.dart`
- Test: exercised in integration test (Task 21).

Watches for participants; per participant, reads their offer, adds the camera+mic stream, creates an answer, and exchanges candidates. Holds a map of peer connections.

- [ ] **Step 1: Implement**

```dart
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
    _subs.add(signaling
        .watchParticipants(roomId)
        .listen(_onParticipant)
        .cancel);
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
```

- [ ] **Step 2: Commit.** `git commit -am "feat: transmitter one-to-many session"`

---

## Phase 5 — Transmitter capture & UI

### Task 17: Capture

**Files:**
- Create: `lib/transmitter/capture.dart`
- Test: manual (needs camera hardware).

- [ ] **Step 1: Implement** camera+mic acquisition and torch control:

```dart
import 'package:flutter_webrtc/flutter_webrtc.dart';

class Capture {
  MediaStream? _stream;
  MediaStream? get stream => _stream;

  Future<MediaStream> start({bool front = false}) async {
    _stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {
        'facingMode': front ? 'user' : 'environment',
        'width': 640,
        'height': 480,
      },
    });
    return _stream!;
  }

  Future<void> setTorch(bool on) async {
    final track = _stream?.getVideoTracks().firstOrNull;
    if (track != null) await track.setTorch(on);
  }

  Future<void> stop() async {
    await _stream?.dispose();
    _stream = null;
  }
}
```

- [ ] **Step 2: Add platform permission strings** — iOS `Info.plist` `NSCameraUsageDescription` + `NSMicrophoneUsageDescription`; Android `<uses-permission>` CAMERA + RECORD_AUDIO in `AndroidManifest.xml`. Document exact snippets.

- [ ] **Step 3: Commit.** `git commit -am "feat: transmitter capture + torch"`

### Task 18: Transmitter screen

**Files:**
- Create: `lib/transmitter/transmitter_screen.dart`
- Modify: `lib/app.dart` (route transmitter role here)
- Test: manual on device.

- [ ] **Step 1: Implement** — on init: create room id + secret, `SignalingClient.createRoom`, start capture, show local preview via `RTCVideoRenderer`, enable `WakelockPlus.enable()`, start `TransmitterSession`, and show the `QrDisplayScreen` payload (embed as a button/section). Show connection/participant count and a "streaming paused" banner when `AppLifecycleState` is not `resumed`.

- [ ] **Step 2: Keep-awake** — call `WakelockPlus.enable()` in `initState`, `disable()` in `dispose`.

- [ ] **Step 3: Manual verify** — screen stays on; preview shows camera; QR visible.

- [ ] **Step 4: Commit.** `git commit -am "feat: transmitter screen"`

---

## Phase 6 — Receiver screen

### Task 19: Receiver screen (layout B — video + control bar)

**Files:**
- Create: `lib/receiver/receiver_screen.dart`
- Modify: `lib/app.dart`
- Test: widget test for control-bar presence; media is manual.

Layout decision from design review: **video on top, persistent labeled control bar below** (talk / record / alerts / settings).

- [ ] **Step 1: Write a widget test** that the control bar shows the four labeled controls (inject a fake controller so no real WebRTC runs).

```dart
// Pumps ReceiverScreen with a fake ReceiverController exposing a dummy
// RTCVideoRenderer; asserts find.text('Hold to talk'), 'Record',
// 'Alerts', 'Settings' each appear once.
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement** — `RTCVideoRenderer` fills the top; a bottom `Row` has push-to-talk (hold), record toggle, alerts indicator, settings. Persist the paired `PairingPayload` on first pair (via `shared_preferences`) and auto-reconnect on launch.

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Manual verify** live video from transmitter shows.

- [ ] **Step 6: Commit.** `git commit -am "feat: receiver screen"`

---

## Phase 7 — Integration test for the handshake

### Task 20: Firebase emulator setup

- [ ] **Step 1: Install & configure** the Firestore emulator (`firebase init emulators`, select Firestore). Document the `firebase emulators:start` command and the `useFirestoreEmulator('localhost', 8080)` wiring behind a `--dart-define=USE_EMULATOR=true` flag.

- [ ] **Step 2: Commit.** `git commit -am "chore: firestore emulator config"`

### Task 21: Two-session handshake integration test

**Files:**
- Create: `integration_test/webrtc_handshake_test.dart`

- [ ] **Step 1: Write the integration test** — run a `TransmitterSession` and a `ReceiverSession` in the same process against the emulator, feed the transmitter a synthetic/local media stream, and assert the receiver's `onRemoteStream` fires with at least one video track within a timeout.

- [ ] **Step 2: Run** `flutter test integration_test/webrtc_handshake_test.dart` on a device/emulator with Firestore emulator running.
Expected: PASS — remote stream received.

- [ ] **Step 3: Cross-network manual test** — install transmitter build on one phone (on cellular), receiver on another (on WiFi). Confirm STUN-only P2P connects. If it fails, this is the signal to add a TURN entry in `ice_config.dart` (see Open Questions).

- [ ] **Step 4: Commit.** `git commit -am "test: webrtc handshake integration test"`

---

## Phase 8 — Talk-back

### Task 22: Talk-back controller

**Files:**
- Create: `lib/receiver/talk_back_controller.dart`
- Test: `test/receiver/talk_back_controller_test.dart`

The receiver already publishes its mic track (added muted in Task 15). Talk-back = enable/disable that audio track on push-to-talk.

- [ ] **Step 1: Write the failing test** with a fake track that records enabled-state changes.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/receiver/talk_back_controller.dart';

class _FakeTrack implements ToggleableTrack {
  bool enabled = false;
  @override
  set enabledState(bool v) => enabled = v;
}

void main() {
  test('press enables, release disables the mic track', () {
    final track = _FakeTrack();
    final c = TalkBackController(track);
    c.press();
    expect(track.enabled, true);
    c.release();
    expect(track.enabled, false);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement** with a small `ToggleableTrack` seam so it's testable without the plugin:

```dart
abstract class ToggleableTrack {
  set enabledState(bool value);
}

class TalkBackController {
  final ToggleableTrack _track;
  TalkBackController(this._track) {
    _track.enabledState = false;
  }
  void press() => _track.enabledState = true;
  void release() => _track.enabledState = false;
}
```

Add an adapter wrapping `MediaStreamTrack` (`track.enabled = value`) in the receiver wiring.

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Wire push-to-talk button** in `receiver_screen.dart` (`onTapDown`→press, `onTapUp`/`onTapCancel`→release). Manual verify audio reaches transmitter.

- [ ] **Step 6: Commit.** `git commit -am "feat: push-to-talk talk-back"`

---

## Phase 9 — Cry/motion detection & alerts

### Task 23: Cry detector (audio RMS)

**Files:**
- Create: `lib/transmitter/cry_detector.dart`
- Test: `test/transmitter/cry_detector_test.dart`

Pure function over audio sample buffers so it's fully unit-testable. Wiring to the live mic buffer is done in the screen.

- [ ] **Step 1: Write the failing test**

```dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/transmitter/cry_detector.dart';

void main() {
  final det = CryDetector(threshold: 0.3, sustainedFrames: 3);

  test('quiet frames do not trigger', () {
    final quiet = Float32List.fromList(List.filled(128, 0.01));
    for (var i = 0; i < 5; i++) {
      expect(det.process(quiet), false);
    }
  });

  test('loud sustained frames trigger after threshold count', () {
    final loud = Float32List.fromList(List.filled(128, 0.9));
    expect(det.process(loud), false); // 1
    expect(det.process(loud), false); // 2
    expect(det.process(loud), true);  // 3 -> triggers
  });

  test('resets when it goes quiet', () {
    final loud = Float32List.fromList(List.filled(128, 0.9));
    final quiet = Float32List.fromList(List.filled(128, 0.0));
    det.process(loud);
    det.process(quiet); // resets counter
    expect(det.process(loud), false);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:math';
import 'dart:typed_data';

class CryDetector {
  final double threshold;
  final int sustainedFrames;
  int _count = 0;
  CryDetector({required this.threshold, required this.sustainedFrames});

  /// Returns true on the frame where sustained loudness crosses the threshold.
  bool process(Float32List frame) {
    final rms = _rms(frame);
    if (rms >= threshold) {
      _count++;
      if (_count >= sustainedFrames) {
        _count = 0;
        return true;
      }
    } else {
      _count = 0;
    }
    return false;
  }

  double _rms(Float32List f) {
    if (f.isEmpty) return 0;
    var sum = 0.0;
    for (final s in f) {
      sum += s * s;
    }
    return sqrt(sum / f.length);
  }
}
```

- [ ] **Step 4: Run, verify pass.** → PASS. **Step 5: Commit.** `git commit -am "feat: cry detector"`

### Task 24: Motion detector (frame-diff)

**Files:**
- Create: `lib/transmitter/motion_detector.dart`
- Test: `test/transmitter/motion_detector_test.dart`

Operates on downsampled grayscale frames (`Uint8List`); pure and testable.

- [ ] **Step 1: Write the failing test**

```dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/transmitter/motion_detector.dart';

void main() {
  test('identical frames report no motion', () {
    final det = MotionDetector(changedPixelFraction: 0.1, pixelDelta: 20);
    final a = Uint8List.fromList(List.filled(100, 100));
    det.process(a);
    expect(det.process(a), false);
  });
  test('large change reports motion', () {
    final det = MotionDetector(changedPixelFraction: 0.1, pixelDelta: 20);
    final a = Uint8List.fromList(List.filled(100, 0));
    final b = Uint8List.fromList(List.filled(100, 255));
    det.process(a);
    expect(det.process(b), true);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:typed_data';

class MotionDetector {
  final double changedPixelFraction; // fraction of pixels that must change
  final int pixelDelta;              // per-pixel intensity change threshold
  Uint8List? _prev;
  MotionDetector({required this.changedPixelFraction, required this.pixelDelta});

  bool process(Uint8List frame) {
    final prev = _prev;
    _prev = frame;
    if (prev == null || prev.length != frame.length) return false;
    var changed = 0;
    for (var i = 0; i < frame.length; i++) {
      if ((frame[i] - prev[i]).abs() >= pixelDelta) changed++;
    }
    return changed / frame.length >= changedPixelFraction;
  }
}
```

- [ ] **Step 4: Run, verify pass.** → PASS. **Step 5: Commit.** `git commit -am "feat: motion detector"`

### Task 25: Alert dispatcher + listener

**Files:**
- Create: `lib/transmitter/alert_dispatcher.dart`, `lib/receiver/alert_listener.dart`
- Test: `test/transmitter/alert_dispatcher_test.dart` (fake_cloud_firestore)

- [ ] **Step 1: Write the failing test** — dispatcher writes an alert doc; a listener stream over the same fake db emits it.

```dart
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/transmitter/alert_dispatcher.dart';
import 'package:baby_monitor/receiver/alert_listener.dart';

void main() {
  test('dispatched alert is received', () async {
    final db = FakeFirebaseFirestore();
    final dispatcher = AlertDispatcher(db, 'room1');
    final listener = AlertListener(db, 'room1');
    final first = listener.alerts().first;
    await dispatcher.dispatch('cry');
    final alert = await first;
    expect(alert.kind, 'cry');
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
// alert_dispatcher.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class AlertDispatcher {
  final FirebaseFirestore _db;
  final String roomId;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  final Duration cooldown;
  AlertDispatcher(this._db, this.roomId,
      {this.cooldown = const Duration(seconds: 30)});

  Future<void> dispatch(String kind) async {
    final now = DateTime.now();
    if (now.difference(_lastSent) < cooldown) return; // debounce
    _lastSent = now;
    await _db.collection('rooms').doc(roomId).collection('alerts').add({
      'kind': kind,
      'at': FieldValue.serverTimestamp(),
    });
  }
}
```
```dart
// alert_listener.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class Alert {
  final String kind;
  Alert(this.kind);
}

class AlertListener {
  final FirebaseFirestore _db;
  final String roomId;
  AlertListener(this._db, this.roomId);

  Stream<Alert> alerts() => _db
      .collection('rooms')
      .doc(roomId)
      .collection('alerts')
      .snapshots()
      .expand((snap) => snap.docChanges
          .where((c) => c.type == DocumentChangeType.added)
          .map((c) => Alert(c.doc.data()!['kind'] as String)));
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Wire on transmitter** — feed mic buffers to `CryDetector` and periodic downsampled frames to `MotionDetector`; on trigger call `dispatcher.dispatch('cry'|'motion')`. **Wire on receiver** — subscribe to `AlertListener.alerts()`, show an in-app banner + local notification (add `flutter_local_notifications`, `flutter pub add flutter_local_notifications`).

- [ ] **Step 6: Commit.** `git commit -am "feat: cry/motion alerts via firestore"`

---

## Phase 10 — Recording

### Task 26: Recording repository

**Files:**
- Create: `lib/storage/recording_repository.dart`
- Test: `test/storage/recording_repository_test.dart`

Manages clip files in the app's documents dir. Test the pure listing/naming/delete logic against a temp dir.

- [ ] **Step 1: Write the failing test**

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/storage/recording_repository.dart';

void main() {
  test('lists and deletes clips in the directory', () async {
    final dir = await Directory.systemTemp.createTemp('clips');
    final repo = RecordingRepository(dir);
    final path = repo.newClipPath();
    await File(path).writeAsBytes([1, 2, 3]);
    expect((await repo.listClips()).length, 1);
    await repo.delete(path);
    expect((await repo.listClips()).length, 0);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
import 'dart:io';

class RecordingRepository {
  final Directory dir;
  RecordingRepository(this.dir);

  String newClipPath() =>
      '${dir.path}/clip_${DateTime.now().millisecondsSinceEpoch}.mp4';

  Future<List<String>> listClips() async {
    final files = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.mp4'))
        .map((e) => e.path)
        .toList();
    files.sort();
    return files;
  }

  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}
```

- [ ] **Step 4: Run, verify pass.** → PASS. **Step 5: Commit.** `git commit -am "feat: recording repository"`

### Task 27: Recording controller

**Files:**
- Create: `lib/receiver/recording_controller.dart`
- Test: manual (uses `MediaRecorder` from `flutter_webrtc`, needs a live stream).

- [ ] **Step 1: Implement** — start/stop `MediaRecorder` on the remote stream, writing to `RecordingRepository.newClipPath()`; expose `isRecording`.

- [ ] **Step 2: Wire** the Record button in `receiver_screen.dart` and a simple clips list screen (list, play via `RTCVideoRenderer`/`video_player`, delete).

- [ ] **Step 3: Manual verify** a clip records and plays back.

- [ ] **Step 4: Commit.** `git commit -am "feat: local clip recording + playback"`

---

## Phase 11 — Resilience & permissions

### Task 28: Connection state + reconnect backoff

**Files:**
- Create: `lib/common/connection_state.dart`
- Test: `test/common/connection_state_test.dart`

- [ ] **Step 1: Write the failing test** for exponential backoff with cap.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baby_monitor/common/connection_state.dart';

void main() {
  test('backoff doubles then caps', () {
    final b = Backoff(base: Duration(seconds: 1), max: Duration(seconds: 8));
    expect(b.next().inSeconds, 1);
    expect(b.next().inSeconds, 2);
    expect(b.next().inSeconds, 4);
    expect(b.next().inSeconds, 8);
    expect(b.next().inSeconds, 8); // capped
  });
  test('reset returns to base', () {
    final b = Backoff(base: Duration(seconds: 1), max: Duration(seconds: 8));
    b.next(); b.next();
    b.reset();
    expect(b.next().inSeconds, 1);
  });
}
```

- [ ] **Step 2: Run, verify fail.** → FAIL.

- [ ] **Step 3: Implement**

```dart
enum ConnStatus { connecting, connected, reconnecting, failed }

class Backoff {
  final Duration base;
  final Duration max;
  int _attempt = 0;
  Backoff({required this.base, required this.max});

  Duration next() {
    final ms = base.inMilliseconds * (1 << _attempt);
    _attempt++;
    final capped = ms > max.inMilliseconds ? max.inMilliseconds : ms;
    return Duration(milliseconds: capped);
  }

  void reset() => _attempt = 0;
}
```

- [ ] **Step 4: Run, verify pass.** → PASS.

- [ ] **Step 5: Wire** into both sessions — listen to `RTCPeerConnection.onConnectionState`; on `disconnected`/`failed` show `reconnecting` state and re-run the offer/answer handshake using `Backoff` delays; on reconnect call `reset()`. Receiver shows "Reconnecting…" over the last frame.

- [ ] **Step 6: Commit.** `git commit -am "feat: reconnect backoff + connection status"`

### Task 29: Permissions

**Files:**
- Create: `lib/common/permissions.dart`
- Test: manual on device.

- [ ] **Step 1: Implement** role-specific permission requests (`permission_handler`): transmitter needs camera+mic; receiver needs mic (talk-back) + notifications. Show a rationale dialog before requesting; degrade to audio-only if camera denied on transmitter.

- [ ] **Step 2: Manual verify** the flows on both OSes; confirm iOS `Info.plist` strings present (from Tasks 12/17).

- [ ] **Step 3: Commit.** `git commit -am "feat: role-based permission requests"`

---

## Phase 12 — Final wiring & smoke test

### Task 30: End-to-end smoke test & README

**Files:**
- Create: `README.md`

- [ ] **Step 1: Full manual smoke test** on two physical phones (one Android + one iOS if available):
  1. Phone A → "crib camera", shows QR, screen stays on.
  2. Phone B → "parent viewer", scans QR, sees live video+audio.
  3. Add a third phone C as a second viewer → both B and C see the stream.
  4. Push-to-talk from B → heard on A.
  5. Make noise near A → cry alert + notification on B and C.
  6. Record a clip on B → plays back from the clips list.
  7. Kill A's WiFi briefly → B shows "Reconnecting…", recovers when WiFi returns.
  8. Cross-network: put A on cellular, B on WiFi → confirm connect (STUN-only).

- [ ] **Step 2: Write `README.md`** — setup (Firebase config, run commands), the two roles, the iOS foreground/plugged-in constraint, and the STUN-only/TURN note.

- [ ] **Step 3: Run full test suite** `flutter test` → all green.

- [ ] **Step 4: Commit.** `git commit -am "docs: README + v1 smoke test complete"`

---

## Self-Review Notes

**Spec coverage:** role selection (T6–7), remote access via Firebase signaling + WebRTC (T8–9,13–16,20–21), QR pairing (T10–12), one-to-many (T16), always-on streaming (T18–19), transmitter foreground/keep-awake (T17–18), talk-back (T22), cry+motion alerts (T23–25), local recording (T26–27), reconnect resilience (T28), permissions (T29), iOS-background warning (T18). Night vision correctly omitted; optional torch control included in capture (T17) without building a night-vision feature.

**Open questions carried into tasks:** TURN (T13 seam + T21 cross-network test decides), alert transport (Firestore-listener chosen, T25), iOS background (foreground model + banner, T18).

**Type consistency:** `SignalingClient` method names used identically across T9/T15/T16; `SdpMessage`/`IceCandidateMessage` shared; `PeerConnection` API consistent between sessions; `Backoff` used as defined.

**Known real-media caveat:** WebRTC/plugin-heavy tasks (T14–19, T22 wiring, T27) are verified via the integration test (T21) and device smoke test (T30) rather than pure unit tests, because real peer connections and camera/mic require hardware — noted explicitly in each such task.

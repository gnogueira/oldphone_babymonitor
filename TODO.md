# Baby Monitor — Implementation TODO

Flattened checklist of every action in [PLAN.md](PLAN.md) (full code/commands there).
Design decisions: [DESIGN.md](DESIGN.md).

Work top to bottom — later phases depend on earlier ones.

## Phase 0 — Project scaffold & Firebase

- [ ] **Task 1: Scaffold the Flutter project**
  - [ ] Run `flutter create --org com.oldphone.babymonitor --project-name baby_monitor .`
  - [ ] Add deps: `flutter_riverpod flutter_webrtc cloud_firestore firebase_core mobile_scanner qr_flutter wakelock_plus permission_handler path_provider shared_preferences` + dev dep `mocktail`
  - [ ] Verify `flutter test` passes (default test)
  - [ ] Commit: "chore: scaffold Flutter baby monitor project"
- [ ] **Task 2: Configure Firebase**
  - [ ] Create Firebase project (Spark/free plan), enable Cloud Firestore
  - [ ] Install FlutterFire CLI, run `flutterfire configure`
  - [ ] Init Firebase in `main.dart`
  - [ ] Add placeholder `app.dart`
  - [ ] Run on a device, confirm no Firebase init error
  - [ ] Commit: "chore: configure Firebase core"
- [ ] **Task 3: Firestore security rules**
  - [ ] Write `firestore.rules` (room + participants + alerts)
  - [ ] Deploy rules
  - [ ] Commit: "chore: add firestore security rules"

## Phase 1 — Core types & role selection

- [ ] **Task 4: Result type** — `lib/core/result.dart` + test, TDD, commit
- [ ] **Task 5: ID generation** — `lib/core/ids.dart` + test, TDD, commit
- [ ] **Task 6: Role enum & repository** — `lib/role/role.dart`, `role_repository.dart` + test, TDD, commit
- [ ] **Task 7: Role selection screen + routing**
  - [ ] Widget test for `RoleSelectionScreen`
  - [ ] Implement screen
  - [ ] Wire role-based routing in `app.dart`
  - [ ] Commit: "feat: role selection screen + role-based routing"

## Phase 2 — Signaling

- [ ] **Task 8: Signaling models** — `SdpMessage`, `IceCandidateMessage` JSON round-trip, TDD, commit
- [ ] **Task 9: Signaling client (Firestore)**
  - [ ] Add dev dep `fake_cloud_firestore`
  - [ ] TDD `SignalingClient`: createRoom, offer/answer, ICE candidates, `watchParticipants`
  - [ ] Commit: "feat: Firestore signaling client"

## Phase 3 — Pairing (QR)

- [ ] **Task 10: Pairing payload encode/decode** — `PairingPayload`, TDD, commit
- [ ] **Task 11: QR display screen (transmitter)** — widget test + `QrDisplayScreen`, commit
- [ ] **Task 12: QR scan screen (receiver)**
  - [ ] Implement `QrScanScreen` with `mobile_scanner`
  - [ ] Add iOS `NSCameraUsageDescription` (Android permission auto-handled by plugin)
  - [ ] Manual verify scanning a transmitter QR fires `onPaired`
  - [ ] Commit: "feat: receiver QR scanner"

## Phase 4 — WebRTC core

- [ ] **Task 13: ICE config** — `iceServers()` with STUN servers, TDD, commit
- [ ] **Task 14: Peer connection wrapper** — `PeerConnection` class over `RTCPeerConnection`, commit
- [ ] **Task 15: Receiver session** — `ReceiverSession` (offer + answer-candidate exchange), commit
- [ ] **Task 16: Transmitter session (one-to-many)** — `TransmitterSession` (per-participant peer connections), commit

## Phase 5 — Transmitter capture & UI

- [ ] **Task 17: Capture**
  - [ ] Implement `Capture` (camera+mic `getUserMedia`, torch control)
  - [ ] Add iOS `NSCameraUsageDescription`/`NSMicrophoneUsageDescription`; Android `CAMERA`/`RECORD_AUDIO` permissions
  - [ ] Commit: "feat: transmitter capture + torch"
- [ ] **Task 18: Transmitter screen**
  - [ ] Implement `TransmitterScreen`: create room, local preview, wakelock, `TransmitterSession`, QR display, "streaming paused" banner on backgrounding
  - [ ] Wire into `app.dart` routing
  - [ ] Manual verify: screen stays on, preview shows, QR visible
  - [ ] Commit: "feat: transmitter screen"

## Phase 6 — Receiver screen

- [ ] **Task 19: Receiver screen (video + control bar layout)**
  - [ ] Widget test for control bar (talk/record/alerts/settings)
  - [ ] Implement `ReceiverScreen`, persist pairing, auto-reconnect on launch
  - [ ] Wire into `app.dart` routing
  - [ ] Manual verify live video shows
  - [ ] Commit: "feat: receiver screen"

## Phase 7 — Integration test for the handshake

- [ ] **Task 20: Firebase emulator setup** — `firebase init emulators`, wire `--dart-define=USE_EMULATOR=true`, commit
- [ ] **Task 21: Two-session handshake integration test**
  - [ ] Write `integration_test/webrtc_handshake_test.dart`
  - [ ] Run against emulator, confirm remote stream received
  - [ ] Manual cross-network test (transmitter on cellular, receiver on WiFi) — confirms STUN-only is enough or whether TURN is needed
  - [ ] Commit: "test: webrtc handshake integration test"

## Phase 8 — Talk-back

- [ ] **Task 22: Talk-back controller**
  - [ ] TDD `TalkBackController` with `ToggleableTrack` seam
  - [ ] Wire push-to-talk button in `receiver_screen.dart`
  - [ ] Manual verify audio reaches transmitter
  - [ ] Commit: "feat: push-to-talk talk-back"

## Phase 9 — Cry/motion detection & alerts

- [ ] **Task 23: Cry detector (audio RMS)** — TDD `CryDetector`, commit
- [ ] **Task 24: Motion detector (frame-diff)** — TDD `MotionDetector`, commit
- [ ] **Task 25: Alert dispatcher + listener**
  - [ ] TDD `AlertDispatcher` + `AlertListener` (fake_cloud_firestore)
  - [ ] Wire cry/motion detectors → dispatcher on transmitter
  - [ ] Add `flutter_local_notifications`; wire alert banner + local notification on receiver
  - [ ] Commit: "feat: cry/motion alerts via firestore"

## Phase 10 — Recording

- [ ] **Task 26: Recording repository** — TDD `RecordingRepository` (list/delete clips), commit
- [ ] **Task 27: Recording controller**
  - [ ] Implement `RecordingController` using `MediaRecorder`
  - [ ] Wire Record button + clips list screen (list/play/delete) in receiver
  - [ ] Manual verify record + playback
  - [ ] Commit: "feat: local clip recording + playback"

## Phase 11 — Resilience & permissions

- [ ] **Task 28: Connection state + reconnect backoff**
  - [ ] TDD `Backoff` (exponential with cap) + `ConnStatus`
  - [ ] Wire into both sessions (reconnect on disconnect/failed, "Reconnecting…" UI)
  - [ ] Commit: "feat: reconnect backoff + connection status"
- [ ] **Task 29: Permissions**
  - [ ] Implement role-specific permission requests (`permission_handler`) with rationale dialogs
  - [ ] Degrade to audio-only if transmitter camera denied
  - [ ] Manual verify on Android + iOS
  - [ ] Commit: "feat: role-based permission requests"

## Phase 12 — Final wiring & smoke test

- [ ] **Task 30: End-to-end smoke test & README**
  - [ ] Manual two/three-phone smoke test (pairing, multi-viewer, talk-back, alerts, recording, reconnect, cross-network) — full checklist in PLAN.md Task 30
  - [ ] Write `README.md` (setup, roles, iOS foreground/plugged-in constraint, STUN-only/TURN note)
  - [ ] Run full `flutter test` suite, confirm all green
  - [ ] Commit: "docs: README + v1 smoke test complete"

---

## Deferred / open items (see DESIGN.md Open Questions)

- [ ] Add TURN server to `ice_config.dart` if Task 21/30 cross-network test shows P2P failures
- [ ] Night vision / IR — explicitly out of scope for v1
- [ ] Cloud recording storage, user accounts, multiple transmitters — out of scope for v1

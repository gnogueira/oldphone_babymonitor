# Baby Monitor App — Design Spec

**Date:** 2026-07-20
**Status:** Approved (design), pending implementation plan

## Purpose

A Flutter app that repurposes two old phones into a baby monitor. One phone
(the **Transmitter**) sits by the crib and streams live video + audio. One or
more other phones (the **Receiver**) watch and listen remotely. Parents can talk
back to soothe the baby, get alerted on cry/motion, and record clips.

## Roles

The same app binary can act in either role; the user picks a role when setting
up a device.

- **Transmitter** — the crib camera. Captures camera + mic, streams out, plays
  incoming talk-back audio, runs local cry/motion detection, controls the torch.
- **Receiver** — the parent viewer. Displays the live stream, plays audio,
  sends talk-back, receives alerts, records clips locally.

## Key Decisions

| Topic | Decision |
|---|---|
| Network scope | Works on the same WiFi **and** remotely over the internet |
| Signaling backend | Firebase (free Spark tier) for signaling + presence |
| Media transport | WebRTC peer-to-peer (with STUN; TURN relay fallback) |
| Platforms | Android **and** iOS |
| Pairing | QR code (transmitter displays, receiver scans) |
| Topology | **One transmitter → many receivers** (both parents can watch) |
| Streaming mode | Always-on while the app is open (classic monitor feel) |
| Transmitter runtime | Foreground, screen-on, plugged into charger (works on both OSes) |
| Talk-back | Two-way audio: receiver → transmitter (push-to-talk) |
| Alerts | Local cry (audio-level) + motion detection on transmitter → push notification to receivers |
| Recording | Saved **locally on the receiver phone** |
| Night vision | **Out of scope for v1** (optional remote torch toggle is a nice-to-have) |

## Architecture

```
┌──────────────────┐         Firebase (Firestore + FCM)         ┌──────────────────┐
│   Transmitter    │  ── signaling: SDP offer/answer, ICE ──▶   │   Receiver(s)    │
│  (crib phone)    │  ◀── signaling: answer, ICE candidates ──  │  (parent phones) │
│                  │                                            │                  │
│  camera + mic ───┼──────────── WebRTC media (P2P) ───────────▶│ video + audio    │
│  speaker      ◀──┼──────────── WebRTC audio (talk-back) ──────┤ mic (push-to-talk)│
│  cry/motion ─────┼──── FCM push on alert ────────────────────▶│ notification     │
└──────────────────┘                                            └──────────────────┘
```

- **Signaling** goes through Firestore: a `rooms/{roomId}` document holds the
  offer, answers, and ICE candidates. This is the only always-on backend piece,
  and it fits comfortably in the Firebase free tier (tiny documents, low writes).
- **Media** (video/audio) flows peer-to-peer via WebRTC and never touches
  Firebase. STUN handles NAT traversal on most home networks. A TURN relay is
  needed when P2P fails (strict/symmetric NAT); see Open Questions.
- **Alerts** are delivered via Firebase Cloud Messaging (FCM) so a receiver gets
  notified even if its screen is off.

### Pairing flow (QR)

1. Transmitter creates/opens its `roomId` in Firestore and displays a QR code
   encoding `{ roomId, sharedSecret }`.
2. Receiver scans the QR, joins the room, and the two exchange WebRTC signaling
   through that room document.
3. Pairing persists locally (the receiver remembers the room) so re-opening the
   app reconnects automatically without rescanning.

### One-to-many

The transmitter maintains one WebRTC peer connection **per** connected receiver.
Each receiver writes its own answer/ICE candidates under
`rooms/{roomId}/participants/{receiverId}`. The transmitter watches for new
participants and spins up a peer connection for each.

## Components (proposed module boundaries)

- **`role_selection/`** — first-run screen to choose Transmitter or Receiver.
- **`pairing/`** — QR generation (transmitter) and QR scanning (receiver),
  room creation/join.
- **`signaling/`** — Firestore-backed signaling client (offer/answer/ICE
  read/write, participant management).
- **`webrtc/`** — peer-connection lifecycle, media tracks, renderers. Wraps
  `flutter_webrtc`. One connection on the receiver; N connections on the
  transmitter.
- **`transmitter/`** — camera/mic capture, keep-awake, torch control, local
  cry (audio RMS threshold) + motion (frame-diff) detection, alert dispatch.
- **`receiver/`** — video renderer, audio playback, push-to-talk control,
  local clip recording, alert/notification handling.
- **`notifications/`** — FCM token registration + send trigger (via a Firebase
  Cloud Function or direct FCM call) and local notification display.
- **`storage/`** — local recording file management on the receiver.

## Error handling & resilience

- **Connection loss** — auto-reconnect with backoff; receiver shows a clear
  "Reconnecting…" state and last-known frame; transmitter keeps its room alive.
- **Permissions denied** (camera/mic/notifications) — explicit, role-specific
  prompts explaining why each is needed; degrade gracefully (e.g., audio-only
  if camera denied).
- **P2P failure** — fall back to TURN relay; if that also fails, surface a
  clear error rather than a black screen.
- **Backgrounding (iOS)** — detect app going to background on the transmitter
  and warn the user that streaming pauses; keep-screen-on to prevent lock.
- **Firebase offline** — pairing/reconnect fails loudly with retry; an already
  established P2P stream keeps running (media doesn't depend on Firebase).

## Testing strategy

- **Unit** — signaling message serialization, room/participant state machine,
  cry/motion detection thresholds (feed synthetic audio buffers / frame pairs),
  reconnect backoff logic.
- **Widget** — role selection, pairing screens, receiver controls, permission
  prompt flows.
- **Integration** — two-app WebRTC handshake against a Firebase emulator; verify
  offer/answer/ICE exchange and track negotiation. Manual two-device smoke test
  for real media on same-WiFi and cross-network.

## Out of scope for v1

- Night vision / IR / low-light enhancement (torch toggle is an optional extra).
- Cloud recording storage.
- User accounts / login.
- Multiple transmitters (twins) — single crib camera only.

## Open questions (to resolve during planning)

1. **TURN server** — Firebase provides no TURN. Options: a free/public STUN with
   best-effort P2P (works on most home WiFi, may fail on some cellular/CGNAT),
   a self-hosted `coturn`, or a metered TURN provider. v1 could ship STUN-only
   and add TURN if real-world testing shows failures.
2. **Alert delivery** — sending FCM to receivers may need a small Cloud Function
   (still within free tier) vs. an alternative like writing an alert doc to
   Firestore that receivers listen to (simpler, no Functions, but requires the
   app to be running/socket open). Lean toward Firestore-listener alerts for v1
   to avoid Cloud Functions; use FCM only if background alerts are required.
3. **iOS background** — confirm the "screen-on, foreground, plugged in" model is
   acceptable in the field, since iOS will drop the stream if the app is
   backgrounded.

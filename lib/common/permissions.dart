import 'package:permission_handler/permission_handler.dart';

/// Role-specific permission requests. Transmitter needs camera + mic;
/// receiver needs mic (talk-back) + notifications (alerts). Callers should
/// show a rationale dialog before invoking these, and fall back to
/// audio-only capture on the transmitter if camera is denied.
class Permissions {
  static Future<bool> requestCamera() =>
      Permission.camera.request().then((s) => s.isGranted);

  static Future<bool> requestMicrophone() =>
      Permission.microphone.request().then((s) => s.isGranted);

  static Future<bool> requestNotifications() =>
      Permission.notification.request().then((s) => s.isGranted);

  /// Requests camera + mic for the transmitter role. Returns which of the
  /// two were granted so the caller can degrade to audio-only if camera
  /// was denied.
  static Future<({bool camera, bool microphone})> requestTransmitter() async {
    final statuses =
        await [Permission.camera, Permission.microphone].request();
    return (
      camera: statuses[Permission.camera]!.isGranted,
      microphone: statuses[Permission.microphone]!.isGranted,
    );
  }

  /// Requests mic + notifications for the receiver role.
  static Future<({bool microphone, bool notifications})>
      requestReceiver() async {
    final statuses =
        await [Permission.microphone, Permission.notification].request();
    return (
      microphone: statuses[Permission.microphone]!.isGranted,
      notifications: statuses[Permission.notification]!.isGranted,
    );
  }
}

import 'package:audio_engine/audio_engine.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

/// Implementacion real de MicrophonePermission usando permission_handler
/// (Android/iOS/Web via el plugin).
class DeviceMicrophonePermission implements MicrophonePermission {
  MicPermissionState _map(ph.PermissionStatus status) {
    if (status.isGranted || status.isLimited) return MicPermissionState.granted;
    if (status.isPermanentlyDenied) return MicPermissionState.permanentlyDenied;
    if (status.isRestricted) return MicPermissionState.restricted;
    if (status.isDenied) return MicPermissionState.denied;
    return MicPermissionState.unknown;
  }

  @override
  Future<MicPermissionState> check() async {
    return _map(await ph.Permission.microphone.status);
  }

  @override
  Future<MicPermissionState> request() async {
    return _map(await ph.Permission.microphone.request());
  }

  @override
  Future<void> openAppSettings() => ph.openAppSettings();
}

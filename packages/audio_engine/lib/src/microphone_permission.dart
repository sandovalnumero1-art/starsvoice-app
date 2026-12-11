enum MicPermissionState { granted, denied, permanentlyDenied, restricted, unknown }

/// Abstraccion del permiso de microfono. La implementacion real vive en
/// la app (usa plugins con platform channels), asi este paquete se
/// mantiene Dart puro y testeable sin dispositivo.
abstract class MicrophonePermission {
  Future<MicPermissionState> check();
  Future<MicPermissionState> request();
  Future<void> openAppSettings();
}

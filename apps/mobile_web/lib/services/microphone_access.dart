import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../l10n/l10n.dart';

/// Pide el microfono de forma silenciosa (sin dialogo propio) si todavia
/// no se pidio. Se llama al entrar a la app para que el sistema pregunte
/// una sola vez, de entrada, y no en medio de un ejercicio.
Future<void> requestMicrophoneUpfront() async {
  if (kIsWeb) return;
  final status = await ph.Permission.microphone.status;
  if (status.isDenied) await ph.Permission.microphone.request();
}

/// Garantiza el microfono antes de empezar a cantar/grabar. Devuelve true
/// si se puede seguir. Si el usuario lo nego, explica por que hace falta y
/// ofrece reintentar o abrir Configuracion (cuando Android ya no vuelve
/// a preguntar).
Future<bool> ensureMicrophoneAccess(BuildContext context) async {
  if (kIsWeb) return true;
  var status = await ph.Permission.microphone.status;
  if (status.isGranted) return true;

  status = await ph.Permission.microphone.request();
  if (status.isGranted) return true;
  if (!context.mounted) return false;

  final permanent = status.isPermanentlyDenied;
  final openSettings = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.cardElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      icon: const Icon(Icons.mic_off, color: AppColors.violet, size: 32),
      title: Text(t('Necesitamos tu micrófono')),
      content: Text(
        permanent
            ? t(
                'El micrófono está bloqueado para StarsVoice. Habilitalo desde Configuración '
                'para que podamos escuchar tu voz.',
              )
            : t('Sin el micrófono no podemos escuchar tu voz ni medir tu afinación.'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(t('Ahora no'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(permanent ? t('Abrir Configuración') : t('Reintentar')),
        ),
      ],
    ),
  );

  if (openSettings != true) return false;
  if (permanent) {
    await ph.openAppSettings();
    return false;
  }
  if (!context.mounted) return false;
  return ensureMicrophoneAccess(context);
}

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

import '../l10n/l10n.dart';

/// Version instalada (APK). Los parches OTA se suman encima.
const appVersion = '1.0.29';

/// Muestra el estado de las actualizaciones OTA (Shorebird): que parche
/// esta activo ahora mismo y un boton para forzar la busqueda de uno
/// nuevo. Pensada como herramienta de diagnostico -- sin esto, "¿bajo el
/// parche o no?" es imposible de confirmar desde afuera del dispositivo.
class UpdateStatusCard extends StatefulWidget {
  const UpdateStatusCard({super.key});

  @override
  State<UpdateStatusCard> createState() => _UpdateStatusCardState();
}

class _UpdateStatusCardState extends State<UpdateStatusCard> {
  final _updater = ShorebirdUpdater();
  String _message = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _message = t('Comprobando...');
    _loadCurrentPatch();
  }

  Future<void> _loadCurrentPatch() async {
    if (!_updater.isAvailable) {
      setState(
        () => _message =
            t('Shorebird no esta activo en este build (se corrio con "flutter run"/"flutter build" en vez de "shorebird release").'),
      );
      return;
    }
    try {
      final current = await _updater.readCurrentPatch();
      setState(() {
        _message = current != null
            ? t('Parche activo: #{n}', {'n': current.number})
            : t('Parche activo: ninguno (version base del release)');
      });
    } catch (error) {
      setState(() => _message = t('No se pudo leer el parche actual: {e}', {'e': error}));
    }
  }

  Future<void> _checkForUpdate() async {
    setState(() => _busy = true);
    try {
      final status = await _updater.checkForUpdate();
      switch (status) {
        case UpdateStatus.upToDate:
          setState(() => _message = t('Ya estas al dia, no hay parches nuevos.'));
        case UpdateStatus.outdated:
          await _updater.update();
          setState(
            () => _message =
                t('Parche nuevo descargado. Cerra la app del todo (sacala de recientes) y volve a abrirla para verlo.'),
          );
        case UpdateStatus.restartRequired:
          setState(
            () => _message =
                t('Ya hay un parche descargado esperando. Cerra la app del todo y volve a abrirla para aplicarlo.'),
          );
        case UpdateStatus.unavailable:
          setState(() => _message = t('Shorebird no esta disponible en este build.'));
      }
    } catch (error) {
      setState(() => _message = t('Error buscando actualizacion: {e}', {'e': error}));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _loadCurrentPatch();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Actualizaciones · StarsVoice {v}', {'v': appVersion}), style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(_message, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _checkForUpdate,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh, size: 18),
              label: Text(t('Buscar actualizacion')),
            ),
          ),
        ],
      ),
    );
  }
}

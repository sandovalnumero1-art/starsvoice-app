import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/legal_links.dart';
import '../services/pro_status.dart';
import '../services/singer_info_store.dart';
import '../services/voice_profile_store.dart';
import '../widgets/app_tour.dart';
import 'singer_info_screen.dart';
import 'pro_screen.dart';
import 'speech_analysis_screen.dart';
import 'students_screen.dart';
import 'update_status_card.dart';
import 'voice_encyclopedia_screen.dart';
import 'voice_songs_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Future<(Profile, Entitlement)> _future = _load();
  late Future<StoredVoiceProfile?> _voice = VoiceProfileStore.load();

  Future<(Profile, Entitlement)> _load() async {
    final userId = widget.authService.currentUser!.id;
    return (
      widget.repositories.profile.fetchProfile(userId),
      widget.repositories.profile.fetchEntitlement(userId),
    ).wait;
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('¿Borrar tu cuenta?')),
        content: Text(
          ProStatus.store(t('Se borran tu cuenta, tu perfil y todo tu progreso. No se puede deshacer. Si sos Pro, cancelá la suscripción en Google Play.')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('Cancelar'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(t('Borrar')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    try {
      await widget.authService.deleteAccount();
      navigator.popUntil((r) => r.isFirst);
      messenger?.showSnackBar(SnackBar(content: Text(t('Tu cuenta fue borrada.'))));
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Vuelve a preguntar sexo, edad y tiempo cantando.
  void _editSingerInfo() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SingerInfoScreen(
          onFinished: (info) async {
            await SingerInfoStore.save(gender: info.gender, age: info.age, experience: info.experience);
            try {
              await widget.repositories.profile.saveSingerInfo(
                widget.authService.currentUser!.id,
                gender: info.gender,
                age: info.age,
                experience: info.experience,
              );
            } catch (_) {}
            if (mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  void _pickLanguage(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(t('Idioma'), style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final e in appLanguages.entries)
              ListTile(
                title: Text(e.value),
                trailing: e.key == appLanguage.value ? const Icon(Icons.check, color: AppColors.aqua) : null,
                onTap: () {
                  setLanguage(e.key);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: t('Perfil'),
      accent: AppColors.blue,
      showBack: false,
      body: Stack(
        children: [
          FutureBuilder<(Profile, Entitlement)>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text(t('Error al cargar el perfil: {e}', {'e': snapshot.error})));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final (profile, entitlement) = snapshot.data!;
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  FadeSlideIn(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.gradientPrimary),
                          child: CircleAvatar(
                            radius: 38,
                            backgroundColor: AppColors.cardElevated,
                            backgroundImage: profile.avatarUrl != null ? NetworkImage(profile.avatarUrl!) : null,
                            child: profile.avatarUrl == null ? const Icon(Icons.person, size: 36) : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(profile.fullName ?? t('Sin nombre'), style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(widget.authService.currentUser?.email ?? '', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: FutureBuilder<StoredVoiceProfile?>(
                      future: _voice,
                      builder: (context, snap) => _VoiceCard(
                        profile: snap.data,
                        onTest: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SpeechAnalysisScreen(
                                authService: widget.authService,
                                repositories: widget.repositories,
                              ),
                            ),
                          );
                          if (mounted) setState(() => _voice = VoiceProfileStore.load());
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 80),
                    child: PremiumCard(
                      accent: AppColors.blue,
                      padding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProScreen(authService: widget.authService, repositories: widget.repositories),
                          ),
                        );
                      },
                      child: ListTile(
                        leading: const Icon(Icons.workspace_premium),
                        title: Text(t('Plan')),
                        trailing: ValueListenableBuilder<bool>(
                          valueListenable: ProStatus.active,
                          builder: (context, pro, _) => Chip(label: Text(entitlement.isPro || pro ? 'PRO' : 'FREE')),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 120),
                    child: PremiumCard(
                      accent: AppColors.blue,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.login),
                            title: Text(t('Proveedor de acceso')),
                            trailing: Text(profile.authProvider),
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          ListTile(
                            leading: const Icon(Icons.event),
                            title: Text(t('Miembro desde')),
                            trailing: Text(
                              '${profile.createdAt.day}/${profile.createdAt.month}/${profile.createdAt.year}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 140),
                    child: PremiumCard(
                      accent: AppColors.blue,
                      padding: EdgeInsets.zero,
                      onTap: () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute(builder: (_) => const VoiceEncyclopediaScreen())),
                      child: ListTile(
                        leading: const Icon(Icons.record_voice_over),
                        title: Text(t('Enciclopedia de voces')),
                        subtitle: Text(t('Tenores, barítonos, sopranos y más, con su tesitura')),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 142),
                    child: PremiumCard(
                      accent: AppColors.blue,
                      padding: EdgeInsets.zero,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              VoiceSongsScreen(authService: widget.authService, repositories: widget.repositories),
                        ),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.library_music),
                        title: Text(t('Temas para tu voz')),
                        subtitle: Text(t('Canciones según tu tipo de voz y en qué tono empezar')),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 138),
                    child: ValueListenableBuilder<bool>(
                      valueListenable: ProStatus.active,
                      builder: (context, pro, _) => PremiumCard(
                        accent: AppColors.amber,
                        padding: EdgeInsets.zero,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                StudentsScreen(authService: widget.authService, repositories: widget.repositories),
                          ),
                        ),
                        child: ListTile(
                          leading: const Icon(Icons.folder_shared, color: AppColors.amber),
                          title: Text(t('Mis cantantes')),
                          subtitle: Text(t('La voz y el rango de tus alumnos o amigos, y cómo mejoran')),
                          trailing: pro ? const Icon(Icons.chevron_right) : const AccentTag(label: 'PRO'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 140),
                    child: PremiumCard(
                      accent: AppColors.aqua,
                      padding: EdgeInsets.zero,
                      onTap: _editSingerInfo,
                      child: ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(t('Datos de cantante')),
                        subtitle: Text(t('Sexo, edad y tiempo cantando')),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 145),
                    child: PremiumCard(
                      accent: AppColors.blue,
                      padding: EdgeInsets.zero,
                      onTap: () => _pickLanguage(context),
                      child: ListTile(
                        leading: const Icon(Icons.language),
                        title: Text(t('Idioma')),
                        subtitle: Text(appLanguages[appLanguage.value] ?? ''),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 148),
                    child: PremiumCard(
                      accent: AppColors.violet,
                      padding: EdgeInsets.zero,
                      onTap: () => AppTour.requested.value = true,
                      child: ListTile(
                        leading: const Icon(Icons.menu_book),
                        title: Text(t('Ver el tutorial de nuevo')),
                        subtitle: Text(t('Qué hay en cada parte de la app y por dónde empezar')),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(delay: const Duration(milliseconds: 150), child: const UpdateStatusCard()),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 190),
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await widget.authService.signOut();
                        if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      icon: const Icon(Icons.logout, size: 18),
                      label: Text(t('Cerrar sesion')),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: TextButton(
                      onPressed: () => _confirmDeleteAccount(context),
                      style: TextButton.styleFrom(foregroundColor: AppColors.error),
                      child: Text(t('Borrar mi cuenta')),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () => openLink(privacyPolicyUrl),
                      child: Text(t('Ver política de privacidad')),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () => _showLicenses(context),
                      child: Text(t('Licencias'), style: AppTypography.mono(size: 10, color: AppColors.textTertiary)),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Tu voz de un vistazo: familia, subtipo, confianza y tesitura. Si todavia
/// no hiciste la prueba, invita a hacerla.
class _VoiceCard extends StatelessWidget {
  const _VoiceCard({required this.profile, required this.onTest});
  final StoredVoiceProfile? profile;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return PremiumCard(
      elevated: true,
      halo: true,
      sheen: true,
      onTap: onTest,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          RingProgress(
            value: p?.confidence ?? 0,
            size: 72,
            strokeWidth: 6,
            child: p == null
                ? const Icon(Icons.record_voice_over, size: 24)
                : Text('${(p.confidence * 100).round()}%', style: AppTypography.mono(size: 13, color: Colors.white)),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('TU VOZ'), style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4)),
                const SizedBox(height: 4),
                Text(
                  p == null ? t('Descubrí tu tipo de voz') : p.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serifItalic(size: 22, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  p == null
                      ? t('Hablá unos segundos y cantá la prueba de rango')
                      : [
                          t(voiceTypeLabels[p.family] ?? ''),
                          if (p.tessituraLow != null && p.tessituraHigh != null)
                            t('tesitura {a}–{b}', {'a': midiToNoteName(p.tessituraLow!), 'b': midiToNoteName(p.tessituraHigh!)}),
                          t(p.fromSinging ? 'con canto' : 'solo habla'),
                        ].where((s) => s.isNotEmpty).join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 20),
        ],
      ),
    );
  }
}

var _pianoLicense = false;

/// Licencias de terceros. El piano (CC-BY 3.0) exige dar credito al autor.
void _showLicenses(BuildContext context) {
  if (!_pianoLicense) {
    _pianoLicense = true;
    LicenseRegistry.addLicense(() => Stream.value(
      const LicenseEntryWithLineBreaks(['Salamander Grand Piano'], 'Salamander Grand Piano por Alexander Holm. Licencia Creative Commons Attribution 3.0 (CC-BY 3.0).'),
    ));
  }
  showLicensePage(context: context, applicationName: 'StarsVoice');
}

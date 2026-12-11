import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/singer_references.dart';
import '../services/song_recommender.dart';
import '../services/technique_academy.dart';
import '../services/voice_profile_store.dart';
import 'academy_screen.dart';
import '../widgets/tech_glyph.dart';

const _avatarColors = [AppColors.violet, AppColors.aqua, AppColors.pink, AppColors.amber, AppColors.blue];

Color _colorFor(SingerRef s) => _avatarColors[s.name.codeUnits.fold(0, (a, b) => a + b) % _avatarColors.length];

class _Avatar extends StatelessWidget {
  const _Avatar(this.singer, {this.size = 48});
  final SingerRef singer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = _colorFor(singer);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [c.withValues(alpha: 0.85), AppColors.violetDeep]),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 14)],
      ),
      child: Text(
        singer.initials,
        style: AppTypography.mono(size: size * 0.32, color: Colors.white, letterSpacing: 1),
      ),
    );
  }
}

/// "Cantantes con una voz similar a la tuya": 5 a 10 referencias segun tu
/// tipo de voz, tesitura, peso de la voz y los generos que te gustan.
class SimilarSingersScreen extends StatefulWidget {
  const SimilarSingersScreen({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<SimilarSingersScreen> createState() => _SimilarSingersScreenState();
}

class _SimilarSingersScreenState extends State<SimilarSingersScreen> {
  StoredVoiceProfile? _profile;
  Set<String> _genres = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await VoiceProfileStore.load();
    final g = await GenrePrefs.load();
    if (!mounted) return;
    setState(() {
      _profile = p;
      _genres = g;
      _loaded = true;
    });
  }

  void _toggle(String g) {
    setState(() => _genres.contains(g) ? _genres.remove(g) : _genres.add(g));
    GenrePrefs.save(_genres);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final matches = _loaded ? similarSingers(_profile, _genres) : const <SingerMatch>[];
    final p = _profile;
    return AuroraScaffold(
      title: t('Voces similares'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.pink,
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
              children: [
                GradientTitle(t('Cantantes con una voz similar a la tuya'), accent: AppColors.pink, maxLines: 2, style: text.titleLarge),
                const SizedBox(height: 4),
                Text(
                  p == null
                      ? t('Hacé la prueba de voz (Descubrí tu voz) para recomendaciones según tu tipo de voz y tu tesitura. Mientras, te mostramos según tus géneros.')
                      : t('Según tu perfil: {tipo}. Son referencias para aprender técnica, no para copiar una voz.', {'tipo': p.label}),
                  style: text.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(t('GÉNEROS QUE TE GUSTAN'), style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 3)),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in singerGenres)
                      FilterChip(label: Text(t(g)), selected: _genres.contains(g), onSelected: (_) => _toggle(g)),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (matches.isEmpty)
                  Text(t('Elegí uno o más géneros para ver recomendaciones.'), style: text.bodyMedium)
                else
                  for (final m in matches)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: PremiumCard(
                        accent: _colorFor(m.singer),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SingerDetailScreen(
                              singer: m.singer,
                              profile: p,
                              authService: widget.authService,
                              repositories: widget.repositories,
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Avatar(m.singer),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.singer.name, style: text.titleMedium),
                                  Text(
                                    '${t(m.singer.typeLabel)} · ${m.singer.genres.map(t).join(', ')}',
                                    style: text.bodySmall,
                                  ),
                                  const SizedBox(height: 4),
                                  for (final r in m.reasons.take(3))
                                    Text('✓ ${t(r)}', style: text.bodySmall?.copyWith(color: AppColors.aqua)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

/// Ficha de un cantante: tipo de voz (con su grado de certeza), zona comoda,
/// estilo, tecnicas, canciones para practicar y "Aprender su estilo vocal".
class SingerDetailScreen extends StatelessWidget {
  const SingerDetailScreen({
    super.key,
    required this.singer,
    required this.profile,
    required this.authService,
    required this.repositories,
  });
  final SingerRef singer;
  final StoredVoiceProfile? profile;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 3);
    final c = _colorFor(singer);
    final lo = profile?.tessituraLow, hi = profile?.tessituraHigh;
    String? fit;
    if (lo != null && hi != null) {
      final d = ((singer.tessLow + singer.tessHigh) - (lo + hi)) / 2;
      if (d.abs() >= 10) {
        fit = t('Su zona está en otra octava que la tuya: sus canciones sirven igual, cantadas en tu octava.');
      } else if (d >= 3) {
        fit = t('Canta unos {n} semitonos más agudo que tu zona cómoda: el karaoke te transporta sus canciones a tu tono.', {'n': d.round()});
      } else if (d <= -3) {
        fit = t('Canta unos {n} semitonos más grave que tu zona cómoda: el karaoke te transporta sus canciones a tu tono.', {'n': (-d).round()});
      } else {
        fit = t('Su zona cómoda es muy parecida a la tuya.');
      }
    }
    return AuroraScaffold(
      title: singer.name,
      eyebrow: t('Ficha vocal'),
      accent: c,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Center(child: _Avatar(singer, size: 92)),
          const SizedBox(height: AppSpacing.md),
          Center(child: Text(singer.name, style: text.headlineSmall)),
          Center(child: Text(singer.genres.map(t).join(' · '), style: text.bodySmall)),
          const SizedBox(height: AppSpacing.lg),
          PremiumCard(
            accent: c,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('TIPO DE VOZ'), style: section),
                const SizedBox(height: 4),
                Text(t(singer.typeLabel), style: text.titleMedium),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      switch (singer.certainty) {
                        Certainty.documentada => Icons.verified_outlined,
                        Certainty.estimada => Icons.help_outline,
                        Certainty.discutida => Icons.help_outline,
                      },
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(t(certaintyLabel(singer.certainty)), style: text.bodySmall)),
                  ],
                ),
                if (singer.certaintyNote != null) ...[
                  const SizedBox(height: 4),
                  Text(t(singer.certaintyNote!), style: text.bodySmall),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(t('ZONA CÓMODA (APROXIMADA)'), style: section),
                const SizedBox(height: 4),
                Text(
                  '${SongRecommender.noteName(singer.tessLow)} – ${SongRecommender.noteName(singer.tessHigh)}',
                  style: text.titleMedium,
                ),
                Text(
                  t('Estimada a partir de grabaciones; no es una medición oficial.'),
                  style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                ),
                if (fit != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(fit, style: text.bodyMedium?.copyWith(color: AppColors.aqua)),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('SU INTERPRETACIÓN'), style: section),
                const SizedBox(height: 4),
                Text(t(singer.style), style: text.bodyMedium),
                if (singer.registers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(t('Registros: {r}', {'r': singer.registers.map(t).join(', ')}), style: text.bodySmall),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(t('TÉCNICAS DESTACADAS'), style: section),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in singer.techniques)
                      if (TechniqueAcademy.byId(id) case final tech?)
                        ActionChip(
                          avatar: TechGlyph(tech.id, size: 16, color: tech.color),
                          label: Text(t(tech.name)),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TechniqueScreen(tech: tech, authService: authService, repositories: repositories),
                            ),
                          ),
                        ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('CANCIONES PARA PRACTICAR'), style: section),
                const SizedBox(height: AppSpacing.sm),
                for (final (title, diff) in singer.songs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.music_note, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(title, style: text.bodyMedium)),
                        Text(
                          t(const ['Fácil', 'Media', 'Difícil'][diff - 1]),
                          style: AppTypography.mono(
                            size: 9.5,
                            color: const [AppColors.success, AppColors.warning, AppColors.error][diff - 1],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  t('Podés cantarlas en Karaoke: la app las lleva a tu tono si te quedan altas o bajas.'),
                  style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          GradientButton(
            label: t('APRENDER SU ESTILO VOCAL'),
            icon: Icons.menu_book,
            onPressed: () => startTechRoutine(
              context,
              techIds: styleTechniques([singer]),
              title: t('El estilo de {n}', {'n': singer.name}),
              authService: authService,
              repositories: repositories,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('El objetivo no es copiar su voz, sino aprender las habilidades técnicas de su estilo con tu propia voz.'),
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}

/// "Combina tus artistas favoritos": elegis 2 o 3 y la app arma una rutina
/// con las tecnicas que comparten y las que aporta cada uno.
class CombineSingersScreen extends StatefulWidget {
  const CombineSingersScreen({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<CombineSingersScreen> createState() => _CombineSingersScreenState();
}

class _CombineSingersScreenState extends State<CombineSingersScreen> {
  final _chosen = <SingerRef>[];

  void _toggle(SingerRef s) {
    setState(() {
      if (_chosen.contains(s)) {
        _chosen.remove(s);
      } else if (_chosen.length < 3) {
        _chosen.add(s);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final techs = _chosen.length >= 2 ? styleTechniques(_chosen, max: 6) : const <String>[];
    return AuroraScaffold(
      title: t('Combiná tus artistas'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.amber,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
              children: [
                Text(
                  t('Elegí 2 o 3 cantantes y la app arma una rutina con sus técnicas, adaptada a tu voz, para que desarrolles un estilo propio.'),
                  style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in singers)
                      FilterChip(
                        avatar: _Avatar(s, size: 22),
                        label: Text(s.name),
                        selected: _chosen.contains(s),
                        onSelected: (_) => _toggle(s),
                      ),
                  ],
                ),
                if (techs.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  PremiumCard(
                    accent: AppColors.amber,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _chosen.map((s) => s.name).join(' + '),
                          style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 1.6),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (final id in techs)
                          if (TechniqueAcademy.byId(id) case final tech?)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  TechBadge(tech.id, color: tech.color, size: 30, glow: false),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(child: Text(t(tech.name), style: text.bodyMedium)),
                                  Text(
                                    _chosen.where((s) => s.techniques.contains(id)).map((s) => s.initials).join(' · '),
                                    style: AppTypography.mono(size: 9, color: AppColors.textTertiary),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
              child: GradientButton(
                label: _chosen.length < 2 ? t('ELEGÍ AL MENOS 2') : t('CREAR MI RUTINA'),
                icon: Icons.library_music,
                onPressed: _chosen.length < 2
                    ? null
                    : () => startTechRoutine(
                        context,
                        techIds: techs,
                        title: _chosen.map((s) => s.name).join(' + '),
                        authService: widget.authService,
                        repositories: widget.repositories,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

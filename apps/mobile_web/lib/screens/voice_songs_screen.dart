import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/song_recommender.dart';
import '../services/voice_profile_store.dart';

const _difficultyLabels = {1: 'Fácil', 2: 'Intermedia', 3: 'Difícil'};
const _difficultyColors = {1: AppColors.aqua, 2: AppColors.amber, 3: AppColors.pink};

/// De donde sale la tesitura con la que se calcula el tono.
enum _RangeSource { tessitura, rangeTest, typical }

class _UserVoice {
  const _UserVoice(this.voice, this.low, this.high, this.source);
  final SongVoice? voice;
  final int? low;
  final int? high;
  final _RangeSource source;
}

/// Temas que suelen quedar comodos para cada tipo de voz y en que tono
/// empezar cada uno segun tu tesitura (o la tipica de la voz elegida).
class VoiceSongsScreen extends StatefulWidget {
  const VoiceSongsScreen({super.key, this.authService, this.repositories});

  final AuthService? authService;
  final AppRepositories? repositories;

  @override
  State<VoiceSongsScreen> createState() => _VoiceSongsScreenState();
}

class _VoiceSongsScreenState extends State<VoiceSongsScreen> {
  late final Future<_UserVoice> _user = _load();

  SongVoice? _voice;
  int? _difficulty;
  String? _genre;

  Future<_UserVoice> _load() async {
    final profile = await VoiceProfileStore.load();
    final voice = profile == null ? null : SongRecommender.voiceFor(profile.family, profile.subtype);
    final low = profile?.tessituraLow;
    final high = profile?.tessituraHigh;
    if (low != null && high != null && high > low) return _UserVoice(voice, low, high, _RangeSource.tessitura);
    try {
      final userId = widget.authService?.currentUser?.id;
      final range = userId == null ? null : await widget.repositories?.vocalRange.fetchLatest(userId);
      if (range != null && range.highestNoteMidi - range.lowestNoteMidi >= 10) {
        // La extension completa incluye los extremos: la zona comoda queda
        // un poco adentro.
        return _UserVoice(voice, range.lowestNoteMidi + 2, range.highestNoteMidi - 2, _RangeSource.rangeTest);
      }
    } catch (_) {}
    return _UserVoice(voice, null, null, _RangeSource.typical);
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: t('Temas para tu voz'),
      eyebrow: t('Repertorio'),
      accent: AppColors.pink,
      body: FutureBuilder<_UserVoice>(
        future: _user,
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user == null) return const Center(child: CircularProgressIndicator());
          final voice = _voice ?? user.voice ?? SongVoice.tenor;
          final typical = SongRecommender.tessitura[voice]!;
          final low = user.low ?? typical.$1;
          final high = user.high ?? typical.$2;
          final all = SongRecommender.songsFor(voice);
          final genres = {for (final s in all) s.genre}.toList()..sort();
          final genre = genres.contains(_genre) ? _genre : null;
          final songs = [
            for (final s in all)
              if ((_difficulty == null || s.difficulty == _difficulty) && (genre == null || s.genre == genre))
                SongRecommender.fit(s, low, high),
          ];
          final rangeText = '${SongRecommender.noteName(low)} – ${SongRecommender.noteName(high)}';
          final text = Theme.of(context).textTheme;

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: FadeSlideIn(
                    child: PremiumCard(
                      accent: AppColors.pink,
                      elevated: true,
                      halo: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                t('TU TESITURA'),
                                style: AppTypography.mono(size: 10, color: AppColors.pink, letterSpacing: 2.4),
                              ),
                              const SizedBox(width: 8),
                              const EqualizerBars(bars: 4, height: 10, barWidth: 2.5),
                            ],
                          ),
                          const SizedBox(height: 6),
                          GradientTitle(rangeText, accent: AppColors.pink, style: text.headlineSmall),
                          const SizedBox(height: 4),
                          Text(switch (user.source) {
                            _RangeSource.tessitura => t('Calculado con tu tesitura medida.'),
                            _RangeSource.rangeTest => t('Calculado con tu prueba de rango vocal.'),
                            _RangeSource.typical => t('Tesitura típica de {voz}. Hacé la prueba de rango para ajustar los tonos a tu voz.', {
                              'voz': SongRecommender.voiceLabel(voice),
                            }),
                          }, style: text.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _PillRow(
                  children: [
                    for (final v in SongVoice.values)
                      _Pill(
                        label: SongRecommender.voiceLabel(v),
                        color: AppColors.pink,
                        selected: v == voice,
                        onTap: () => setState(() => _voice = v),
                      ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: _PillRow(
                  children: [
                    for (final d in <int?>[null, 1, 2, 3])
                      _Pill(
                        label: d == null ? t('Todas') : t(_difficultyLabels[d]!),
                        color: d == null ? AppColors.violet : _difficultyColors[d]!,
                        selected: _difficulty == d,
                        onTap: () => setState(() => _difficulty = d),
                      ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: _PillRow(
                  children: [
                    for (final g in <String?>[null, ...genres])
                      _Pill(
                        label: g == null ? t('Todos') : t(g),
                        color: AppColors.blue,
                        selected: genre == g,
                        onTap: () => setState(() => _genre = g),
                      ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    t('{n} temas', {'n': songs.length}),
                    style: AppTypography.mono(size: 10, color: AppColors.textSecondary, letterSpacing: 2),
                  ),
                ),
              ),
              if (songs.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  sliver: SliverToBoxAdapter(child: Text(t('No hay temas con esos filtros.'), style: text.bodyMedium)),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                sliver: SliverList.separated(
                  itemCount: songs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) => FadeSlideIn(
                    key: ValueKey('${voice.name}-${songs[i].song.title}'),
                    delay: Duration(milliseconds: math.min(30 * i, 240)),
                    child: _SongCard(fit: songs[i]),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxl),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    t('Tonos y rangos aproximados de la versión más conocida. Si tu pista está en otro tono, ajustá a oído.'),
                    style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SongCard extends StatelessWidget {
  const _SongCard({required this.fit});
  final SongFit fit;

  @override
  Widget build(BuildContext context) {
    final song = fit.song;
    final text = Theme.of(context).textTheme;
    final color = _difficultyColors[song.difficulty]!;
    final original = SongRecommender.keyName(song.keyRoot, song.minor);
    final shift = fit.keyShift;
    final sign = shift > 0 ? '+$shift' : '$shift';
    final octaves = fit.octaves;
    return PremiumCard(
      accent: color,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t(_difficultyLabels[song.difficulty]!)} · ${t(song.genre)}'.toUpperCase(),
                  style: AppTypography.mono(size: 9.5, color: color, letterSpacing: 1.6),
                ),
                const SizedBox(height: 4),
                Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                const SizedBox(height: 8),
                Text(t('Original: {tono}', {'tono': original}), style: text.bodySmall),
                Text(
                  shift == 0
                      ? t('Empezá en {tono} (tono original)', {'tono': original})
                      : t('Empezá en {tono} ({n})', {
                          'tono': SongRecommender.keyName(fit.newKeyRoot, song.minor),
                          'n': sign,
                        }),
                  style: text.bodyMedium?.copyWith(color: AppColors.aqua, fontWeight: FontWeight.w600),
                ),
                if (octaves != 0)
                  Text(
                    octaves.abs() == 1
                        ? t(octaves > 0 ? 'Cantala una octava más arriba' : 'Cantala una octava más abajo')
                        : t(octaves > 0 ? 'Cantala {n} octavas más arriba' : 'Cantala {n} octavas más abajo', {
                            'n': octaves.abs(),
                          }),
                    style: text.bodySmall?.copyWith(color: AppColors.aqua),
                  ),
                const SizedBox(height: 6),
                Text(
                  t('Melodía: {a} → en tu voz: {b}', {
                    'a': '${SongRecommender.noteName(song.lowMidi)}–${SongRecommender.noteName(song.highMidi)}',
                    'b': '${SongRecommender.noteName(fit.low)}–${SongRecommender.noteName(fit.high)}',
                  }),
                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary),
                ),
                if (fit.excess > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      t('Rango amplio: pide {n} semitonos más que tu tesitura', {'n': fit.excess}),
                      style: AppTypography.mono(size: 10, color: AppColors.warning),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.14),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Center(
              child: Text(shift == 0 ? '0' : sign, style: AppTypography.statNumber(size: 20)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillRow extends StatelessWidget {
  const _PillRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 0),
      scrollDirection: Axis.horizontal,
      children: [
        for (final c in children) Padding(padding: const EdgeInsets.only(right: 8), child: c),
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color, required this.selected, required this.onTap});
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: selected ? color.withValues(alpha: 0.2) : AppColors.card.withValues(alpha: 0.85),
          border: Border.all(color: selected ? color.withValues(alpha: 0.75) : Colors.white.withValues(alpha: 0.08)),
          boxShadow: selected ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 12)] : null,
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTypography.mono(size: 10, letterSpacing: 1.4, color: selected ? Colors.white : AppColors.textSecondary),
        ),
      ),
    );
  }
}

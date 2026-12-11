import 'dart:async';
import '../l10n/l10n.dart';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/local_song_store.dart';
import '../services/piano_player.dart';
import 'song_performance_screen.dart';

/// Ficha de la cancion: portada animada, datos, la forma de la melodia y
/// un boton para escucharla con el piano antes de cantarla.
class SongDetailScreen extends StatefulWidget {
  const SongDetailScreen({super.key, required this.song, required this.authService, required this.repositories});

  final Song song;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<SongDetailScreen> createState() => _SongDetailScreenState();
}

class _SongDetailScreenState extends State<SongDetailScreen> {
  late final SongTimeline? _timeline = widget.song.lyricsAndMelody == null
      ? null
      : SongTimeline.fromJson(widget.song.lyricsAndMelody!);
  final _piano = PianoPlayer();
  final _playhead = ValueNotifier<int>(-1);
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    final notes = _timeline?.notes;
    if (notes != null && notes.isNotEmpty) PianoPlayer.preload(notes.take(24).map((n) => n.midiNote));
  }

  @override
  void dispose() {
    _playing = false;
    _piano.dispose();
    _playhead.dispose();
    super.dispose();
  }

  /// Toca el comienzo de la melodia (hasta ~12 s) con el piano.
  Future<void> _preview() async {
    final notes = _timeline?.notes;
    if (notes == null || notes.isEmpty) return;
    if (_playing) {
      setState(() => _playing = false);
      _playhead.value = -1;
      return;
    }
    setState(() => _playing = true);
    var elapsed = 0;
    for (var i = 0; i < notes.length && _playing && mounted; i++) {
      final start = notes[i].startMs ?? elapsed;
      if (start > 12000) break;
      final wait = start - elapsed;
      if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
      if (!_playing || !mounted) break;
      elapsed = start;
      _playhead.value = i;
      unawaited(_piano.play(notes[i].midiNote, volume: 0.8));
      await Future.delayed(Duration(milliseconds: notes[i].durationMs));
      elapsed += notes[i].durationMs;
    }
    if (mounted) setState(() => _playing = false);
    _playhead.value = -1;
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    final notes = _timeline?.notes ?? const <SongNote>[];
    final minutes = song.durationSeconds ~/ 60;
    final seconds = (song.durationSeconds % 60).toString().padLeft(2, '0');
    return AuroraScaffold(
      title: song.title,
      eyebrow: LocalSongStore.isImported(song) ? t('Tu canción') : t('Canción'),
      accent: AppColors.pink,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          FadeSlideIn(
            child: _Cover(title: song.title, artist: song.artist, spinning: _playing),
          ),
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: t('DIFICULTAD'),
                    child: _DifficultyDots(level: song.difficulty),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatTile(
                    label: t('RANGO'),
                    child: Text(
                      '${midiToNoteName(song.lowestNoteMidi)}–${midiToNoteName(song.highestNoteMidi)}',
                      style: AppTypography.mono(size: 13, color: Colors.white, letterSpacing: 0.6),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StatTile(
                    label: t('DURACIÓN'),
                    child: Text('$minutes:$seconds', style: AppTypography.mono(size: 13, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 140),
              child: PremiumCard(
                accent: AppColors.pink,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          t('LA MELODÍA'),
                          style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _preview,
                          icon: Icon(_playing ? Icons.stop : Icons.play_arrow_rounded, size: 18),
                          label: Text(_playing ? t('Parar') : t('Escuchar')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<int>(
                      valueListenable: _playhead,
                      builder: (context, playing, _) => SizedBox(
                        height: 86,
                        width: double.infinity,
                        child: CustomPaint(painter: _MelodyPainter(notes, playing)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: GradientButton(
              label: t('CANTAR'),
              icon: Icons.mic,
              onPressed: () {
                setState(() => _playing = false);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SongPerformanceScreen(
                      song: song,
                      authService: widget.authService,
                      repositories: widget.repositories,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Portada: un disco con el degradado aurora que gira mientras suena.
class _Cover extends StatefulWidget {
  const _Cover({required this.title, required this.artist, required this.spinning});
  final String title;
  final String artist;
  final bool spinning;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didUpdateWidget(covariant _Cover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning && !_spin.isAnimating) _spin.repeat();
    if (!widget.spinning && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      accent: AppColors.pink,
      elevated: true,
      halo: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          RotationTransition(
            turns: _spin,
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const SweepGradient(
                  colors: [AppColors.violet, AppColors.blue, AppColors.aqua, AppColors.violetDeep, AppColors.violet],
                ),
                boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.45), blurRadius: 28)],
              ),
              child: Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.bgPrimary,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: const Icon(Icons.music_note, color: Colors.white, size: 26),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serifItalic(size: 26, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(widget.artist, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary, letterSpacing: 1.6)),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child),
        ],
      ),
    );
  }
}

class _DifficultyDots extends StatelessWidget {
  const _DifficultyDots({required this.level});
  final int level;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= level ? AppColors.aqua : Colors.white.withValues(alpha: 0.12),
              boxShadow: i <= level ? [BoxShadow(color: AppColors.aqua.withValues(alpha: 0.5), blurRadius: 6)] : null,
            ),
          ),
      ],
    );
  }
}

/// La forma de la melodia: una barrita por nota a su altura y su duracion;
/// la que suena al escucharla se ilumina.
class _MelodyPainter extends CustomPainter {
  _MelodyPainter(this.notes, this.playing);
  final List<SongNote> notes;
  final int playing;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = <(double, double, int, int)>[]; // (start, dur, midi, index)
    var t = 0.0;
    for (var i = 0; i < notes.length; i++) {
      final start = (notes[i].startMs ?? t).toDouble();
      if (start > 16000) break;
      shown.add((start, notes[i].durationMs.toDouble(), notes[i].midiNote, i));
      t = start + notes[i].durationMs;
    }
    if (shown.isEmpty) return;
    final end = shown.map((n) => n.$1 + n.$2).reduce(math.max);
    final lo = shown.map((n) => n.$3).reduce(math.min) - 1;
    final hi = shown.map((n) => n.$3).reduce(math.max) + 1;
    final paint = Paint();
    for (final (start, dur, midi, index) in shown) {
      final x0 = start / end * size.width;
      final x1 = (start + dur) / end * size.width;
      final y = size.height - (midi - lo) / (hi - lo) * size.height;
      final active = index == playing;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(x0 + 1, y - 3.5, math.max(x0 + 4, x1 - 1), y + 3.5),
        const Radius.circular(3.5),
      );
      if (active) {
        paint.color = AppColors.aqua.withValues(alpha: 0.35);
        canvas.drawRRect(rect.inflate(5), paint);
      }
      paint.shader = LinearGradient(
        colors: active ? [Colors.white, AppColors.aqua] : [AppColors.violet, AppColors.blue],
      ).createShader(rect.outerRect);
      canvas.drawRRect(rect, paint);
      paint.shader = null;
    }
  }

  @override
  bool shouldRepaint(covariant _MelodyPainter oldDelegate) => oldDelegate.playing != playing;
}

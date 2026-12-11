import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';
import '../app_spacing.dart';

/// Carril de notas estilo "guia de karaoke": muestra la nota actual y las
/// vecinas, ubicadas verticalmente segun su altura (como un mini
/// pentagrama), con un punto que sigue el tono detectado en vivo y un
/// efecto de acierto/fallo por nota ya cantada.
///
/// No depende de core_models a proposito (design_system es un paquete de
/// UI puro) -- [midiNotes] es la secuencia completa en numeros MIDI y
/// [hitResults] es paralelo: null = todavia no cantada, true = acierto,
/// false = fallo.
class NoteHitLane extends StatelessWidget {
  const NoteHitLane({
    super.key,
    required this.midiNotes,
    required this.currentIndex,
    required this.hitResults,
    this.liveCentsOff,
    this.height = 168,
    this.windowRadius = 3,
  });

  final List<int> midiNotes;
  final int currentIndex;
  final List<bool?> hitResults;
  final double? liveCentsOff;
  final double height;
  final int windowRadius;

  @override
  Widget build(BuildContext context) {
    if (midiNotes.isEmpty) return SizedBox(height: height);

    final minMidi = midiNotes.reduce((a, b) => a < b ? a : b).toDouble();
    final maxMidi = midiNotes.reduce((a, b) => a > b ? a : b).toDouble();
    final span = (maxMidi - minMidi).clamp(1, 999).toDouble();

    const slotWidth = 58.0;
    const pillHeight = 30.0;
    final rowSpan = height - pillHeight - AppSpacing.lg;

    double yFor(int midi) {
      final t = (midi - minMidi) / span;
      return AppSpacing.sm + (1 - t) * rowSpan;
    }

    final start = (currentIndex - windowRadius).clamp(0, midiNotes.length);
    final end = (currentIndex + windowRadius + 1).clamp(0, midiNotes.length);

    return SizedBox(
      height: height,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Linea de "playhead" central.
            Align(
              alignment: Alignment.center,
              child: Container(width: 2, height: height, color: Colors.white.withValues(alpha: 0.12)),
            ),
            for (var i = start; i < end; i++)
              _NotePill(
                key: ValueKey('note-$i'),
                offsetFromCurrent: (i - currentIndex) * slotWidth,
                y: yFor(midiNotes[i]),
                isCurrent: i == currentIndex,
                hit: hitResults.length > i ? hitResults[i] : null,
              ),
            if (liveCentsOff != null && currentIndex < midiNotes.length)
              _VoiceDot(baseY: yFor(midiNotes[currentIndex]), centsOff: liveCentsOff!, rowSpan: rowSpan),
          ],
        ),
      ),
    );
  }
}

class _NotePill extends StatelessWidget {
  const _NotePill({
    super.key,
    required this.offsetFromCurrent,
    required this.y,
    required this.isCurrent,
    required this.hit,
  });

  final double offsetFromCurrent;
  final double y;
  final bool isCurrent;
  final bool? hit;

  @override
  Widget build(BuildContext context) {
    final sung = hit != null;
    final width = isCurrent ? 46.0 : 34.0;
    final pillHeight = isCurrent ? 30.0 : 22.0;

    Color fill;
    Color border;
    List<BoxShadow>? shadow;
    if (sung) {
      if (hit!) {
        fill = AppColors.aqua.withValues(alpha: 0.9);
        border = AppColors.aqua;
        shadow = [BoxShadow(color: AppColors.aqua.withValues(alpha: 0.55), blurRadius: 16)];
      } else {
        fill = AppColors.error.withValues(alpha: 0.22);
        border = AppColors.error.withValues(alpha: 0.6);
      }
    } else if (isCurrent) {
      fill = AppColors.violet.withValues(alpha: 0.22);
      border = AppColors.blue.withValues(alpha: 0.85);
      shadow = [BoxShadow(color: AppColors.blue.withValues(alpha: 0.4), blurRadius: 14)];
    } else {
      fill = Colors.white.withValues(alpha: 0.04);
      border = Colors.white.withValues(alpha: 0.1);
    }

    return AnimatedPositioned(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      left: 0,
      right: 0,
      top: y - pillHeight / 2,
      height: pillHeight,
      child: Center(
        child: Transform.translate(
          offset: Offset(offsetFromCurrent, 0),
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.curve,
            width: width,
            height: pillHeight,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(pillHeight / 2),
              border: Border.all(color: border, width: 1.4),
              boxShadow: shadow,
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceDot extends StatelessWidget {
  const _VoiceDot({required this.baseY, required this.centsOff, required this.rowSpan});

  final double baseY;
  final double centsOff;
  final double rowSpan;

  @override
  Widget build(BuildContext context) {
    final clamped = centsOff.clamp(-100, 100) / 100;
    final y = baseY - clamped * (rowSpan / 4);
    final inTune = centsOff.abs() <= 25;
    final color = inTune ? AppColors.aqua : (centsOff > 0 ? AppColors.sharp : AppColors.flat);

    return AnimatedPositioned(
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      left: 0,
      right: 0,
      top: y - 14,
      height: 28,
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (inTune)
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.6), width: 1.4),
                ),
              ),
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: color, width: 3),
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 10)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

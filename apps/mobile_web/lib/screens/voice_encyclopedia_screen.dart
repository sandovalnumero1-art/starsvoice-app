import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// Enciclopedia de tipos y subtipos de voz (tenores, barítonos, bajos,
/// sopranos, mezzos, contraltos, voces infantiles y las agudas
/// masculinas especiales) con su tesitura aproximada y rasgos
/// caracteristicos. Los rangos son de repertorio, no limites
/// absolutos -- lo aclaramos en pantalla para no sonar tajantes.
class VoiceEncyclopediaScreen extends StatefulWidget {
  const VoiceEncyclopediaScreen({super.key, this.highlight});

  /// Subtipos a resaltar (p.ej. los sugeridos por el ultimo test de rango).
  final Set<String>? highlight;

  @override
  State<VoiceEncyclopediaScreen> createState() => _VoiceEncyclopediaScreenState();
}

class _VoiceEncyclopediaScreenState extends State<VoiceEncyclopediaScreen> {
  VoiceFamily? _filter;

  @override
  Widget build(BuildContext context) {
    final entries = voiceSubtypeCatalog.where((s) => _filter == null || s.family == _filter).toList();

    return Scaffold(
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.violet, top: -180, left: -100, size: 420, opacity: 0.28),
          const AmbientOrb(
            color: AppColors.aqua,
            bottom: 80,
            right: -140,
            size: 300,
            opacity: 0.14,
            period: Duration(seconds: 20),
            delay: Duration(seconds: 3),
          ),
          const Positioned.fill(child: NoiseOverlay()),
          const Positioned.fill(child: AmbientParticles(count: 6)),
          const AuroraBeam(top: -320),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        _GlassIconButton(icon: Icons.arrow_back, onTap: () => Navigator.of(context).maybePop()),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('StarsVoice', style: AppTypography.mono(size: 10.5, letterSpacing: 3)),
                              const SizedBox(height: 2),
                              Text(t('Enciclopedia de voces'), style: Theme.of(context).textTheme.headlineSmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      t('Los rangos son de repertorio, no límites absolutos: podés superarlos y seguir perteneciendo a otra categoría.'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, bottom: AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _FilterPill(
                            label: t('Todas'),
                            selected: _filter == null,
                            onTap: () => setState(() => _filter = null),
                          ),
                          for (final f in VoiceFamily.values) ...[
                            const SizedBox(width: AppSpacing.sm),
                            _FilterPill(
                              label: t(f.label),
                              selected: _filter == f,
                              onTap: () => setState(() => _filter = f),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                  sliver: SliverList.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final s = entries[i];
                      final isHighlighted = widget.highlight?.contains(s.name) ?? false;
                      return FadeSlideIn(
                        delay: Duration(milliseconds: (30 * i).clamp(0, 300)),
                        child: _SubtypeCard(subtype: s, highlighted: isHighlighted),
                      );
                    },
                  ),
                ),
                if (_filter == null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
                    sliver: SliverToBoxAdapter(
                      child: FadeSlideIn(
                        child: PremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('REGISTROS · NO SON TIPOS DE VOZ'),
                                style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                t('Cualquier tipo de voz puede usar estas técnicas.'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              for (final r in voiceRegisters) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(top: 6, right: 8),
                                        child: Icon(Icons.circle, size: 5, color: AppColors.aqua),
                                      ),
                                      Expanded(
                                        child: RichText(
                                          text: TextSpan(
                                            style: Theme.of(context).textTheme.bodySmall,
                                            children: [
                                              TextSpan(
                                                text: '${t(r.$1)}: ',
                                                style: const TextStyle(
                                                  color: AppColors.textPrimary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              TextSpan(text: t(r.$2)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubtypeCard extends StatelessWidget {
  const _SubtypeCard({required this.subtype, required this.highlighted});
  final VoiceSubtype subtype;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      elevated: highlighted,
      halo: highlighted,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(t(subtype.name), style: Theme.of(context).textTheme.titleMedium)),
              if (highlighted) AccentTag(label: t('TU AFINIDAD')),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${midiToNoteName(subtype.lowMidi)} — ${midiToNoteName(subtype.highMidi)}',
            style: AppTypography.mono(size: 11, color: AppColors.aqua),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final trait in subtype.traits)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.cardElevated,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: Text(t(trait), style: Theme.of(context).textTheme.labelSmall),
                ),
            ],
          ),
          if (subtype.note != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(t(subtype.note!), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? AppColors.gradientPrimary : null,
          color: selected ? null : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: selected ? null : Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: selected ? Colors.white : AppColors.textSecondary, fontSize: 13),
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 18, color: AppColors.textPrimary)),
      ),
    );
  }
}

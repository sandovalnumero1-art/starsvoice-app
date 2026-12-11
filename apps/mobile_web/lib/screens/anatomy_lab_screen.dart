import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../l10n/l10n.dart';
import '../services/anatomy_3d.dart';
import '../services/anatomy_images.dart';
import '../services/anatomy_lab_data.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/technique_academy.dart';
import '../services/voice_synth.dart';
import 'academy_screen.dart';

/// Laboratorio anatomico (modo PRO).
///
/// Hoy muestra ILUSTRACIONES 2D de hombre y mujer (frontal y lateral) con
/// zonas iluminadas y animaciones educativas, una vista posterior y 360°
/// ESQUEMATICA, y el esquema de la glotis. No son modelos 3D ni mediciones
/// de tu voz. Cuando exista un [AnatomyRenderer] con los GLB definitivos, el
/// escenario lo usa en lugar de las ilustraciones con los mismos controles.
class AnatomyLabScreen extends StatefulWidget {
  const AnatomyLabScreen({super.key, this.animId, this.techId, this.authService, this.repositories});

  /// Animacion 3D preseleccionada (registro GLB).
  final String? animId;

  /// Tecnica de la academia desde la que se abrio.
  final String? techId;
  final AuthService? authService;
  final AppRepositories? repositories;

  @override
  State<AnatomyLabScreen> createState() => _AnatomyLabScreenState();
}

class _AnatomyLabScreenState extends State<AnatomyLabScreen> with SingleTickerProviderStateMixin {
  late LabTech _tech = widget.techId == null ? labTechs.first : labTechFor(widget.techId!);
  late AnatomyScene _scene = AnatomyScene(
    animId: widget.animId ?? (widget.techId == null ? Anim3DRegistry.specs.first.id : Anim3DRegistry.forExercise(widget.techId!, 0)),
  );
  bool _female = false;
  LabView _view = LabView.front;
  LabFocus _focus = LabFocus.all;
  bool _playing = false;
  bool _sound = false;
  double _speed = 1;
  double _t = 0;
  double _clock = 0;
  double _yaw = 0;
  double _spinZoom = 1;
  bool _dragging = false;
  final _zoom = TransformationController();
  final _synth = VoiceSynth();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _zoom.dispose();
    _synth.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    setState(() {
      _clock += dt;
      if (_view == LabView.spin && !_dragging) _yaw = (_yaw + dt * 0.6) % (math.pi * 2);
      if (_playing) {
        _t += dt * _speed;
        if (_t >= _tech.seconds) {
          _t %= _tech.seconds;
          if (_sound) unawaited(_synth.play(_tech.demo(_speed)));
        }
      }
    });
  }

  void _setTech(LabTech t) {
    unawaited(_synth.stop());
    setState(() {
      _tech = t;
      _t = 0;
      _playing = false;
      _focus = LabFocus.all;
      _scene = _scene.copyWith(animId: Anim3DRegistry.forExercise(t.academyId, 0));
    });
  }

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing && _sound) {
      final d = _tech.demo(_speed);
      final off = _t / _speed;
      unawaited(_synth.play(SynthDemo(d.label, math.max(0.3, d.seconds - off), (x) => d.midiAt(x + off), ampAt: d.ampAt == null ? null : (x) => d.ampAt!(x + off))));
    } else {
      unawaited(_synth.stop());
    }
  }

  void _setView(LabView v) {
    setState(() {
      _view = v;
      _yaw = v == LabView.back ? math.pi : 0;
      _scene = _scene.copyWith(camera: switch (v) {
        LabView.front => CameraAngle.front,
        LabView.side => CameraAngle.side,
        LabView.back => CameraAngle.back,
        LabView.spin => CameraAngle.orbit,
      });
    });
    _zoom.value = Matrix4.identity();
  }

  void _zoomBy(double f) {
    if (_view == LabView.back || _view == LabView.spin) {
      setState(() => _spinZoom = (_spinZoom * f).clamp(0.8, 2.2));
      return;
    }
    final s = (_zoom.value.getMaxScaleOnAxis() * f).clamp(1.0, 3.0);
    final size = context.size ?? const Size(360, 400);
    final c = Offset(size.width / 2, 200);
    _zoom.value = Matrix4.identity()
      ..translateByDouble(c.dx * (1 - s), c.dy * (1 - s), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  void _resetZoom() {
    _zoom.value = Matrix4.identity();
    setState(() => _spinZoom = 1);
  }

  void _showImage(String name, String label) => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: AppColors.bgSecondary,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(padding: const EdgeInsets.all(AppSpacing.md), child: Text(t(label), style: Theme.of(context).textTheme.titleSmall)),
          InteractiveViewer(maxScale: 4, child: Image.memory(anatomyImage(name), fit: BoxFit.contain, gaplessPlayback: true)),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Cerrar'))),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2);
    final model = _female ? AnatomyModel.female : AnatomyModel.male;
    final renderer = Anatomy3D.renderer;
    final glb = renderer != null && renderer.supports(model);
    final spec = Anim3DRegistry.spec(_scene.animId) ?? Anim3DRegistry.specs.first;
    final canPractice = widget.authService != null && widget.repositories != null && TechniqueAcademy.byId(_tech.academyId) != null;
    return AuroraScaffold(
      title: t('Laboratorio de la voz'),
      eyebrow: t('Versión demo'),
      accent: AppColors.blue,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Row(
            children: [
              const AccentTag(label: 'DEMO'),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  t('Versión demo · el modelo 3D llega pronto'),
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xEE141E44), Color(0xF70A1231)]),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: const Color(0xFF4F6295)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.sm, AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t('ANATOMÍA DE LA VOZ'), style: AppTypography.mono(size: 9, color: AppColors.blue, letterSpacing: 2)),
                            Text(t('Explorador corporal'), style: text.titleSmall),
                          ],
                        ),
                      ),
                      _Segmented(
                        options: [t('Hombre'), t('Mujer')],
                        selected: _female ? 1 : 0,
                        onSelect: (i) => setState(() {
                          _female = i == 1;
                          _scene = _scene.copyWith(model: _female ? AnatomyModel.female : AnatomyModel.male);
                        }),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 420,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: RadialGradient(center: Alignment(0, -0.15), radius: 0.9, colors: [Color(0x7728577A), Color(0x66172949), Color(0xFF060B24)], stops: [0, 0.62, 1]),
                          ),
                          child: glb
                              ? renderer.build(context, _scene, onSelect: (p) => setState(() => _scene = _scene.copyWith(selected: p)))
                              : _stage(),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: _Pill('♫ ${t(_tech.title)} · ${t(_tech.zone)}'),
                      ),
                      Positioned(
                        right: 10,
                        top: 12,
                        child: Column(
                          children: [
                            _StageButton(icon: Icons.arrow_upward, label: t('Ampliar'), onTap: () => _zoomBy(1.25)),
                            const SizedBox(height: 6),
                            _StageButton(icon: Icons.arrow_downward, label: t('Reducir'), onTap: () => _zoomBy(0.8)),
                            const SizedBox(height: 6),
                            _StageButton(icon: Icons.refresh, label: t('Restaurar'), onTap: _resetZoom),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 12,
                        bottom: 12,
                        right: 60,
                        child: _Pill(_caption, dim: true),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      for (final (v, l) in [(LabView.front, 'Frontal'), (LabView.side, 'Lateral'), (LabView.back, 'Posterior'), (LabView.spin, '360°')])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: _Tab(label: t(l), active: _view == v, onTap: () => _setView(v)),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(t('EXPLORAR ESTRUCTURAS'), style: section),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
                for (final f in LabFocus.values)
                  IntrinsicWidth(
                    child: _Tab(
                      label: t(f.chip),
                      active: _focus == f,
                      onTap: () => setState(() {
                        _focus = f;
                        if (f.parts.isNotEmpty) _scene = _scene.copyWith(selected: f.parts.first);
                        if (f.detail != null && (_view == LabView.back || _view == LabView.spin)) _view = LabView.front;
                      }),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(t(_focus.title), style: text.titleSmall)),
                    AccentTag(label: t(_focus.tag)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(t(_focus.desc), style: text.bodySmall),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      if (i == 1) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _showImage(_focus.images[i], _focus.labels[i]),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF090E29),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: const Color(0xFF4F6599)),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  height: 100,
                                  width: double.infinity,
                                  child: Image.memory(anatomyImage(_focus.images[i]), fit: BoxFit.cover, gaplessPlayback: true),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(t(_focus.labels[i]), style: text.bodySmall, maxLines: 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(t('Tocá una imagen para verla grande y ampliarla.'), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            accent: AppColors.violet,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t('TÉCNICA ANIMADA'), style: AppTypography.mono(size: 9, color: AppColors.violet, letterSpacing: 2)),
                          Text(t(_tech.title), style: text.titleLarge),
                        ],
                      ),
                    ),
                    DropdownButton<String>(
                      value: _tech.key,
                      dropdownColor: AppColors.bgSecondary,
                      underline: const SizedBox(),
                      items: [for (final x in labTechs) DropdownMenuItem(value: x.key, child: Text(t(x.title)))],
                      onChanged: (k) => k == null ? null : _setTech(labTechByKey(k)),
                    ),
                  ],
                ),
                Text(t(_tech.desc), style: text.bodySmall),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(height: 54, width: double.infinity, child: CustomPaint(painter: _WavePainter(_tech, _t / _tech.seconds))),
                Row(
                  children: [
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: AppColors.violet),
                      onPressed: _togglePlay,
                      icon: Icon(_playing ? Icons.stop : Icons.play_arrow_rounded, color: Colors.white),
                    ),
                    Expanded(
                      child: Slider(
                        value: (_t / _tech.seconds).clamp(0.0, 1.0),
                        onChanged: (v) => setState(() => _t = v * _tech.seconds),
                      ),
                    ),
                    Text('0:${_t.floor().toString().padLeft(2, '0')} / 0:${_tech.seconds.round().toString().padLeft(2, '0')}', style: AppTypography.mono(size: 11, color: AppColors.textSecondary)),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      label: Text(_sound ? t('Sonido: sí') : t('Sonido: no')),
                      selected: _sound,
                      onSelected: (v) {
                        setState(() => _sound = v);
                        if (!v) unawaited(_synth.stop());
                      },
                    ),
                    for (final s in const [0.5, 1.0, 1.5])
                      ChoiceChip(label: Text('${s.toString().replaceAll('.', ',').replaceAll(',0', '')}×'), selected: _speed == s, onSelected: (_) => setState(() => _speed = s)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A102B),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: const Color(0xFF485781)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(width: 120, height: 92, child: CustomPaint(painter: _GlottisPainter(_tech.glottis(_t)))),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t('Detalle anatómico'), style: text.titleSmall),
                            Text(
                              t('Esquema de la glotis (los pliegues vistos desde arriba). Es una demostración: no representa una medición de tu voz.'),
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Text(t('El sonido es un tono sintetizado de referencia, no una voz humana.'), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
              ],
            ),
          ),
          if (canPractice) ...[
            const SizedBox(height: AppSpacing.md),
            GradientButton(
              label: t('EMPEZAR EJERCICIO DE {x}', {'x': t(_tech.title).toUpperCase()}),
              icon: Icons.mic,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TechniqueScreen(
                    tech: TechniqueAcademy.byId(widget.techId != null && labTechFor(widget.techId!).key == _tech.key ? widget.techId! : _tech.academyId)!,
                    authService: widget.authService!,
                    repositories: widget.repositories!,
                  ),
                ),
              ),
            ),
          ],
          // Panel del modelo 3D: oculto en la demo hasta que haya modelo.
          if (glb) const SizedBox(height: AppSpacing.md),
          if (glb) Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(t('Modelos 3D definitivos (GLB)'), style: text.titleSmall),
              subtitle: Text(
                glb ? t('Modelos cargados') : t('Pendientes: la integración ya está preparada'),
                style: text.bodySmall,
              ),
              children: [
                Text(t('ANIMACIÓN ASOCIADA'), style: section),
                const SizedBox(height: 4),
                Text(t(spec.title), style: text.titleSmall),
                Text(t(spec.explanation), style: text.bodySmall),
                Text(
                  t('Estructuras: {p} · Cámara: {c} · {s} s', {
                    'p': spec.parts.map((p) => t(p.label)).join(', '),
                    'c': t(spec.camera.label),
                    's': (spec.durationMs / 1000).toStringAsFixed(0),
                  }),
                  style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(t('TRANSPARENCIA'), style: section),
                Slider(value: _scene.transparency, onChanged: (v) => setState(() => _scene = _scene.copyWith(transparency: v))),
                Text(t('ESTRUCTURAS DEL MODELO'), style: section),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in AnatomyPart.values)
                      FilterChip(
                        label: Text(t(p.label)),
                        selected: _scene.selected == p,
                        onSelected: (_) => setState(() => _scene = _scene.copyWith(selected: p)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(t('TODAS LAS ANIMACIONES ({n})', {'n': Anim3DRegistry.specs.length}), style: section),
                for (final s in Anim3DRegistry.specs)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    selected: s.id == _scene.animId,
                    title: Text(t(s.title)),
                    subtitle: Text(s.id, style: AppTypography.mono(size: 10, color: AppColors.textTertiary)),
                    onTap: () => setState(() => _scene = _scene.copyWith(animId: s.id)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Las ilustraciones anatómicas y sus efectos son material educativo: no son modelos 3D ni capturas del movimiento real de los órganos, y la app no mide tu diafragma, tu lengua ni tus pliegues con el micrófono. Las vistas posterior y 360° son esquemáticas.'),
            style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }

  String get _caption {
    final v = switch (_view) {
      LabView.front => 'Frontal',
      LabView.side => 'Lateral',
      LabView.back => 'Posterior · esquema',
      LabView.spin => '360° · esquema · deslizá para girar',
    };
    return '${t(v)} · ${_focus == LabFocus.all ? t('Cuerpo completo') : t(_focus.title)}';
  }

  /// Foco iluminado: el elegido o, en "Cuerpo", el de la tecnica.
  LabFocus get _glowFocus => _focus == LabFocus.all ? _tech.focus : _focus;

  Widget _stage() {
    if (_view == LabView.back || _view == LabView.spin) {
      return GestureDetector(
        onHorizontalDragStart: (_) => _dragging = true,
        onHorizontalDragUpdate: (d) => setState(() => _yaw = (_yaw - d.delta.dx * 0.012) % (math.pi * 2)),
        onHorizontalDragEnd: (_) => _dragging = false,
        child: CustomPaint(
          size: Size.infinite,
          painter: _SchematicBodyPainter(
            yaw: _yaw,
            female: _female,
            zoom: _spinZoom,
            breath: _tech.key == 'resp' ? _tech.motion(_t / _tech.seconds) : 0.23,
            movement: _tech.motion(_t / _tech.seconds),
            mouth: _tech.key == 'vocales' ? 0.11 + 0.045 * _tech.motion(_t / _tech.seconds) : (_tech.key == 'melisma' ? 0.11 : 0.06),
            skin: 1 - _scene.transparency * 0.7,
            glow: _glowFocus,
          ),
        ),
      );
    }
    final detail = _focus.detail;
    final name = detail ?? '${_female ? 'female' : 'male'}-${_view == LabView.side ? 'side' : 'front'}';
    return InteractiveViewer(
      transformationController: _zoom,
      minScale: 1,
      maxScale: 3,
      child: LayoutBuilder(
        builder: (context, box) {
          final img = _imageSizes[name]!;
          final fitted = applyBoxFit(BoxFit.contain, img, box.biggest).destination;
          final rect = Alignment.center.inscribe(fitted, Offset.zero & box.biggest);
          final spot = detail == null ? labHotspot(_female, _view, _glowFocus) : null;
          return Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: Opacity(
                  opacity: detail == null ? 1 - _scene.transparency * 0.5 : 1,
                  child: Image.memory(anatomyImage(name), fit: BoxFit.fill, gaplessPlayback: true),
                ),
              ),
              if (spot != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GlowPainter(rect: rect, spot: spot, focus: _glowFocus, pulse: _clock, breath: _tech.key == 'resp' && _playing ? _tech.motion(_t / _tech.seconds) : null),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static const _imageSizes = {
    'male-front': Size(439, 1024),
    'female-front': Size(347, 1024),
    'male-side': Size(331, 1024),
    'female-side': Size(333, 1024),
    'larynx': Size(280, 251),
    'folds': Size(370, 229),
    'tract': Size(487, 448),
  };
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.options, required this.selected, required this.onSelect});
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xAA060C2C), borderRadius: BorderRadius.circular(14)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++)
          GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: i == selected ? const LinearGradient(colors: [Color(0xFF9655E9), Color(0xFF5B4CC4)]) : null,
                boxShadow: i == selected ? const [BoxShadow(color: Color(0x66A263E7), blurRadius: 12)] : null,
              ),
              child: Text(options[i], style: AppTypography.mono(size: 11, color: Colors.white)),
            ),
          ),
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: AppMotion.fast,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: active ? null : const Color(0xFF222650),
        gradient: active ? const LinearGradient(colors: [Color(0xFF8B55E7), Color(0xFF554BC1)]) : null,
        border: Border.all(color: active ? const Color(0xFFB689FF) : const Color(0xFF4E578C)),
        boxShadow: active ? const [BoxShadow(color: Color(0x668059E4), blurRadius: 12)] : null,
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.mono(size: 11, color: Colors.white)),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.dim = false});
  final String text;
  final bool dim;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xDC111737),
      borderRadius: BorderRadius.circular(dim ? 12 : 30),
      border: Border.all(color: (dim ? const Color(0xFF6271A8) : const Color(0xFF8B6FB7)).withValues(alpha: 0.5)),
    ),
    child: Text(text, maxLines: 2, style: AppTypography.mono(size: 10.5, color: const Color(0xFFE7E9FF))),
  );
}

class _StageButton extends StatelessWidget {
  const _StageButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: const Color(0xCC13214D),
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0x886780BC))),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Zona iluminada sobre la ilustracion (late suave; respira en Respiracion).
class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.rect, required this.spot, required this.focus, required this.pulse, this.breath});
  final Rect rect;
  final LabHotspot spot;
  final LabFocus focus;
  final double pulse;
  final double? breath;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(rect.left + spot.center.dx * rect.width, rect.top + spot.center.dy * rect.height);
    final beat = (math.sin(pulse * 2 * math.pi / 1.55) + 1) / 2;
    final grow = breath != null ? 1 + 0.12 * breath! : 1 + 0.06 * beat;
    final color = switch (focus) {
      LabFocus.pulmones => const Color(0xFFFFE0F0),
      LabFocus.diafragma => const Color(0xFFFFB04E),
      LabFocus.boca => const Color(0xFF56DFF9),
      _ => const Color(0xFFDC6CF0),
    };
    final w = spot.w * rect.width * grow;
    final h = spot.h * rect.height * grow;
    final dy = focus == LabFocus.diafragma ? (breath ?? beat) * rect.height * 0.006 : 0.0;
    final r = Rect.fromCenter(center: c + Offset(0, dy), width: math.max(w, 26), height: math.max(h, 26));
    canvas.drawOval(r, Paint()
      ..color = color.withValues(alpha: 0.18 + 0.12 * beat)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    canvas.drawOval(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color.withValues(alpha: 0.6 + 0.4 * beat));
  }

  @override
  bool shouldRepaint(covariant _GlowPainter o) => true;
}

/// Trayectoria de la tecnica con el cursor.
class _WavePainter extends CustomPainter {
  _WavePainter(this.tech, this.p);
  final LabTech tech;
  final double p;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x2E819ACA)
      ..strokeWidth = 1;
    for (final y in [0.2, 0.5, 0.8]) {
      canvas.drawLine(Offset(0, size.height * y), Offset(size.width, size.height * y), grid);
    }
    Offset at(double x) => Offset(4 + x * (size.width - 8), size.height - 6 - tech.wave(x) * (size.height - 12));
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= 200; i++) {
      final o = at(i / 200);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB98BFA));
    final c = at(p.clamp(0.0, 1.0));
    canvas.drawCircle(c, 5, Paint()..color = const Color(0xFF79EAFA));
    canvas.drawCircle(c, 5, Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _WavePainter o) => o.p != p || o.tech != tech;
}

/// Esquema de la glotis vista desde arriba (0 cerrada - 1 abierta).
class _GlottisPainter extends CustomPainter {
  _GlottisPainter(this.open);
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.42, ry = size.height * 0.44;
    final oval = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(oval, Paint()..shader = const RadialGradient(colors: [Color(0xFF8D486C), Color(0xFF190D33)]).createShader(oval));
    canvas.drawOval(oval, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFFEBA6CA));
    final gap = 2 + open * rx * 0.32;
    final fill = Paint()..color = const Color(0xFFF2B4BB);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFFFE2D7);
    for (final s in [-1.0, 1.0]) {
      final top = Offset(c.dx + s * rx * 0.62, c.dy - ry * 0.72);
      final tip = Offset(c.dx + s * gap, c.dy + ry * 0.8);
      final p = Path()
        ..moveTo(top.dx, top.dy)
        ..quadraticBezierTo(c.dx + s * (gap + rx * 0.12), c.dy - ry * 0.1, tip.dx, tip.dy)
        ..quadraticBezierTo(c.dx + s * rx * 0.5, c.dy + ry * 0.45, top.dx, top.dy);
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
    }
  }

  @override
  bool shouldRepaint(covariant _GlottisPainter o) => o.open != open;
}

/// Figura ESQUEMATICA en 3D (elipsoides proyectados), para las vistas
/// posterior y 360°. Es una guia espacial, no anatomia real.
class _SchematicBodyPainter extends CustomPainter {
  _SchematicBodyPainter({
    required this.yaw,
    required this.female,
    required this.zoom,
    required this.breath,
    required this.movement,
    required this.mouth,
    required this.skin,
    required this.glow,
  });
  final double yaw;
  final bool female;
  final double zoom;
  final double breath;
  final double movement;
  final double mouth;
  final double skin;
  final LabFocus glow;

  late Size _s;

  ({Offset o, double z, double sz}) _p(double x, double y, double z) {
    final cy = math.cos(yaw), sy = math.sin(yaw);
    final xx = x * cy + z * sy, zz = z * cy - x * sy;
    final size = math.min(_s.width / 4.3, _s.height / 6.5) * 0.86 * zoom;
    final per = 5.1 / (5.1 - zz * 0.45);
    return (o: Offset(_s.width / 2 + xx * size * per, _s.height * 0.5 - y * size * per), z: zz, sz: size * per);
  }

  void _e(Canvas c, double x, double y, double z, double rx, double ry, double rz, int base, int edge, double alpha, [double extra = 0]) {
    final p = _p(x, y, z);
    final hor = math.sqrt(math.pow(rx * math.cos(yaw), 2) + math.pow(rz * math.sin(yaw), 2)) * p.sz;
    final ver = ry * p.sz;
    if (hor < 0.2 || ver < 0.2) return;
    final r = Rect.fromCenter(center: p.o, width: hor * 2, height: ver * 2);
    final a = alpha.clamp(0.0, 1.0);
    c.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          radius: 0.8,
          colors: [Color(base).withValues(alpha: a), Color(base).withValues(alpha: a), const Color(0xFF061222).withValues(alpha: a)],
          stops: const [0, 0.62, 1],
        ).createShader(r),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.65, 1.1 * zoom)
      ..color = Color(edge).withValues(alpha: a);
    c.drawOval(r, stroke);
    if (extra > 0) c.drawOval(r, stroke..maskFilter = MaskFilter.blur(BlurStyle.normal, extra));
  }

  void _tube(Canvas c, List<double> a, List<double> b, double w, int color, int edge, double alpha) {
    final p = _p(a[0], a[1], a[2]), q = _p(b[0], b[1], b[2]);
    final al = alpha.clamp(0.0, 1.0);
    c.drawLine(p.o, q.o, Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, w * p.sz * 1.4)
      ..color = Color(edge).withValues(alpha: al));
    c.drawLine(p.o, q.o, Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, w * p.sz)
      ..color = Color(color).withValues(alpha: al));
  }

  void _line(Canvas c, List<List<double>> pts, int color, double w, double alpha) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final p = _p(pts[i][0], pts[i][1], pts[i][2]).o;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    c.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = Color(color).withValues(alpha: alpha));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _s = size;
    final shoulder = female ? 0.59 : 0.69, hip = female ? 0.46 : 0.40;
    const headY = 2.47;
    final cy = math.cos(yaw);
    final lungs = 1 + 0.075 * breath;
    final dia = 0.10 * breath;
    final alpha = 0.82 * skin;

    // Piso.
    final floor = _p(0, -2.95, 0).o;
    canvas.drawOval(Rect.fromCenter(center: floor, width: 150 * zoom, height: 24 * zoom), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x7756B6EE)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));

    // Cadera y piernas.
    _e(canvas, 0, -0.03, 0, 0.49, 0.34, 0.29, 0xFF1A4567, 0xFF4FA4D1, alpha);
    for (final side in [-1.0, 1.0]) {
      final xl = side * 0.29;
      _e(canvas, xl, -1.02, 0, 0.20, 0.73, 0.20, 0xFF1C5374, 0xFF71C7EF, alpha);
      _e(canvas, xl, -2.07, 0.02, 0.16, 0.72, 0.15, 0xFF19516A, 0xFF72C7EB, alpha);
      _e(canvas, xl, -2.74, 0.17, 0.20, 0.11, 0.29, 0xFF17445E, 0xFF71C5DF, alpha);
    }
    // Torso y brazos.
    _e(canvas, 0, 0.57, 0, hip + 0.01, 0.74, 0.29, 0xFF205471, 0xFF89D4F2, alpha);
    _e(canvas, 0, 1.45, 0, shoulder, 0.69, 0.36, 0xFF25637A, 0xFF6BC8EE, alpha);
    for (final side in [-1.0, 1.0]) {
      _tube(canvas, [side * (shoulder - 0.08), 1.91, 0], [side * (shoulder + 0.12), 0.92, 0], 0.18, 0xFF225E78, 0xFF76C5E8, alpha);
      _tube(canvas, [side * (shoulder + 0.12), 0.92, 0], [side * (shoulder + 0.05), 0.06, 0.05], 0.135, 0xFF1A4B68, 0xFF72C7EB, alpha);
    }
    // Pulmones.
    final lungGlow = glow == LabFocus.pulmones ? 10.0 : 4.0;
    _e(canvas, -0.27 * lungs, 1.44, 0.30, 0.245 * lungs, 0.52 * lungs, 0.17, 0xFFA84883, 0xFFEDB3D3, 0.94, lungGlow);
    _e(canvas, 0.27 * lungs, 1.44, 0.30, 0.245 * lungs, 0.52 * lungs, 0.17, 0xFFA84883, 0xFFEDB3D3, 0.94, lungGlow);
    for (final x in [-0.27, 0.27]) {
      _line(canvas, [[x - 0.16, 1.25, 0.44], [x, 1.07, 0.47], [x + 0.14, 1.19, 0.44]], 0xFFF4ACC9, 1, 0.7);
    }
    // Diafragma.
    final dp = _p(0, 0.96 - dia, 0.41);
    canvas.drawArc(
      Rect.fromCenter(center: dp.o, width: 1.08 * dp.sz, height: 0.28 * dp.sz),
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (glow == LabFocus.diafragma ? 7 : 5) * zoom
        ..color = const Color(0xFFF7A64C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4),
    );
    // Traquea y bronquios.
    _tube(canvas, [0, 1.94, 0.43], [0, 1.27, 0.43], 0.068, 0xFF67DCE5, 0xFFC8FBFA, 0.95);
    for (var y = 1.33; y < 1.93; y += 0.095) {
      _line(canvas, [[-0.055, y, 0.50], [0.055, y, 0.50]], 0xFF72A9EC, 1, 0.7);
    }
    _tube(canvas, [0, 1.36, 0.42], [-0.21, 1.21, 0.42], 0.05, 0xFF5BB3CB, 0xFFB3F8FA, 0.77);
    _tube(canvas, [0, 1.36, 0.42], [0.21, 1.21, 0.42], 0.05, 0xFF5BB3CB, 0xFFB3F8FA, 0.77);
    // Costillas.
    for (var k = 0; k < 5; k++) {
      final yy = 1.75 - k * 0.18;
      _line(canvas, [
        for (var j = 0; j <= 14; j++)
          [(j / 14 * 2 - 1) * 0.56, yy - 0.14 * (1 - math.pow(j / 14 * 2 - 1, 2)), 0.38 + 0.11 * math.cos(math.pi * (j / 14 * 2 - 1) / 2)],
      ], 0xFF7AC7E6, 0.9, 0.35);
    }
    _line(canvas, [[-shoulder * 0.8, 1.96, 0.2], [0, 1.87, 0.41], [shoulder * 0.8, 1.96, 0.2]], 0xFF9FEAFF, 2, 0.7);
    // Cuello, laringe y cabeza.
    _e(canvas, 0, 2.08, 0, 0.19, 0.28, 0.21, 0xFF275E83, 0xFF9CEFFF, alpha + 0.16);
    _e(canvas, 0, 2.15, 0.30, 0.13, 0.16, 0.12, 0xFF8A39B3, 0xFFE58AFF, 0.92, 7);
    final lx = _p(0, 2.15, 0.38).o;
    final larGlow = glow == LabFocus.laringe || glow == LabFocus.folds;
    canvas.drawOval(
      Rect.fromCenter(center: lx, width: 14 * zoom * (1 + 0.15 * movement), height: 26 * zoom),
      Paint()
        ..color = const Color(0xFFEFBFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.solid, (larGlow ? 10 : 5) + movement * 6),
    );
    _e(canvas, 0, headY, 0.01, 0.355, 0.44, 0.30, female ? 0xFF436080 : 0xFF385B7A, 0xFF95D6ED, 0.89);
    _e(canvas, 0, 2.82, -0.12, female ? 0.39 : 0.365, 0.20, 0.34, female ? 0xFF242647 : 0xFF22243B, female ? 0xFF806FC8 : 0xFF647BAD, 0.96);
    if (female) {
      _e(canvas, -0.19, 2.41, -0.25, 0.22, 0.33, 0.13, 0xFF242647, 0xFF706BB3, 0.95);
      _e(canvas, 0.19, 2.41, -0.25, 0.22, 0.33, 0.13, 0xFF242647, 0xFF706BB3, 0.95);
    }
    if (cy > -0.25) {
      _e(canvas, 0, 2.47, 0.295, 0.065, 0.10, 0.09, 0xFF436E8B, 0xFF9BD1DF, 0.96);
      final pm = _p(0, 2.26, 0.302).o;
      canvas.drawOval(
        Rect.fromCenter(center: pm, width: 18 * zoom, height: math.max(4, (3 * zoom + mouth * 24) * 2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = glow == LabFocus.boca ? 3 : 2.1
          ..color = glow == LabFocus.boca ? const Color(0xFF56DFF9) : const Color(0xFFEB91C5),
      );
      for (final s in [-1.0, 1.0]) {
        canvas.drawCircle(_p(s * 0.13, 2.59, 0.285).o, 2.4 * zoom, Paint()..color = const Color(0xFFB3EFFF));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SchematicBodyPainter o) => true;
}

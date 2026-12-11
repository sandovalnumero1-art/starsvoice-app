import 'dart:ui' as ui;

import '../l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Filtros opcionales para la camara del celular. "Natural" es la imagen
/// tal cual sale de la camara; el resto se elige a gusto.
enum CameraFilter {
  natural('Natural', 0, [Color(0xFF3A4256), Color(0xFF8A94AC)]),
  luminoso('Luminoso', 0.22, [Color(0xFFFFF1D6), Color(0xFFF7C6D9)]),
  calido('Cálido', 0, [Color(0xFFFFB36B), Color(0xFFE0724C)]),
  vivido('Vívido', 0, [Color(0xFFFF5E8A), Color(0xFF5EEAD4)]),
  cine('Cine', 0, [Color(0xFF1F6F7A), Color(0xFFE39B5B)]),
  byn('B/N', 0, [Color(0xFF111111), Color(0xFFDDDDDD)]);

  const CameraFilter(this._label, this.soft, this.swatch);

  final String _label;
  String get label => t(_label);

  /// Correccion de color (null = colores originales).
  List<double>? get matrix => switch (this) {
    CameraFilter.luminoso => _luminoso,
    CameraFilter.calido => _calido,
    CameraFilter.vivido => _vivido,
    CameraFilter.cine => _cine,
    CameraFilter.byn => _byn,
    _ => null,
  };

  /// Opacidad de la capa suavemente desenfocada ("soft focus" de piel).
  final double soft;

  /// Colores del circulito de muestra.
  final List<Color> swatch;

  static const _key = 'camera_filter_v1';

  static Future<CameraFilter> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key);
      return CameraFilter.values.firstWhere((f) => f.name == name, orElse: () => CameraFilter.natural);
    } catch (_) {
      return CameraFilter.natural;
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, name);
    } catch (_) {}
  }

  /// Aplica el filtro (y el suavizado de piel elegido) a la imagen de la
  /// camara. [preview] se llama una o dos veces: la imagen y, si hace
  /// falta, su copia desenfocada.
  Widget apply(Widget Function() preview, {SkinSmoothing smoothing = SkinSmoothing.off}) {
    Widget image = preview();
    final m = matrix;
    if (m != null) image = ColorFiltered(colorFilter: ColorFilter.matrix(m), child: image);
    final skin = smoothing.filter;
    if (skin != null) image = _ShaderFiltered(filter: skin, child: image);
    // Sin el filtro de GPU (celulares sin Impeller) queda el desenfoque suave.
    final soft = skin == null && smoothing != SkinSmoothing.off ? smoothing.strength * 0.45 : this.soft;
    if (soft <= 0) return image;
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        ImageFiltered(
          imageFilter: ui.ImageFilter.compose(
            outer: ColorFilter.matrix(_softLayer(soft)),
            inner: ui.ImageFilter.blur(sigmaX: 2.8, sigmaY: 2.8, tileMode: TileMode.clamp),
          ),
          child: m == null ? preview() : ColorFiltered(colorFilter: ColorFilter.matrix(m), child: preview()),
        ),
      ],
    );
  }
}

/// Suavizado de piel (independiente del filtro de color). Usa un filtro de
/// GPU que promedia solo la piel y deja nitidos ojos, pelo y bordes.
enum SkinSmoothing {
  off('No', 0),
  suave('Suave', 0.45),
  media('Media', 0.7),
  alta('Alta', 1);

  const SkinSmoothing(this._label, this.strength);
  final String _label;
  String get label => t(_label);
  final double strength;

  static const _key = 'skin_smoothing_v1';
  static ui.FragmentProgram? _program;

  /// Carga el filtro de GPU una vez (si el celular lo soporta).
  static Future<void> loadShader() async {
    if (_program != null || !ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/skin_smooth.frag');
    } catch (_) {}
  }

  static final Map<SkinSmoothing, ui.ImageFilter> _filters = {};

  /// El filtro listo para aplicar, o null si no hay (apagado o sin GPU).
  ui.ImageFilter? get filter {
    final program = _program;
    if (program == null || strength <= 0) return null;
    return _filters.putIfAbsent(this, () {
      // 0-1 son el tamano de la imagen (lo completa el motor).
      final shader = program.fragmentShader()..setFloat(2, strength);
      return ui.ImageFilter.shader(shader);
    });
  }

  static Future<SkinSmoothing> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key);
      return SkinSmoothing.values.firstWhere((s) => s.name == name, orElse: () => SkinSmoothing.off);
    } catch (_) {
      return SkinSmoothing.off;
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, name);
    } catch (_) {}
  }
}

/// Como ImageFiltered, pero sin volver a asignar el MISMO filtro a la capa:
/// en esta version de Flutter comparar un filtro de shader consigo mismo
/// llama a una funcion nativa que no existe ('ImageFilter::equal') y rompe.
class _ShaderFiltered extends SingleChildRenderObjectWidget {
  const _ShaderFiltered({required this.filter, super.child});
  final ui.ImageFilter filter;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShaderFiltered(filter);

  @override
  void updateRenderObject(BuildContext context, _RenderShaderFiltered renderObject) => renderObject.filter = filter;
}

class _RenderShaderFiltered extends RenderProxyBox {
  _RenderShaderFiltered(this._filter);
  ui.ImageFilter _filter;

  set filter(ui.ImageFilter value) {
    if (identical(value, _filter)) return;
    _filter = value;
    markNeedsCompositedLayerUpdate();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({required covariant ImageFilterLayer? oldLayer}) {
    final layer = oldLayer ?? ImageFilterLayer(imageFilter: _filter);
    if (!identical(layer.imageFilter, _filter)) layer.imageFilter = _filter;
    return layer;
  }
}

List<double> _softLayer(double opacity) => [
  1.03, 0, 0, 0, 4, //
  0, 1.03, 0, 0, 4,
  0, 0, 1.03, 0, 4,
  0, 0, 0, opacity, 0,
];

/// Saturacion [s], contraste [c], ganancia por canal y levantamiento de
/// negros (0-255).
List<double> _grade(double s, double c, List<double> gain, List<double> lift) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final sat = [
    [lr * (1 - s) + s, lg * (1 - s), lb * (1 - s)],
    [lr * (1 - s), lg * (1 - s) + s, lb * (1 - s)],
    [lr * (1 - s), lg * (1 - s), lb * (1 - s) + s],
  ];
  final m = List<double>.filled(20, 0);
  for (var r = 0; r < 3; r++) {
    for (var k = 0; k < 3; k++) {
      m[r * 5 + k] = sat[r][k] * c * gain[r];
    }
    m[r * 5 + 4] = 128 * (1 - c) * gain[r] + lift[r];
  }
  m[18] = 1;
  return m;
}

final _luminoso = _grade(1.02, 0.94, [1.04, 1.02, 1.02], [14, 12, 12]);
final _calido = _grade(1.05, 1.03, [1.07, 1.0, 0.9], [4, 2, 0]);
final _vivido = _grade(1.3, 1.08, [1, 1, 1], [0, 0, 0]);
final _cine = _grade(0.88, 1.12, [1.05, 1.0, 1.04], [-4, 2, 8]);
final _byn = _grade(0, 1.15, [1, 1, 1], [0, 0, 0]);

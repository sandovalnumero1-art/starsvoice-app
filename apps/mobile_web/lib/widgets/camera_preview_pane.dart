import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:shared_preferences/shared_preferences.dart';

import 'camera_filters.dart';

/// Vista en vivo de la camara (frontal por defecto) para que el usuario
/// se vea cantando, como en una app de karaoke. Si no hay permiso o no
/// se encuentra una camara, muestra un fondo oscuro liso en su lugar --
/// el resto de la pantalla (ondas, carril de notas) sigue funcionando
/// igual, la camara es puramente cosmetica.
class CameraPreviewPane extends StatefulWidget {
  const CameraPreviewPane({
    super.key,
    this.cinematic = false,
    this.filter = CameraFilter.natural,
    this.smoothing = SkinSmoothing.off,
  });

  /// Modo para grabarse: la camara del celular a su maxima resolucion,
  /// con la imagen completa (todo el angulo del lente).
  final bool cinematic;

  /// Filtro elegido por el usuario (Natural = la imagen tal cual).
  final CameraFilter filter;

  /// Suavizado de piel elegido (aparte del filtro de color).
  final SkinSmoothing smoothing;

  @override
  State<CameraPreviewPane> createState() => CameraPreviewPaneState();
}

/// Publico (no prefijado con "_") para que la pantalla que lo usa pueda
/// llamar [flipCamera] via un GlobalKey&lt;CameraPreviewPaneState&gt;.
class CameraPreviewPaneState extends State<CameraPreviewPane> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setup();
  }

  Future<void> _setup() async {
    final status = await ph.Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) setState(() => _error = 'sin permiso');
      return;
    }
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _error = 'sin camara');
        return;
      }
      // Arranca con la ultima camara que se uso (frontal la primera vez).
      final saved = await _savedDirection();
      final index = _cameras.indexWhere((c) => c.lensDirection == saved);
      _cameraIndex = index == -1 ? 0 : index;
      await _open(_cameras[_cameraIndex]);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _open(CameraDescription description) async {
    final previous = _controller;
    final controller = CameraController(
      description,
      widget.cinematic ? ResolutionPreset.max : ResolutionPreset.medium,
      enableAudio: false,
    );
    await controller.initialize();
    if (widget.cinematic) {
      // El angulo mas abierto que permita la camara (algunas frontales
      // bajan de 1x).
      try {
        await controller.setZoomLevel(await controller.getMinZoomLevel());
      } catch (_) {}
    }
    await previous?.dispose();
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() => _controller = controller);
  }

  static const _directionKey = 'camera_direction_v1';

  Future<CameraLensDirection> _savedDirection() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_directionKey) == 'back' ? CameraLensDirection.back : CameraLensDirection.front;
    } catch (_) {
      return CameraLensDirection.front;
    }
  }

  /// Cambia entre la camara frontal y la trasera, y la recuerda.
  Future<void> flipCamera() async {
    if (_cameras.length < 2) return;
    final current = _cameras[_cameraIndex].lensDirection;
    final wanted = current == CameraLensDirection.front ? CameraLensDirection.back : CameraLensDirection.front;
    final index = _cameras.indexWhere((c) => c.lensDirection == wanted);
    _cameraIndex = index == -1 ? (_cameraIndex + 1) % _cameras.length : index;
    await _open(_cameras[_cameraIndex]);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _directionKey,
        _cameras[_cameraIndex].lensDirection == CameraLensDirection.back ? 'back' : 'front',
      );
    } catch (_) {}
  }

  /// Miniatura en vivo de la camara con [filter] (para elegir filtro).
  Widget filterThumbnail(CameraFilter filter) {
    final controller = _controller;
    final size = controller?.value.previewSize;
    if (controller == null || !controller.value.isInitialized || size == null) {
      return const ColoredBox(color: Color(0xFF0B0E18));
    }
    Widget preview() => FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: size.height, height: size.width, child: CameraPreview(controller)),
    );
    return ClipRect(child: filter.apply(preview, smoothing: widget.smoothing));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _open(controller.description);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return ColoredBox(
        color: widget.cinematic ? Colors.transparent : const Color(0xFF0B0E18),
        child: _error == null || widget.cinematic
            ? null
            : Center(child: Icon(Icons.videocam_off_outlined, color: Colors.white.withValues(alpha: 0.2), size: 40)),
      );
    }
    final size = controller.value.previewSize;
    if (size == null) return const ColoredBox(color: Color(0xFF0B0E18));

    // Ojo: antes esto iba dentro de un OverflowBox sin limites, y el
    // FittedBox dibujaba la imagen a su tamaño en pixeles (1080x1440) como
    // si fueran puntos de pantalla: quedaba ~2,7 veces ampliada y recortada
    // al centro (la cara "muy cerca" y borrosa). Ahora se escala al espacio
    // real que ocupa.
    Widget preview() => SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(width: size.height, height: size.width, child: CameraPreview(controller)),
      ),
    );

    if (!widget.cinematic) return ClipRect(child: preview());

    // La camara del telefono tal cual: colores naturales, maxima
    // resolucion, sin filtros. La imagen completa (todo el angulo de la
    // camara, sin recortar los costados) de borde a borde desde arriba;
    // solo el borde de abajo se funde detras del panel de notas.
    return Align(
      alignment: Alignment.topCenter,
      child: AspectRatio(
        aspectRatio: size.height / size.width,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black, Colors.black, Colors.transparent],
            stops: [0, 0.86, 1],
          ).createShader(bounds),
          child: ClipRect(child: widget.filter.apply(preview, smoothing: widget.smoothing)),
        ),
      ),
    );
  }
}

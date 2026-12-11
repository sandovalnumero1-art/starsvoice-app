import 'dart:io';
import '../l10n/l10n.dart';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/karl_package.dart';
import '../services/local_song_store.dart';
import 'song_detail_screen.dart';
import 'song_performance_screen.dart';

class SongListScreen extends StatefulWidget {
  const SongListScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<SongListScreen> createState() => _SongListScreenState();
}

class _SongListScreenState extends State<SongListScreen> {
  late Future<List<Song>> _future = _load();
  bool _importing = false;

  /// Canciones del servidor + las libres que trae la app + las importadas.
  Future<List<Song>> _load() async {
    var remote = <Song>[];
    try {
      remote = await widget.repositories.song.fetchAll();
    } catch (_) {}
    final titles = remote.map((s) => s.title.toLowerCase()).toSet();
    return [
      ...remote,
      ...LocalSongStore.bundled().where((s) => !titles.contains(s.title.toLowerCase())),
      ...await LocalSongStore.imported(),
    ];
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  // La opcion "Agregar cancion" se quito de la pantalla; el importador
  // queda por si vuelve.
  // ignore: unused_element
  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final FilePickerResult? picked;
      try {
        picked = await FilePicker.pickFiles(type: FileType.any, withData: true);
      } on MissingPluginException {
        // La version instalada es anterior al importador (llego por OTA).
        _snack(t('Para agregar canciones instalá la versión 1.0.8 de StarsVoice.'));
        return;
      }
      final file = picked?.files.single;
      if (file == null) return;
      // Algunos selectores de Android no devuelven la extension: se saca del nombre.
      final extension = ((file.extension?.isNotEmpty ?? false) ? file.extension! : file.name.split('.').last)
          .toLowerCase();
      // Al descargar, Android a veces le agrega .zip al .karl ("cancion.karl.zip").
      if (!['mid', 'midi', 'kar', 'karl', 'zip'].contains(extension)) {
        _snack(t('Elegí un archivo MIDI (.mid), karaoke (.kar) o un paquete karaoke (.karl). Recibí: "{name}".', {'name': file.name}));
        return;
      }
      // Si el selector no trae los bytes, se lee el archivo desde su ruta.
      final bytes = file.bytes ?? (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) {
        _snack(t('No se pudo leer el archivo.'));
        return;
      }
      // Un .karl es un zip (empieza con "PK"): se reconoce por el contenido.
      if (extension == 'karl' || extension == 'zip' || (bytes.length > 2 && bytes[0] == 0x50 && bytes[1] == 0x4b)) {
        // Paquete karaoke: pista instrumental + letra palabra por palabra.
        final (String, KaraokeSong) karl;
        try {
          karl = await KarlPackage.import(bytes);
        } on KarlImportException catch (e) {
          _snack(e.message);
          return;
        } catch (e) {
          _snack(t('No se pudo importar el karaoke: {error}', {'error': e}));
          return;
        }
        if (!mounted) return;
        final baseName = file.name.replaceAll(RegExp(r'(\.karl)?(\.zip)?$', caseSensitive: false), '');
        final title = await _askTitle(karl.$1.isNotEmpty ? karl.$1 : baseName);
        if (title == null) return;
        await LocalSongStore.saveKaraoke(title: title, karaoke: karl.$2);
        setState(() => _future = _load());
        _snack(t('Karaoke agregado ({n} frases con letra).', {'n': karl.$2.lines.length}));
        return;
      }
      final MidiImportResult result;
      try {
        result = MidiSongImporter.parse(bytes);
      } on MidiImportException catch (e) {
        _snack(e.message);
        return;
      }
      if (!mounted) return;
      final baseName = file.name.replaceAll(RegExp(r'\.(mid|midi|kar)$', caseSensitive: false), '');
      final title = await _askTitle(result.title?.isNotEmpty == true ? result.title! : baseName);
      if (title == null) return;
      await LocalSongStore.saveImported(title: title, artist: 'Importada por vos', notes: result.notes);
      setState(() => _future = _load());
      _snack(t('Canción agregada ({n} notas).', {'n': result.notes.length}));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<String?> _askTitle(String initial) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardElevated,
        title: Text(t('Nombre de la canción')),
        content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.sentences),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Cancelar'))),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              Navigator.of(context).pop(text.isEmpty ? initial : text);
            },
            child: Text(t('Guardar')),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(Song song) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardElevated,
        title: Text(t('¿Quitar canción?')),
        content: Text(t('Se va a quitar "{title}" de tu lista.', {'title': song.title})),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(t('Cancelar'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(t('Quitar'))),
        ],
      ),
    );
    if (ok != true) return;
    await LocalSongStore.delete(song.id);
    setState(() => _future = _load());
  }

  void _openSong(Song song) {
    final karaoke = KaraokeSong.of(song);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => karaoke != null
            ? KaraokeScreen(song: song, karaoke: karaoke)
            : SongDetailScreen(song: song, authService: widget.authService, repositories: widget.repositories),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: t('Cantar'),
      eyebrow: t('STARSVOICE · Canciones'),
      showBack: false,
      accent: AppColors.pink,
      body: FutureBuilder<List<Song>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final songs = snapshot.data!;
          final featured = songs.isEmpty ? null : songs[DateTime.now().day % songs.length];
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl),
            children: [
              if (featured != null)
                FadeSlideIn(
                  child: _FeaturedSong(song: featured, onTap: () => _openSong(featured)),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                t('TODAS LAS CANCIONES · {n}', {'n': songs.length}),
                style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < songs.length; i++) ...[
                FadeSlideIn(
                  delay: Duration(milliseconds: 90 + 40 * i),
                  child: _SongRow(
                    song: songs[i],
                    onTap: () => _openSong(songs[i]),
                    onDelete: LocalSongStore.isImported(songs[i]) ? () => _delete(songs[i]) : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
      ),
    );
  }
}

const _coverPalettes = [
  [AppColors.violet, AppColors.blue],
  [AppColors.blue, AppColors.aqua],
  [Color(0xFFFF8FCB), AppColors.violet],
  [AppColors.aqua, Color(0xFF3B82F6)],
  [Color(0xFFFFB36B), Color(0xFFFF6FA8)],
  [AppColors.violetDeep, Color(0xFFFF8FCB)],
];

List<Color> _paletteFor(Song song) =>
    _coverPalettes[song.title.codeUnits.fold(0, (a, b) => a + b) % _coverPalettes.length];

String _duration(Song song) =>
    '${song.durationSeconds ~/ 60}:${(song.durationSeconds % 60).toString().padLeft(2, '0')}';

List<int> _melodyOf(Song song) {
  final notes = song.lyricsAndMelody?['notes'];
  if (notes is! List) return const [];
  return [for (final n in notes.take(18)) (n as Map)['midi'] as int];
}

/// Portada: un cuadrado con el degradado de la cancion y una nota.
class _Cover extends StatelessWidget {
  const _Cover({required this.song, this.size = 52});
  final Song song;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(song);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: palette),
        boxShadow: [BoxShadow(color: palette.first.withValues(alpha: 0.4), blurRadius: size * 0.3)],
      ),
      child: Icon(
        LocalSongStore.isImported(song) ? Icons.library_music : Icons.music_note,
        size: size * 0.42,
        color: const Color(0xFF06101A),
      ),
    );
  }
}

/// Cancion destacada del dia: portada grande, datos y la forma de la melodia.
class _FeaturedSong extends StatelessWidget {
  const _FeaturedSong({required this.song, required this.onTap});
  final Song song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(song);
    return PremiumCard(
      accent: palette.first,
      elevated: true,
      halo: true,
      sheen: true,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Cover(song: song, size: 76),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('DESTACADA DE HOY'),
                      style: AppTypography.mono(size: 9.5, color: AppColors.aqua, letterSpacing: 2.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      song.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.serifItalic(size: 24, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text('${song.artist} · ${_duration(song)}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: _Melody(notes: _melodyOf(song), colors: palette),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: AppColors.gradientPrimary,
                  boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.45), blurRadius: 16)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.mic, size: 16, color: Color(0xFF06101A)),
                    const SizedBox(width: 6),
                    Text(
                      t('CANTAR'),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: const Color(0xFF06101A),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({required this.song, required this.onTap, this.onDelete});
  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(song);
    return PremiumCard(
      accent: palette.first,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        children: [
          _Cover(song: song),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (var d = 1; d <= 5; d++)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.only(right: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d <= song.difficulty ? palette.last : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${song.artist} · ${_duration(song)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 56,
            height: 28,
            child: _Melody(notes: _melodyOf(song), colors: palette),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: t('Quitar'),
              onPressed: onDelete,
              icon: Icon(Icons.close, size: 18, color: Theme.of(context).colorScheme.outline),
            ),
        ],
      ),
    );
  }
}

/// Forma de la melodia (primeras notas), con una luz que la va "tocando".
class _Melody extends StatefulWidget {
  const _Melody({required this.notes, required this.colors});
  final List<int> notes;
  final List<Color> colors;

  @override
  State<_Melody> createState() => _MelodyState();
}

class _MelodyState extends State<_Melody> with DecorLoopHost {
  // Cada cancion arranca en otro punto para que no se muevan todas juntas.
  late final _loop = decorLoop(
    const Duration(milliseconds: 3600),
    fps: 30,
    phase: (widget.notes.fold(0, (a, b) => a + b) % 97) / 97,
  );

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _MelodyPainter(widget.notes, widget.colors, _loop)));
}

class _MelodyPainter extends CustomPainter {
  _MelodyPainter(this.notes, this.colors, this.playhead) : super(repaint: playhead);
  final List<int> notes;
  final List<Color> colors;
  final DecorLoop playhead;

  @override
  void paint(Canvas canvas, Size size) {
    if (notes.length < 2) return;
    final lo = notes.reduce(math.min);
    final hi = notes.reduce(math.max);
    final span = math.max(4, hi - lo);
    Offset at(int i) => Offset(
      3 + i / (notes.length - 1) * (size.width - 6),
      size.height - 3 - (notes[i] - lo + (span - (hi - lo)) / 2) / span * (size.height - 6),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < notes.length; i++) {
      final p = at(i - 1);
      final q = at(i);
      final mid = Offset((p.dx + q.dx) / 2, (p.dy + q.dy) / 2);
      path.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
    }
    path.lineTo(at(notes.length - 1).dx, at(notes.length - 1).dy);
    final rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [for (final c in colors) c.withValues(alpha: 0.2)]).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: colors).createShader(rect),
    );

    // La luz que recorre la melodia, con estela.
    final metric = path.computeMetrics().firstOrNull;
    if (metric == null) return;
    final v = playhead.value;
    final along = metric.length * v;
    final fade = math.sin(math.pi * v);
    final color = Color.lerp(colors.first, colors.last, v)!;
    canvas.drawPath(
      metric.extractPath(math.max(0, along - metric.length * 0.22), along),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(color, Colors.white, 0.5)!.withValues(alpha: 0.85 * fade),
    );
    final dot = metric.getTangentForOffset(along)?.position;
    if (dot == null) return;
    canvas.drawCircle(dot, 9, Paint()..color = color.withValues(alpha: 0.22 * fade));
    canvas.drawCircle(dot, 4.5, Paint()..color = color.withValues(alpha: 0.55 * fade));
    canvas.drawCircle(dot, 2.4, Paint()..color = Colors.white.withValues(alpha: fade));
  }

  @override
  bool shouldRepaint(covariant _MelodyPainter oldDelegate) => oldDelegate.notes != notes;
}

/// Tarjeta para cargar un MIDI, karaoke (.kar) o paquete con pista (.karl).
// ignore: unused_element
class _ImportCard extends StatelessWidget {
  const _ImportCard({required this.importing, required this.onTap});
  final bool importing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      accent: AppColors.pink,
      elevated: true,
      halo: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: importing ? null : onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: AppColors.gradientPrimary,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            alignment: Alignment.center,
            child: importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF06101A)),
                  )
                : const Icon(Icons.upload_file, size: 20, color: Color(0xFF06101A)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('Agregar canción'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  t('Cargá un MIDI, un karaoke (.kar) o un paquete con pista (.karl)'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:convert';
import '../l10n/l10n.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_models/core_models.dart';
import 'package:path_provider/path_provider.dart';

/// Una palabra de la letra con su tiempo (segundos de cancion).
class KaraokeWord {
  const KaraokeWord(this.text, this.start, this.end);
  final String text;
  final double start;
  final double end;
}

class KaraokeLine {
  const KaraokeLine(this.start, this.end, this.words);
  final double start;
  final double end;
  final List<KaraokeWord> words;
}

/// Una nota de la melodia de la voz original (si el paquete la trae).
class KaraokeNote {
  const KaraokeNote(this.midi, this.start, this.end);
  final int midi;
  final double start;
  final double end;
}

/// Cancion karaoke: pista instrumental + letra sincronizada palabra por
/// palabra + (si el paquete la trae) la melodia en notas para cantar encima.
class KaraokeSong {
  const KaraokeSong({
    required this.audioPath,
    required this.durationSec,
    required this.lines,
    this.notes = const [],
    this.shareable = true,
  });

  factory KaraokeSong.fromJson(Map<dynamic, dynamic> json) => KaraokeSong(
    audioPath: json['audio'] as String,
    durationSec: (json['duration'] as num).toDouble(),
    // Los importados antes de leer los derechos se tratan como de uso personal.
    shareable: json['shareable'] as bool? ?? false,
    notes: [
      for (final n in (json['notes'] as List?) ?? const [])
        KaraokeNote((n as Map)['midi'] as int, (n['start'] as num).toDouble(), (n['end'] as num).toDouble()),
    ],
    lines: [
      for (final line in json['lines'] as List)
        KaraokeLine(((line as Map)['start'] as num).toDouble(), (line['end'] as num).toDouble(), [
          for (final w in line['words'] as List)
            KaraokeWord((w as Map)['text'] as String, (w['start'] as num).toDouble(), (w['end'] as num).toDouble()),
        ]),
    ],
  );

  final String audioPath;
  final double durationSec;
  final List<KaraokeLine> lines;

  /// Melodia de la voz original (vacia si el paquete no la trae).
  final List<KaraokeNote> notes;

  /// false = obra de terceros de uso personal: se practica, pero los videos
  /// no llevan la pista (regla del formato .karl).
  final bool shareable;

  Map<String, dynamic> toJson() => {
    'audio': audioPath,
    'duration': durationSec,
    'shareable': shareable,
    'notes': [
      for (final n in notes) {'midi': n.midi, 'start': n.start, 'end': n.end},
    ],
    'lines': [
      for (final line in lines)
        {
          'start': line.start,
          'end': line.end,
          'words': [
            for (final w in line.words) {'text': w.text, 'start': w.start, 'end': w.end},
          ],
        },
    ],
  };

  /// La parte karaoke de una cancion guardada (null si es de notas).
  static KaraokeSong? of(Song song) {
    final data = song.lyricsAndMelody?['karaoke'];
    if (data is! Map) return null;
    try {
      return KaraokeSong.fromJson(data);
    } catch (_) {
      return null;
    }
  }
}

class KarlImportException implements Exception {
  const KarlImportException(this.message);
  final String message;
}

/// Paquete .karl: un zip con manifest.json, lyrics.json (letra con tiempos
/// por palabra) y la pista instrumental en mp3.
class KarlPackage {
  /// Lee el paquete y copia la pista al celular. Devuelve el titulo y la cancion.
  static Future<(String, KaraokeSong)> import(Uint8List bytes) async {
    final Map<String, Uint8List> files;
    try {
      files = unzip(bytes);
    } catch (_) {
      throw KarlImportException(t('El archivo .karl esta dañado o no es un paquete karaoke.'));
    }
    final manifestBytes = files['manifest.json'];
    if (manifestBytes == null) throw KarlImportException(t('Al paquete le falta el manifest.json.'));
    final manifest = jsonDecode(utf8.decode(manifestBytes)) as Map;
    final audioName = ((manifest['audio'] as Map?)?['instrumental'] as String?) ?? 'instrumental.mp3';
    final audio = files[audioName];
    if (audio == null) throw KarlImportException(t('El paquete no trae la pista instrumental.'));
    final lyricsBytes = files[(manifest['lyrics'] as String?) ?? 'lyrics.json'];
    if (lyricsBytes == null) throw KarlImportException(t('El paquete no trae la letra (lyrics.json).'));
    final lyrics = jsonDecode(utf8.decode(lyricsBytes)) as Map;
    final lines = [
      for (final line in lyrics['lines'] as List)
        if (((line as Map)['words'] as List?)?.isNotEmpty ?? false)
          KaraokeLine((line['start'] as num).toDouble(), (line['end'] as num).toDouble(), [
            for (final w in line['words'] as List)
              KaraokeWord(
                ((w as Map)['text'] as String).trim(),
                (w['start'] as num).toDouble(),
                (w['end'] as num).toDouble(),
              ),
          ]),
    ];
    if (lines.isEmpty) throw KarlImportException(t('La letra del paquete esta vacia.'));

    // Melodia (opcional, desde ConvertVIDIOS 0.3): las notas para cantar encima.
    final notes = <KaraokeNote>[];
    final melodyBytes = files[(manifest['melody'] as String?) ?? 'melody.json'];
    if (melodyBytes != null) {
      try {
        for (final n in ((jsonDecode(utf8.decode(melodyBytes)) as Map)['notes'] as List)) {
          final midi = ((n as Map)['midi'] as num).round();
          final start = (n['start'] as num).toDouble();
          final end = (n['end'] as num).toDouble();
          if (midi >= 24 && midi <= 108 && end > start) notes.add(KaraokeNote(midi, start, end));
        }
      } catch (_) {
        notes.clear();
      }
    }
    final shareable = (manifest['rights'] as Map?)?['shareable'] as bool? ?? false;

    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/karaoke');
    await dir.create(recursive: true);
    final file = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}.mp3');
    await file.writeAsBytes(audio, flush: true);

    final duration = (manifest['durationSec'] as num?)?.toDouble() ?? lines.last.end + 5;
    final title = ((manifest['title'] as String?) ?? '').replaceAll(
      RegExp(r'\s*\((Official|Oficial)[^)]*\)', caseSensitive: false),
      '',
    );
    return (
      title.trim(),
      KaraokeSong(audioPath: file.path, durationSec: duration, lines: lines, notes: notes, shareable: shareable),
    );
  }

  /// Zip minimo (guardado o deflate), leido desde el directorio central.
  static Map<String, Uint8List> unzip(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    var end = bytes.length - 22;
    while (end >= 0 && data.getUint32(end, Endian.little) != 0x06054b50) {
      end--;
    }
    if (end < 0) throw const FormatException('no es zip');
    final count = data.getUint16(end + 10, Endian.little);
    var p = data.getUint32(end + 16, Endian.little);
    final files = <String, Uint8List>{};
    for (var i = 0; i < count; i++) {
      if (data.getUint32(p, Endian.little) != 0x02014b50) break;
      final method = data.getUint16(p + 10, Endian.little);
      final size = data.getUint32(p + 20, Endian.little);
      final nameLength = data.getUint16(p + 28, Endian.little);
      final extraLength = data.getUint16(p + 30, Endian.little);
      final commentLength = data.getUint16(p + 32, Endian.little);
      final local = data.getUint32(p + 42, Endian.little);
      final name = utf8.decode(bytes.sublist(p + 46, p + 46 + nameLength));
      p += 46 + nameLength + extraLength + commentLength;
      final start = local + 30 + data.getUint16(local + 26, Endian.little) + data.getUint16(local + 28, Endian.little);
      final raw = Uint8List.sublistView(bytes, start, start + size);
      if (method == 0) {
        files[name] = Uint8List.fromList(raw);
      } else if (method == 8) {
        files[name] = Uint8List.fromList(ZLibDecoder(raw: true).convert(raw));
      }
    }
    return files;
  }
}

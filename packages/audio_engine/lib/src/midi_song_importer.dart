import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'song_timeline.dart';

/// Resultado de importar un archivo MIDI / karaoke (.kar).
class MidiImportResult {
  const MidiImportResult({required this.notes, this.title});

  /// Melodia a cantar (monofonica), con su letra y su momento exacto.
  final List<SongNote> notes;

  /// Titulo si el archivo lo trae (@T de los .kar o nombre de la pista).
  final String? title;
}

class MidiImportException implements Exception {
  const MidiImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

class _RawNote {
  _RawNote(this.track, this.channel, this.key, this.startTick);
  final int track;
  final int channel;
  final int key;
  final int startTick;
  int endTick = -1;
  double start = 0;
  double end = 0;
}

class _TextEvent {
  _TextEvent(this.tick, this.text, this.isLyric);
  final int tick;
  final String text;
  final bool isLyric;
  double time = 0;
}

/// Lee un MIDI estandar (tipo 0 o 1, tambien karaoke .kar) y extrae la
/// melodia que se canta con su letra:
/// - si el archivo trae letra, elige la pista cuyas notas coinciden con
///   los momentos de las silabas;
/// - si no, la pista mas "vocal" (rango de voz, una nota a la vez);
/// - la deja monofonica (una nota por vez) y le asigna cada silaba.
class MidiSongImporter {
  static MidiImportResult parse(Uint8List bytes) {
    final reader = _Reader(bytes);
    if (reader.ascii(4) != 'MThd') throw const MidiImportException('No es un archivo MIDI.');
    final headerLength = reader.u32();
    reader.u16(); // formato
    final trackCount = reader.u16();
    final division = reader.u16();
    reader.skip(headerLength - 6);

    final notes = <_RawNote>[];
    final texts = <_TextEvent>[];
    final tempos = <(int, int)>[]; // (tick, microsegundos por negra)
    String? trackName;

    for (var track = 0; track < trackCount && !reader.done; track++) {
      final id = reader.ascii(4);
      final length = reader.u32();
      if (id != 'MTrk') {
        reader.skip(length);
        continue;
      }
      final end = reader.pos + length;
      var tick = 0;
      var status = 0;
      final open = <int, List<_RawNote>>{};
      while (reader.pos < end) {
        tick += reader.varLen();
        var byte = reader.u8();
        if (byte < 0x80) {
          // Running status: se repite el ultimo status.
          reader.pos--;
          byte = status;
        } else if (byte < 0xF0) {
          status = byte;
        }
        final type = byte & 0xF0;
        final channel = byte & 0x0F;
        if (byte == 0xFF) {
          final meta = reader.u8();
          final len = reader.varLen();
          final data = reader.bytes(len);
          if (meta == 0x51 && len == 3) {
            tempos.add((tick, (data[0] << 16) | (data[1] << 8) | data[2]));
          } else if (meta == 0x05 || meta == 0x01) {
            texts.add(_TextEvent(tick, latin1.decode(data, allowInvalid: true), meta == 0x05));
          } else if (meta == 0x03 && track == 0 && trackName == null) {
            trackName = latin1.decode(data, allowInvalid: true).trim();
          }
        } else if (byte == 0xF0 || byte == 0xF7) {
          reader.skip(reader.varLen());
        } else if (type == 0x90 || type == 0x80) {
          final key = reader.u8();
          final velocity = reader.u8();
          final id = (channel << 8) | key;
          if (type == 0x90 && velocity > 0) {
            (open[id] ??= []).add(_RawNote(track, channel, key, tick));
          } else {
            final stack = open[id];
            if (stack != null && stack.isNotEmpty) {
              final note = stack.removeAt(0)..endTick = tick;
              notes.add(note);
            }
          }
        } else if (type == 0xA0 || type == 0xB0 || type == 0xE0) {
          reader.skip(2);
        } else if (type == 0xC0 || type == 0xD0) {
          reader.skip(1);
        } else {
          break; // evento desconocido: se corta esta pista
        }
      }
      reader.pos = end;
    }

    // Ticks -> segundos con el mapa de tempo.
    tempos.sort((a, b) => a.$1.compareTo(b.$1));
    double seconds(int tick) {
      if (division & 0x8000 != 0) {
        final fps = 256 - (division >> 8);
        final perFrame = division & 0xFF;
        return tick / (fps * perFrame);
      }
      var time = 0.0;
      var lastTick = 0;
      var tempo = 500000;
      for (final (t, value) in tempos) {
        if (t >= tick) break;
        time += (t - lastTick) * tempo / 1e6 / division;
        lastTick = t;
        tempo = value;
      }
      return time + (tick - lastTick) * tempo / 1e6 / division;
    }

    for (final note in notes) {
      note.start = seconds(note.startTick);
      note.end = seconds(note.endTick);
    }
    for (final text in texts) {
      text.time = seconds(text.tick);
    }

    // Letra: los .kar usan eventos de texto (los que empiezan con @ son
    // datos: @T titulo, @L idioma...). Si hay eventos "lyric", se usan esos.
    String? title;
    for (final text in texts) {
      if (text.text.startsWith('@T') && title == null) title = text.text.substring(2).trim();
    }
    final hasLyricEvents = texts.any((t) => t.isLyric && _clean(t.text).isNotEmpty);
    final lyrics = [
      for (final t in texts)
        if ((hasLyricEvents ? t.isLyric : !t.text.startsWith('@')) && _clean(t.text).isNotEmpty) t,
    ]..sort((a, b) => a.time.compareTo(b.time));

    // Elegir la pista de la voz.
    final groups = <int, List<_RawNote>>{};
    for (final note in notes) {
      if (note.channel == 9) continue; // bateria
      (groups[(note.track << 4) | note.channel] ??= []).add(note);
    }
    if (groups.isEmpty) throw const MidiImportException('El archivo no tiene notas.');

    double score(List<_RawNote> group) {
      if (lyrics.isNotEmpty) {
        final onsets = group.map((n) => n.start).toList()..sort();
        var matched = 0;
        for (final lyric in lyrics) {
          if (_nearest(onsets, lyric.time) <= 0.09) matched++;
        }
        return matched / lyrics.length + group.length * 1e-6;
      }
      final vocal = group.where((n) => n.key >= 48 && n.key <= 84).length / group.length;
      group.sort((a, b) => a.start.compareTo(b.start));
      var overlaps = 0;
      for (var i = 1; i < group.length; i++) {
        if (group[i].start < group[i - 1].end - 0.03) overlaps++;
      }
      final mono = 1 - overlaps / group.length;
      return vocal * 0.5 + mono * 0.5 + math.min(group.length, 200) / 2000;
    }

    final melody = groups.values.reduce((a, b) => score(a) >= score(b) ? a : b)
      ..sort((a, b) => a.start != b.start ? a.start.compareTo(b.start) : b.key.compareTo(a.key));

    // Monofonica: si dos notas se pisan, la de arriba manda (la melodia
    // suele ser la voz mas aguda) y la anterior se corta.
    final mono = <_RawNote>[];
    for (final note in melody) {
      if (mono.isNotEmpty && (note.start - mono.last.start).abs() < 0.01) continue;
      if (mono.isNotEmpty && mono.last.end > note.start) mono.last.end = note.start;
      mono.add(note);
    }
    final clean = mono.where((n) => n.end - n.start >= 0.06).toList();
    if (clean.length < 4) throw const MidiImportException('No se encontro una melodia para cantar.');

    // Asignar cada silaba a la nota que empieza con ella.
    final used = List<bool>.filled(lyrics.length, false);
    var searchFrom = 0;
    final origin = clean.first.start;
    final result = <SongNote>[];
    for (final note in clean.take(3000)) {
      var text = '';
      for (var i = searchFrom; i < lyrics.length; i++) {
        final dt = lyrics[i].time - note.start;
        if (dt > 0.09) break;
        if (!used[i] && dt.abs() <= 0.09) {
          text = _clean(lyrics[i].text);
          used[i] = true;
          searchFrom = i + 1;
          break;
        }
      }
      result.add(
        SongNote(
          text: text.isEmpty ? '·' : text,
          midiNote: note.key,
          startMs: ((note.start - origin) * 1000).round(),
          durationMs: math.max(60, ((note.end - note.start) * 1000).round()),
        ),
      );
    }
    return MidiImportResult(notes: result, title: title ?? (trackName?.isEmpty ?? true ? null : trackName));
  }

  static String _clean(String raw) => raw.replaceAll(RegExp(r'[\\/\r\n]'), '').trim();

  static double _nearest(List<double> sorted, double value) {
    var lo = 0;
    var hi = sorted.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (sorted[mid] < value) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    var best = (sorted[lo] - value).abs();
    if (lo > 0) best = math.min(best, (sorted[lo - 1] - value).abs());
    return best;
  }
}

class _Reader {
  _Reader(this.data);
  final Uint8List data;
  int pos = 0;

  bool get done => pos >= data.length;

  int u8() {
    if (pos >= data.length) throw const MidiImportException('El archivo MIDI esta incompleto.');
    return data[pos++];
  }

  int u16() => (u8() << 8) | u8();
  int u32() => (u8() << 24) | (u8() << 16) | (u8() << 8) | u8();
  String ascii(int n) => String.fromCharCodes(bytes(n));

  Uint8List bytes(int n) {
    if (pos + n > data.length) throw const MidiImportException('El archivo MIDI esta incompleto.');
    final out = Uint8List.sublistView(data, pos, pos + n);
    pos += n;
    return out;
  }

  void skip(int n) => pos = math.min(data.length, pos + n);

  int varLen() {
    var value = 0;
    for (var i = 0; i < 4; i++) {
      final b = u8();
      value = (value << 7) | (b & 0x7F);
      if (b & 0x80 == 0) break;
    }
    return value;
  }
}

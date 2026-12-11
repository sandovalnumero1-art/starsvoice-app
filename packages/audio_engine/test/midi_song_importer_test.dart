import 'dart:convert';
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

List<int> _varLen(int value) {
  final bytes = <int>[value & 0x7F];
  var v = value >> 7;
  while (v > 0) {
    bytes.insert(0, (v & 0x7F) | 0x80);
    v >>= 7;
  }
  return bytes;
}

List<int> _u32(int v) => [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];

List<int> _track(List<List<int>> events) {
  final body = [for (final e in events) ...e, 0x00, 0xFF, 0x2F, 0x00];
  return [...ascii.encode('MTrk'), ..._u32(body.length), ...body];
}

List<int> _meta(int delta, int type, String text) {
  final data = latin1.encode(text);
  return [..._varLen(delta), 0xFF, type, ..._varLen(data.length), ...data];
}

void main() {
  test('importa la melodia con letra de un .kar y descarta el acompanamiento', () {
    // 480 ticks por negra, 120 bpm (500 ms por negra).
    const q = 480;
    final header = [...ascii.encode('MThd'), ..._u32(6), 0, 1, 0, 3, (q >> 8) & 0xFF, q & 0xFF];
    final tempo = _track([
      [0x00, 0xFF, 0x51, 0x03, 0x07, 0xA1, 0x20],
      _meta(0, 0x01, '@TMi cancion'),
    ]);
    // Voz (canal 0): Do Re Mi, una negra cada una, con letra.
    final voice = _track([
      _meta(0, 0x01, 'Hola'),
      [0x00, 0x90, 60, 100],
      [..._varLen(q), 0x80, 60, 0],
      _meta(0, 0x01, '/que'),
      [0x00, 0x90, 62, 100],
      [..._varLen(q), 0x80, 62, 0],
      _meta(0, 0x01, 'tal'),
      [0x00, 0x90, 64, 100],
      [..._varLen(q), 0x80, 64, 0],
      _meta(0, 0x01, 'yo'),
      [0x00, 0x90, 65, 100],
      [..._varLen(q), 0x80, 65, 0],
    ]);
    // Acompanamiento (canal 1): acordes largos, sin letra.
    final chords = _track([
      [0x00, 0x91, 48, 90],
      [0x00, 0x91, 55, 90],
      [..._varLen(q * 4), 0x81, 48, 0],
      [0x00, 0x81, 55, 0],
    ]);
    final bytes = Uint8List.fromList([...header, ...tempo, ...voice, ...chords]);

    final result = MidiSongImporter.parse(bytes);
    expect(result.title, 'Mi cancion');
    expect(result.notes.map((n) => n.midiNote), [60, 62, 64, 65]);
    expect(result.notes.map((n) => n.text), ['Hola', 'que', 'tal', 'yo']);
    expect(result.notes.map((n) => n.startMs), [0, 500, 1000, 1500]);
    expect(result.notes.first.durationMs, 500);
  });

  test('un archivo que no es MIDI da un error claro', () {
    expect(() => MidiSongImporter.parse(Uint8List.fromList([1, 2, 3, 4, 5, 6])), throwsA(isA<MidiImportException>()));
  });
}

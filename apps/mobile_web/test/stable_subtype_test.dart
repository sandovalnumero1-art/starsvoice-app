import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_profile_store.dart';

VoiceTake take(VoiceType f, String sub, {bool sung = true}) => VoiceTake(ranking: {f: 0.8}, fromSinging: sung, subtype: sub);

void main() {
  test('el subtipo que mas se repite en las pruebas cantadas, no el ultimo suelto', () {
    final takes = [
      take(VoiceType.bajo, 'Bajo cantante'),
      take(VoiceType.bajo, 'Bajo cantante'),
      take(VoiceType.bajo, 'Bajo-barítono'),
    ];
    expect(stableSubtype(takes, VoiceType.bajo), 'Bajo cantante');
  });

  test('las pruebas habladas no cambian el subtipo si hay cantadas', () {
    final takes = [
      take(VoiceType.bajo, 'Bajo cantante'),
      take(VoiceType.bajo, 'Bajo profundo (basso profondo)', sung: false),
      take(VoiceType.bajo, 'Bajo profundo (basso profondo)', sung: false),
    ];
    expect(stableSubtype(takes, VoiceType.bajo), 'Bajo cantante');
  });

  test('empate: gana el mas reciente; sin pruebas del tipo, el nombre de la familia', () {
    final takes = [take(VoiceType.bajo, 'Bajo lírico'), take(VoiceType.bajo, 'Bajo cantante')];
    expect(stableSubtype(takes, VoiceType.bajo), 'Bajo cantante');
    expect(stableSubtype(takes, VoiceType.tenor), 'Tenor');
  });
}

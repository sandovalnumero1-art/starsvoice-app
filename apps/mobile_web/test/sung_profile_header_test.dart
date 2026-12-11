import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_profile_store.dart';
import 'package:mobile_web/widgets/voice_classification_view.dart';

void main() {
  testWidgets('el adelanto hablado no contradice las pruebas cantadas', (tester) async {
    final speech = classifyVoice(speakingF0Hz: 118, isMale: true);
    const sung = StoredVoiceProfile(
      subtype: 'Bajo cantante',
      family: VoiceType.bajo,
      confidence: 0.8,
      fromSinging: true,
      secondFamily: VoiceType.baritono,
      topProb: 0.7,
      secondProb: 0.25,
    );
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SingleChildScrollView(child: SungProfileHeader(profile: sung, speech: speech)))),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('TU VOZ · SEGÚN TUS PRUEBAS CANTADAS'), findsOneWidget);
    expect(find.text('Bajo cantante'), findsOneWidget);
    expect(find.textContaining('tu tipo sale de la prueba cantada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

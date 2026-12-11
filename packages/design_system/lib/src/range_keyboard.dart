import 'package:flutter/material.dart';

import 'widgets/piano_keyboard.dart';

/// Teclado de piano que resalta el rango [lowestMidi, highestMidi] con el
/// degradado de la identidad visual (grave celeste -> agudo lila) y marca
/// las notas limite debajo. Ajusta el teclado para que siempre entre el
/// rango completo (de Do a Do).
class RangeKeyboard extends StatelessWidget {
  const RangeKeyboard({
    super.key,
    required this.lowestMidi,
    required this.highestMidi,
    this.keyboardStartMidi = 36, // C2
    this.keyboardEndMidi = 84, // C6
  });

  final int lowestMidi;
  final int highestMidi;
  final int keyboardStartMidi;
  final int keyboardEndMidi;

  @override
  Widget build(BuildContext context) {
    var start = keyboardStartMidi < lowestMidi - 1 ? keyboardStartMidi : lowestMidi - 1;
    var end = keyboardEndMidi > highestMidi + 1 ? keyboardEndMidi : highestMidi + 1;
    start -= start % 12;
    end += (12 - end % 12) % 12;
    return PianoKeyboard(lowestMidi: lowestMidi, highestMidi: highestMidi, startMidi: start, endMidi: end, height: 130);
  }
}

import 'l10n.dart';
import 'tr_a.dart';
import 'tr_b.dart';
import 'tr_c.dart';
import 'tr_d.dart';
import 'tr_e.dart';
import 'tr_f.dart';
import 'tr_g.dart';
import 'tr_h.dart';
import 'tr_i.dart';

/// Junta las traducciones de todos los archivos tr_*.dart.
void registerAllTranslations() {
  for (final table in [tra, trb, trc, trd, tre, trf, trg, trh, tri]) {
    registerTranslations(table);
  }
}

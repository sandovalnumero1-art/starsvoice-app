
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tr_core.dart';

/// Idiomas de StarsVoice. El texto base de la app esta en espanol y cada
/// traduccion se busca por ese texto: t('Hola') devuelve el texto en el idioma
/// elegido (o el espanol si falta).
///
/// Orden de las traducciones en cada lista:
/// [en, pt, fr, de, it, ja, ko, ru, tr]
const appLanguages = <String, String>{
  'es': 'Español',
  'en': 'English',
  'pt': 'Português',
  'fr': 'Français',
  'de': 'Deutsch',
  'it': 'Italiano',
  'ja': '日本語',
  'ko': '한국어',
  'ru': 'Русский',
  'tr': 'Türkçe',
};

const _order = ['en', 'pt', 'fr', 'de', 'it', 'ja', 'ko', 'ru', 'tr'];
const _prefsKey = 'app_language_v1';

/// Idioma actual; la app se reconstruye cuando cambia.
final ValueNotifier<String> appLanguage = ValueNotifier<String>('es');

final Map<String, List<String>> _table = {};

/// Cada archivo `tr_*.dart` registra sus traducciones aca.
void registerTranslations(Map<String, List<String>> entries) => _table.addAll(entries);

/// Elige el idioma guardado o el del telefono (si lo soportamos).
Future<void> initLanguage() async {
  registerAllTranslations();
  String? saved;
  try {
    saved = (await SharedPreferences.getInstance()).getString(_prefsKey);
  } catch (_) {}
  final device = PlatformDispatcher.instance.locale.languageCode;
  final pick = saved ?? device;
  appLanguage.value = appLanguages.containsKey(pick) ? pick : 'en';
}

Future<void> setLanguage(String code) async {
  if (!appLanguages.containsKey(code)) return;
  appLanguage.value = code;
  try {
    await (await SharedPreferences.getInstance()).setString(_prefsKey, code);
  } catch (_) {}
}

/// Traduce [es] al idioma actual. Los datos variables van como `{nombre}` en el
/// texto y se pasan en [args].
String t(String es, [Map<String, Object?>? args]) {
  var out = es;
  final lang = appLanguage.value;
  if (lang != 'es') {
    final list = _table[es];
    final i = _order.indexOf(lang);
    if (list != null && i >= 0 && i < list.length && list[i].isNotEmpty) out = list[i];
  }
  if (args != null) {
    args.forEach((key, value) => out = out.replaceAll('{$key}', '$value'));
  }
  return out;
}

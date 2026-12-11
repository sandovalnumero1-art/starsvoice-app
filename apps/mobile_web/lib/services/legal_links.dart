import 'package:url_launcher/url_launcher.dart';

/// Paginas legales de StarsVoice (Firebase Hosting).
const privacyPolicyUrl = 'https://starsvoice.web.app/privacidad/';
const termsUrl = 'https://starsvoice.web.app/terminos/';
const deleteAccountUrl = 'https://starsvoice.web.app/borrar-cuenta/';

/// Abre [url] en el navegador del telefono.
Future<void> openLink(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Configuracion de Supabase, cargada en tiempo de compilacion via
/// `--dart-define-from-file=env/.env.json` (ver env/.env.example.json).
/// No commitear claves reales: env/.env.json esta en .gitignore.
class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:google_sign_in/google_sign_in.dart';


import '../l10n/l10n.dart';

/// Usuario de la app (independiente del proveedor de cuentas).
class AppUser {
  const AppUser({required this.id, this.email, this.displayName, this.provider = 'password'});

  final String id;
  final String? email;
  final String? displayName;

  /// 'password' o 'google'.
  final String provider;
}

/// Error de cuentas con un mensaje listo para mostrar.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Autenticacion centralizada.
abstract class AuthService {
  Stream<AppUser?> get userChanges;
  AppUser? get currentUser;
  Future<void> signInWithEmail(String email, String password);
  Future<void> signUpWithEmail({required String name, required String email, required String password});
  Future<void> signInWithGoogle();

  /// Solo iOS (Apple lo exige si hay ingreso con Google).
  Future<void> signInWithApple();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Borra la cuenta y todos sus datos (lo exige Google Play).
  Future<void> deleteAccount();
}

/// Cuentas de StarsVoice con Firebase Authentication (email + contrasena y
/// Google).
class FirebaseAuthService implements AuthService {
  FirebaseAuthService([fb.FirebaseAuth? auth]) : _auth = auth ?? fb.FirebaseAuth.instance;

  final fb.FirebaseAuth _auth;

  /// ID de cliente web del proyecto (client_type 3 del google-services.json).
  static const _webClientId = '684663224573-ka04h85ro36mqefhc5gipj66103cpls5.apps.googleusercontent.com';

  static AppUser? _map(fb.User? user) {
    if (user == null) return null;
    final google = user.providerData.any((p) => p.providerId == 'google.com');
    return AppUser(
      id: user.uid,
      email: user.email,
      displayName: user.displayName,
      provider: google ? 'google' : 'password',
    );
  }

  @override
  Stream<AppUser?> get userChanges => _auth.authStateChanges().map(_map);

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure('${_message(e.code)} (${e.code})');
    } on AuthFailure {
      rethrow;
    } catch (e) {
      throw AuthFailure('${t('Algo salió mal. Revisá tu conexión e intentá de nuevo.')}\n$e');
    }
  }

  @override
  Future<void> signInWithEmail(String email, String password) =>
      _guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  @override
  Future<void> signUpWithEmail({required String name, required String email, required String password}) =>
      _guard(() async {
        final credential = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        await credential.user?.updateDisplayName(name.trim());
        await credential.user?.reload();
      });

  @override
  Future<void> signInWithGoogle() => _guard(() async {
    final google = GoogleSignIn(serverClientId: _webClientId, scopes: const ['email']);
    final account = await google.signIn();
    if (account == null) throw AuthFailure(t('Cancelaste el ingreso con Google.'));
    final tokens = await account.authentication;
    await _auth.signInWithCredential(
      fb.GoogleAuthProvider.credential(idToken: tokens.idToken, accessToken: tokens.accessToken),
    );
  });

  static fb.AppleAuthProvider _apple() => fb.AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  @override
  Future<void> signInWithApple() => _guard(() => _auth.signInWithProvider(_apple()));

  @override
  Future<void> sendPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  /// Colecciones del usuario en Firestore (ver firestore_repositories.dart).
  static const _userCollections = ['exercise_sessions', 'song_attempts', 'vocal_range_results', 'voice_type_estimates'];

  @override
  Future<void> deleteAccount() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final db = FirebaseFirestore.instance;
    for (final name in _userCollections) {
      final docs = await db.collection('users').doc(user.uid).collection(name).get();
      for (final doc in docs.docs) {
        await doc.reference.delete();
      }
    }
    await db.collection('profiles').doc(user.uid).delete();
    try {
      await user.delete();
    } on fb.FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      // Firebase pide haber ingresado hace poco: con Apple o Google se reingresa solo.
      if (user.providerData.any((p) => p.providerId == 'apple.com')) {
        await user.reauthenticateWithProvider(_apple());
        await user.delete();
        return;
      }
      if (!user.providerData.any((p) => p.providerId == 'google.com')) {
        throw AuthFailure(t('Por seguridad, cerrá sesión, volvé a ingresar y borrá la cuenta de nuevo.'));
      }
      final account = await GoogleSignIn(serverClientId: _webClientId, scopes: const ['email']).signIn();
      if (account == null) throw AuthFailure(t('Cancelaste el ingreso con Google.'));
      final tokens = await account.authentication;
      await user.reauthenticateWithCredential(
        fb.GoogleAuthProvider.credential(idToken: tokens.idToken, accessToken: tokens.accessToken),
      );
      await user.delete();
    }
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
  });

  static String _message(String code) => switch (code) {
    'invalid-email' => t('Ese email no es válido.'),
    'user-disabled' => t('Esta cuenta está deshabilitada.'),
    'user-not-found' || 'wrong-password' || 'invalid-credential' => t('Email o contraseña incorrectos.'),
    'email-already-in-use' => t('Ya hay una cuenta con ese email. Probá ingresar.'),
    'weak-password' => t('La contraseña es muy débil: usá al menos 6 caracteres.'),
    'network-request-failed' => t('No hay conexión. Revisá tu internet.'),
    'too-many-requests' => t('Demasiados intentos. Esperá un momento y probá de nuevo.'),
    'operation-not-allowed' => t('Este método de ingreso no está activado todavía.'),
    _ => t('No se pudo completar ({code}).', {'code': code}),
  };
}

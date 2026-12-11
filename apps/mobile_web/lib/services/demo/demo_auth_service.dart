import '../auth_service.dart';
import 'demo_data_store.dart';

/// AuthService de mentira para el modo demo: no toca ningun servidor,
/// siempre hay un usuario "logueado" con datos falsos de DemoDataStore.
class DemoAuthService implements AuthService {
  static const _fakeUser = AppUser(
    id: DemoDataStore.demoUserId,
    email: 'demo@starsvoice.app',
    displayName: 'Cantante Demo',
    provider: 'demo',
  );

  @override
  AppUser? get currentUser => _fakeUser;

  @override
  Stream<AppUser?> get userChanges => Stream.value(_fakeUser);

  @override
  Future<void> signInWithEmail(String email, String password) async {}

  @override
  Future<void> signUpWithEmail({required String name, required String email, required String password}) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}
}

import '../features/authentication/domain/user_model.dart';
import '../services/firebase/firebase_auth_service.dart';

class AuthRepository {
  final AuthService _authService;

  AuthRepository({AuthService? authService})
      : _authService = authService ?? FirebaseAuthService();

  Stream<UserModel?> authStateChanges() => _authService.authStateChanges();

  Future<UserModel> register({
    required String fullName,
    required String email,
    required String password,
    int? age,
    DateTime? dateOfBirth,
    UserGender? gender,
    required String preferredLanguage,
  }) =>
      _authService.register(
        fullName: fullName,
        email: email,
        password: password,
        age: age,
        dateOfBirth: dateOfBirth,
        gender: gender,
        preferredLanguage: preferredLanguage,
      );

  Future<UserModel> completeLegacyProfile({
    required String uid,
    required DateTime dateOfBirth,
    required UserGender gender,
  }) =>
      _authService.completeLegacyProfile(
        uid: uid,
        dateOfBirth: dateOfBirth,
        gender: gender,
      );

  Future<UserModel> login({
    required String email,
    required String password,
  }) =>
      _authService.login(email: email, password: password);

  Future<UserModel> loginDemo() => _authService.loginDemo();

  Future<void> logout() => _authService.logout();

  Future<void> sendPasswordReset(String email) =>
      _authService.sendPasswordReset(email);

  Future<UserModel?> getCurrentUser() => _authService.getCurrentUser();

  Future<void> updateUserProfile(UserModel user) =>
      _authService.updateUserProfile(user);

  Future<void> deleteAccount() => _authService.deleteAccount();
}

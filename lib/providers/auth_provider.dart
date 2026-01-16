import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_service.dart';

final apiProvider = Provider<ApiService>((ref) => ApiService());

final authProvider = StateNotifierProvider<AuthNotifier, bool>((ref) {
  return AuthNotifier();
});

/// Mock authentication provider for demo purposes.
///
/// Backend JWT authentication endpoints (auth/login, auth/register) are not yet implemented.
/// The app uses mock authentication to showcase dashboard and widget features.
///
/// For production:
/// - Implement backend auth routes with JWT token generation
/// - Replace mock delays with actual API calls
/// - Add proper error handling and validation
class AuthNotifier extends StateNotifier<bool> {
  AuthNotifier() : super(false);

  /// Mock login - always succeeds after brief delay.
  /// In production, this would call POST /auth/login and store JWT token.
  Future<bool> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 300));
    state = true;
    return true;
  }

  /// Mock registration - always succeeds after brief delay.
  /// In production, this would call POST /auth/register and store JWT token.
  Future<bool> register(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 300));
    state = true;
    return true;
  }

  Future<void> logout() async {
    state = false;
  }
}
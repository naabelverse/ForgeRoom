import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';

class AuthNotifier extends ChangeNotifier {
  AuthNotifier(this.service);
  final AuthService service;

  bool get isAuthenticated => service.isAuthenticated;
  String? get userName => service.currentUser?.name;

  Future<void> login(String email, String password) async {
    await service.login(email: email, password: password);
    notifyListeners();
  }

  Future<void> loginWithGoogle({String? idToken, String? accessToken}) async {
    await service.loginWithGoogle(idToken: idToken, accessToken: accessToken);
    notifyListeners();
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await service.register(name: name, email: email, password: password);
    notifyListeners();
  }

  Future<void> requestPasswordOtp({required String email}) async {
    await service.requestPasswordOtp(email: email);
  }

  Future<void> verifyPasswordOtp({
    required String email,
    required String code,
  }) async {
    await service.verifyPasswordOtp(email: email, code: code);
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    await service.resetPassword(email: email, code: code, password: password);
  }

  Future<void> logout() async {
    await service.logout();
    notifyListeners();
  }
}
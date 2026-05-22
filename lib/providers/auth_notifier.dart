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

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await service.register(name: name, email: email, password: password);
    notifyListeners();
  }

  Future<void> logout() async {
    await service.logout();
    notifyListeners();
  }
}
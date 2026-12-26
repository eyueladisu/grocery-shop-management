import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ohana/features/auth/data/auth_session.dart';

abstract interface class AuthSessionStore {
  Future<void> save(AuthSession session);

  Future<AuthSession?> read();
}

class SecureAuthSessionStore implements AuthSessionStore {
  SecureAuthSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'ohana_auth_session';

  final FlutterSecureStorage _storage;

  @override
  Future<void> save(AuthSession session) =>
      _storage.write(key: _key, value: session.toJson());

  @override
  Future<AuthSession?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : AuthSession.fromJson(value);
  }
}

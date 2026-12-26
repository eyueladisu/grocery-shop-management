import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/auth/data/auth_session.dart';
import 'package:ohana/features/auth/data/auth_session_store.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository({
    required this.database,
    http.Client? client,
    AuthSessionStore? sessionStore,
    Uri? apiBaseUri,
    this.requestTimeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client(),
       _sessionStore = sessionStore ?? SecureAuthSessionStore(),
       _apiBaseUri =
           apiBaseUri ??
           Uri.parse(
             const String.fromEnvironment(
               'OHANA_API_URL',
               defaultValue: 'http://10.0.2.2:3000',
             ),
           );

  final AppDatabase database;
  final http.Client _client;
  final AuthSessionStore _sessionStore;
  final Uri _apiBaseUri;
  final Duration requestTimeout;

  Future<AuthSession> signIn({
    required String phone,
    required String password,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _apiBaseUri.resolve('/api/auth/login'),
            headers: const {'content-type': 'application/json'},
            body: jsonEncode({'phone': phone, 'password': password}),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const AuthException(
        'Could not reach the sign-in server. You can keep using the app offline.',
      );
    } on http.ClientException {
      throw const AuthException(
        'Could not reach the sign-in server. You can keep using the app offline.',
      );
    }

    if (response.statusCode == 401) {
      throw const AuthException(
        'Phone number or password is incorrect. Offline sales are still available.',
      );
    }
    if (response.statusCode == 400) {
      throw const AuthException(
        'Check the phone number and password. Offline sales are still available.',
      );
    }
    if (response.statusCode != 200) {
      throw const AuthException(
        'Sign-in is unavailable right now. You can keep using the app offline.',
      );
    }

    final AuthSession session;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid sign-in response.');
      }
      final user = decoded['user'];
      if (user is! Map<String, dynamic>) {
        throw const FormatException('Invalid sign-in response.');
      }

      final accessToken = decoded['accessToken'];
      final expiry = decoded['expiresAt'];
      final expiresAt = expiry is String ? DateTime.tryParse(expiry) : null;
      final userId = user['id'];
      final shopId = user['shopId'];
      final displayName = user['displayName'];
      final userPhone = user['phone'];
      final shopName = user['shopName'];
      if (accessToken is! String ||
          accessToken.isEmpty ||
          expiresAt == null ||
          userId is! String ||
          userId.isEmpty ||
          shopId is! String ||
          shopId.isEmpty ||
          displayName is! String ||
          userPhone is! String ||
          (shopName != null && shopName is! String)) {
        throw const FormatException('Invalid sign-in response.');
      }

      session = AuthSession(
        accessToken: accessToken,
        expiresAt: expiresAt,
        userId: userId,
        shopId: shopId,
        displayName: displayName,
        phone: userPhone,
        shopName: shopName is String ? shopName : 'Grocery Shop',
      );
    } on FormatException {
      throw const AuthException(
        'The sign-in server returned an invalid response. Offline sales are still available.',
      );
    }

    try {
      await database.bindLocalShopToServer(
        serverShopId: session.shopId,
        serverShopName: session.shopName,
      );
      await database.transaction(() async {
        await (database.update(database.users)
              ..where((user) => user.shopId.equals(session.shopId)))
            .write(const UsersCompanion(active: Value(false)));

        final localUser = await (database.select(
          database.users,
        )..where((user) => user.id.equals(session.userId))).getSingleOrNull();
        if (localUser == null) {
          await database
              .into(database.users)
              .insert(
                UsersCompanion.insert(
                  id: Value(session.userId),
                  shopId: session.shopId,
                  displayName: session.displayName,
                  phone: session.phone,
                  active: const Value(true),
                ),
              );
        } else {
          await (database.update(
            database.users,
          )..where((user) => user.id.equals(session.userId))).write(
            UsersCompanion(
              shopId: Value(session.shopId),
              displayName: Value(session.displayName),
              phone: Value(session.phone),
              active: const Value(true),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }

        await _sessionStore.save(session);
      });
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Sign-in could not be saved on this phone. Offline sales are still available.',
      );
    }

    return session;
  }
}

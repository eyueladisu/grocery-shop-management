import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/auth/data/auth_repository.dart';
import 'package:ohana/features/auth/data/auth_session.dart';
import 'package:ohana/features/auth/data/auth_session_store.dart';

class _MemorySessionStore implements AuthSessionStore {
  AuthSession? session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> save(AuthSession value) async {
    session = value;
  }
}

void main() {
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedDemoDataIfEmpty();
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'successful sign-in saves the session and selects the server user',
    () async {
      final seededUser = await database.select(database.users).getSingle();
      final store = _MemorySessionStore();
      final client = MockClient((request) async {
        expect(request.url.path, '/api/auth/login');
        expect(jsonDecode(request.body), {
          'phone': '+251911223344',
          'password': 'chosen-test-password',
        });
        return http.Response(
          jsonEncode({
            'accessToken': 'test-access-token',
            'expiresAt': DateTime.now()
                .add(const Duration(hours: 12))
                .toIso8601String(),
            'user': {
              'id': 'd104b13c-10b3-4c50-8f04-233c7e7ae155',
              'shopId': '5eecf74a-69d1-49a5-82a8-574f2a2de366',
              'shopName': 'Primary Shop',
              'displayName': 'Test Shopkeeper',
              'phone': '+251911223344',
            },
          }),
          200,
        );
      });

      final session = await AuthRepository(
        database: database,
        client: client,
        sessionStore: store,
        apiBaseUri: Uri.parse('http://localhost:3000'),
      ).signIn(phone: '+251911223344', password: 'chosen-test-password');

      final users = await database.select(database.users).get();
      final activeUsers = users.where((user) => user.active).toList();
      expect(activeUsers, hasLength(1));
      expect(activeUsers.single.id, session.userId);
      expect(activeUsers.single.shopId, session.shopId);
      expect(activeUsers.single.displayName, 'Test Shopkeeper');
      final localShop = await database.select(database.shops).getSingle();
      expect(localShop.id, session.shopId);
      expect(localShop.name, 'Primary Shop');
      expect(seededUser.active, isTrue);
      expect(
        (await (database.select(
          database.users,
        )..where((user) => user.id.equals(seededUser.id))).getSingle()).active,
        isFalse,
      );
      expect(store.session?.accessToken, 'test-access-token');
      expect(session.shopId, '5eecf74a-69d1-49a5-82a8-574f2a2de366');
      expect(session.shopName, 'Primary Shop');
      final pendingProduct =
          await (database.select(database.syncOutbox)
                ..where((row) => row.recordType.equals('products'))
                ..orderBy([(row) => OrderingTerm.desc(row.createdAt)])
                ..limit(1))
              .getSingle();
      expect(jsonDecode(pendingProduct.payload)['shop_id'], session.shopId);
    },
  );

  test('a failed sign-in keeps the existing offline user active', () async {
    final seededUser = await database.select(database.users).getSingle();
    final store = _MemorySessionStore()
      ..session = AuthSession(
        accessToken: 'expired-token',
        expiresAt: DateTime.now().subtract(const Duration(hours: 1)),
        userId: seededUser.id,
        shopId: seededUser.shopId,
        displayName: seededUser.displayName,
        phone: seededUser.phone,
      );
    final repository = AuthRepository(
      database: database,
      client: MockClient(
        (_) async => http.Response('{"error":"invalid_credentials"}', 401),
      ),
      sessionStore: store,
    );

    await expectLater(
      repository.signIn(phone: '+251911223344', password: 'wrong'),
      throwsA(isA<AuthException>()),
    );

    expect(
      (await database.select(database.users).get())
          .where((user) => user.active)
          .map((user) => user.id),
      [seededUser.id],
    );
    expect(store.session?.isExpired, isTrue);
  });

  test(
    'a server connection failure is reported without changing local users',
    () async {
      final seededUser = await database.select(database.users).getSingle();
      final repository = AuthRepository(
        database: database,
        client: MockClient((_) async => throw http.ClientException('offline')),
        sessionStore: _MemorySessionStore(),
      );

      await expectLater(
        repository.signIn(phone: '+251911223344', password: 'password'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            contains('offline'),
          ),
        ),
      );
      expect(
        (await database.select(database.users).get())
            .where((user) => user.active)
            .map((user) => user.id),
        [seededUser.id],
      );
    },
  );
}

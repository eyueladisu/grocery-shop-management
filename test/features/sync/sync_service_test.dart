import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/auth/data/auth_session.dart';
import 'package:ohana/features/auth/data/auth_session_store.dart';
import 'package:ohana/features/sync/data/sync_service.dart';

class _MemorySessionStore implements AuthSessionStore {
  _MemorySessionStore(this.session);

  final AuthSession? session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> save(AuthSession value) async {}
}

void main() {
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedDemoDataIfEmpty();
  });

  tearDown(() async => database.close());

  test('an expired login leaves queued records available offline', () async {
    var sentRequest = false;
    final service = SyncService(
      database: database,
      sessionStore: _MemorySessionStore(
        AuthSession(
          accessToken: 'expired',
          expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
          userId: 'user',
          shopId: 'shop',
          displayName: 'Shopkeeper',
          phone: '+251900000000',
        ),
      ),
      client: MockClient((_) async {
        sentRequest = true;
        return http.Response('{}', 200);
      }),
    );
    addTearDown(service.close);

    final result = await service.syncNow();

    expect(result.sessionExpired, isTrue);
    expect(sentRequest, isFalse);
    expect(
      (await database.select(database.syncOutbox).get()).where(
        (row) => row.syncedAt == null,
      ),
      isNotEmpty,
    );
  });

  test(
    'sync pushes queued data and applies remote nullable fields once',
    () async {
      await database.delete(database.syncOutbox).go();
      final shop = await database.select(database.shops).getSingle();
      await database
          .into(database.categories)
          .insert(
            CategoriesCompanion.insert(shopId: shop.id, name: 'Sync test'),
          );
      final queued = await database.select(database.syncOutbox).getSingle();

      var calls = 0;
      const remoteProductId = '4f83212a-6d56-48b6-8ba3-c81048264f23';
      final service = SyncService(
        database: database,
        sessionStore: _MemorySessionStore(
          AuthSession(
            accessToken: 'valid',
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
            userId: '8c9ce2d5-ded8-4a7f-bddd-03ae7c8cbbf8',
            shopId: '8e836166-e0b8-45e0-a7fc-64d87045a3b2',
            displayName: 'Shopkeeper',
            phone: '+251900000000',
          ),
        ),
        client: MockClient((request) async {
          calls++;
          expect(request.headers['authorization'], 'Bearer valid');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['records'], hasLength(calls == 1 ? 1 : 0));
          expect(body['cursor'], calls == 1 ? '0' : '1');
          return http.Response(
            jsonEncode({
              'accepted': calls == 1
                  ? [
                      {
                        'outboxId': queued.id,
                        'recordType': 'categories',
                        'recordId': queued.recordId,
                      },
                    ]
                  : [],
              'conflicts': [],
              'errors': [],
              'changes': calls == 1
                  ? [
                      {
                        'cursor': '1',
                        'recordType': 'products',
                        'recordId': remoteProductId,
                        'payload': {
                          'id': remoteProductId,
                          'shop_id': '8e836166-e0b8-45e0-a7fc-64d87045a3b2',
                          'category_id': null,
                          'name': 'Remote product',
                          'base_stock_unit': 'piece',
                          'reorder_threshold': 2,
                          'active': true,
                          'created_at': '2026-12-26T10:00:00.000Z',
                          'updated_at': '2026-12-26T10:00:00.000Z',
                          'deleted_at': null,
                          'revision': 1,
                        },
                      },
                    ]
                  : [],
              'users': [],
              'nextCursor': '1',
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final result = await service.syncNow();
      await service.syncNow();
      final stored = await (database.select(
        database.syncOutbox,
      )..where((row) => row.id.equals(queued.id))).getSingle();
      final received = await (database.select(
        database.products,
      )..where((product) => product.id.equals(remoteProductId))).get();
      final syncState = await database.select(database.syncState).getSingle();

      expect(result.acknowledged, 1);
      expect(stored.syncedAt, isNotNull);
      expect(stored.lastError, isNull);
      expect(received, hasLength(1));
      expect(received.single.categoryId, isNull);
      expect(received.single.deletedAt, isNull);
      expect(syncState.serverCursor, '1');
      expect(calls, 2);
    },
  );
}

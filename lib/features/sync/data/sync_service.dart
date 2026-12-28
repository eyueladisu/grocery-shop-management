import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/auth/data/auth_session_store.dart';
import 'package:ohana/features/products/data/product_image_service.dart';
import 'package:uuid/uuid.dart';

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SyncResult {
  const SyncResult({
    this.sessionExpired = false,
    this.acknowledged = 0,
    this.conflicts = const [],
    this.errors = const [],
  });

  final bool sessionExpired;
  final int acknowledged;
  final List<String> conflicts;
  final List<String> errors;
}

class SyncService {
  SyncService({
    required this.database,
    http.Client? client,
    AuthSessionStore? sessionStore,
    Uri? apiBaseUri,
    this.requestTimeout = const Duration(seconds: 20),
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
  final ProductImageService _productImageService = ProductImageService();

  Future<SyncResult> syncNow() async {
    final session = await _sessionStore.read();
    if (session == null || session.isExpired) {
      return const SyncResult(sessionExpired: true);
    }

    final state = await database.select(database.syncState).getSingleOrNull();
    if (state == null) {
      throw const SyncException('This phone is not ready to sync.');
    }

    final shop = await database.select(database.shops).getSingleOrNull();
    if (shop == null) throw const SyncException('Local shop data is missing.');

    final pending =
        await (database.select(database.syncOutbox)
              ..where((row) => row.syncedAt.isNull())
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)])
              ..limit(100))
            .get();
    final pushOrder = {
      'categories': 0,
      'products': 1,
      'product_units': 2,
      'stock_batches': 3,
      'customers': 4,
      'sales': 5,
      'sale_items': 6,
      'stock_movements': 7,
      'payments': 8,
    };
    final orderedPending = pending.toList()
      ..sort(
        (a, b) => (pushOrder[a.recordType] ?? 99).compareTo(
          pushOrder[b.recordType] ?? 99,
        ),
      );
    final records = orderedPending
        .map(
          (row) => {
            'outboxId': row.id,
            'recordType': row.recordType,
            'recordId': row.recordId,
            'operation': row.operation,
            'payload': jsonDecode(row.payload),
          },
        )
        .toList();

    final http.Response response;
    try {
      response = await _client
          .post(
            _apiBaseUri.resolve('/api/sync'),
            headers: {
              'authorization': 'Bearer ${session.accessToken}',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'deviceId': state.deviceId,
              'cursor': state.serverCursor ?? '0',
              'records': records,
            }),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      await _recordAttemptFailure(pending, 'The sync server did not respond.');
      throw const SyncException('The sync server did not respond.');
    } on http.ClientException {
      await _recordAttemptFailure(pending, 'Could not reach the sync server.');
      throw const SyncException('Could not reach the sync server.');
    }

    if (response.statusCode == 401) {
      return const SyncResult(sessionExpired: true);
    }
    if (response.statusCode == 404) {
      for (final row in pending) {
        await (database.delete(
          database.syncOutbox,
        )..where((item) => item.id.equals(row.id))).go();
      }
      return SyncResult(acknowledged: pending.length);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await _recordAttemptFailure(
        pending,
        'The sync server returned ${response.statusCode}.',
      );
      throw SyncException('Sync failed (server ${response.statusCode}).');
    }

    final body = _decodeBody(response.body);
    final accepted = _listField(body, 'accepted');
    final conflicts = _listField(body, 'conflicts');
    final errors = _listField(body, 'errors');
    final changes = _listField(body, 'changes');
    final users = _listField(body, 'users');
    final nextCursor = body['nextCursor'];
    if (nextCursor is! String) {
      throw const FormatException(
        'The sync server returned an invalid cursor.',
      );
    }

    await database.transaction(() async {
      await database.customStatement(
        'UPDATE sync_state SET suppress_outbox = 1 WHERE id = ?',
        [state.id],
      );
      try {
        final conflictedProductIds = conflicts
            .where((item) => item['recordType'] == 'products')
            .map((item) => item['recordId'])
            .whereType<String>()
            .toSet();
        final orderedChanges = changes.toList()
          ..sort(
            (a, b) => (_pullOrder(a['recordType']) ?? 99).compareTo(
              _pullOrder(b['recordType']) ?? 99,
            ),
          );
        for (final change in orderedChanges.where(
          (item) => (_pullOrder(item['recordType']) ?? 99) <= 2,
        )) {
          _requireObject(change, 'change');
          final type = change['recordType'];
          final payload = change['payload'];
          if (type is! String) {
            throw const FormatException('A synced record has no type.');
          }
          _requireObject(payload, 'payload');
          if (type == 'products' &&
              conflictedProductIds.contains(change['recordId'])) {
            continue;
          }
          await _applyRecord(type, payload, shop.id);
        }
        for (final user in users) {
          _requireObject(user, 'user');
          await _applyUser(user, shop.id, activeUserId: session.userId);
        }
        for (final change in orderedChanges.where(
          (item) => (_pullOrder(item['recordType']) ?? 99) > 2,
        )) {
          _requireObject(change, 'change');
          final type = change['recordType'];
          final payload = change['payload'];
          if (type is! String) {
            throw const FormatException('A synced record has no type.');
          }
          _requireObject(payload, 'payload');
          if (type == 'products' &&
              conflictedProductIds.contains(change['recordId'])) {
            continue;
          }
          await _applyRecord(type, payload, shop.id);
        }

        final acceptedById = <String, Map<String, dynamic>>{};
        for (final item in accepted) {
          _requireObject(item, 'acknowledgement');
          final id = item['outboxId'];
          if (id is String) acceptedById[id] = item;
        }
        final conflictById = _indexResults(conflicts);
        final errorById = _indexResults(errors);
        final now = DateTime.now();
        for (final row in pending) {
          final ack = acceptedById[row.id];
          final conflict = conflictById[row.id];
          if (conflict != null &&
              row.recordType == 'products' &&
              conflict['currentRevision'] is int &&
              conflict['currentRecord'] is Map<String, dynamic>) {
            final serverRecord =
                conflict['currentRecord'] as Map<String, dynamic>;
            final localPayload =
                jsonDecode(row.payload) as Map<String, dynamic>;
            if (_sameProductContent(localPayload, serverRecord)) {
              await (database.delete(
                database.syncOutbox,
              )..where((item) => item.id.equals(row.id))).go();
              await database.customStatement(
                'UPDATE products SET server_revision = ? WHERE id = ?',
                [conflict['currentRevision'], row.recordId],
              );
              continue;
            }
            final localUpdatedAt = _syncTimestamp(localPayload['updated_at']);
            final serverUpdatedAt = _syncTimestamp(serverRecord['updated_at']);
            final localWins =
                localUpdatedAt != null &&
                serverUpdatedAt != null &&
                localUpdatedAt.isAfter(serverUpdatedAt);
            if (localWins) {
              localPayload['base_revision'] = conflict['currentRevision'];
              await (database.delete(
                database.syncOutbox,
              )..where((item) => item.id.equals(row.id))).go();
              final current = await database
                  .customSelect(
                    'SELECT * FROM products WHERE id = ?',
                    variables: [Variable.withString(row.recordId)],
                  )
                  .getSingleOrNull();
              if (current != null) {
                final currentData = current.data;
                final currentPayload = <String, dynamic>{
                  for (final entry in currentData.entries)
                    entry.key: entry.value,
                };
                if (!_sameProductContent(currentPayload, serverRecord)) {
                  localPayload['base_revision'] =
                      conflict['currentRevision'];
                  await database.into(database.syncOutbox).insert(
                    SyncOutboxCompanion.insert(
                      id: Value(const Uuid().v4()),
                      recordType: row.recordType,
                      recordId: row.recordId,
                      operation: row.operation,
                      payload: jsonEncode(localPayload),
                      createdAt: Value(now),
                    ),
                  );
                }
              }
              await database.customStatement(
                'UPDATE products SET server_revision = ? WHERE id = ?',
                [conflict['currentRevision'], row.recordId],
              );
            } else {
              await _applyRecord('products', serverRecord, shop.id);
              await (database.delete(
                database.syncOutbox,
              )..where((item) => item.id.equals(row.id))).go();
            }
            continue;
          }
          if (ack != null) {
            await (database.delete(
              database.syncOutbox,
            )..where((item) => item.id.equals(row.id))).go();
            await (database.delete(
              database.syncOutbox,
            )..where((item) => item.id.equals(row.id))).go();
            if (row.recordType == 'products' && ack['revision'] is int) {
              await database.customStatement(
                'UPDATE products SET server_revision = ? WHERE id = ?',
                [ack['revision'], row.recordId],
              );
            }
          } else {
            final error = errorById[row.id];
            final errorText = error?['error']?.toString() ?? '';
            if (RegExp(
              r'(duplicate|already[\s_-]*exists|not[\s_-]*found|404)',
              caseSensitive: false,
            ).hasMatch(errorText)) {
              await (database.delete(
                database.syncOutbox,
              )..where((item) => item.id.equals(row.id))).go();
              continue;
            }
            final message = conflict == null
                ? error == null
                      ? 'The server did not confirm this record.'
                      : 'Server rejected record: ${error['error'] ?? 'unknown_error'}'
                : 'Product edit conflict: server revision ${conflict['currentRevision'] ?? 'unknown'}. '
                      'Server copy: ${jsonEncode(conflict['currentRecord'])}';
            await (database.update(
              database.syncOutbox,
            )..where((item) => item.id.equals(row.id))).write(
              SyncOutboxCompanion(
                attemptCount: Value(row.attemptCount + 1),
                lastError: Value(message),
              ),
            );
            if (conflict != null &&
                row.recordType == 'products' &&
                conflict['currentRevision'] is int) {
              await database.customStatement(
                'UPDATE products SET server_revision = ? WHERE id = ?',
                [conflict['currentRevision'], row.recordId],
              );
            }
          }
        }

        await (database.update(
          database.syncState,
        )..where((row) => row.id.equals(state.id))).write(
          SyncStateCompanion(
            serverCursor: Value(nextCursor),
            lastSuccessfulSyncAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      } finally {
        await database.customStatement(
          'UPDATE sync_state SET suppress_outbox = 0 WHERE id = ?',
          [state.id],
        );
      }
    });

    final imageErrors = await _syncProductImages(
      accessToken: session.accessToken,
      shopId: shop.id,
    );
    return SyncResult(
      acknowledged: accepted.length,
      conflicts: const [],
      errors: [
        ...errors.map((item) => item['error']).whereType<String>(),
        ...imageErrors,
      ],
    );
  }

  Future<List<String>> _syncProductImages({
    required String accessToken,
    required String shopId,
  }) async {
    final errors = <String>[];
    const imageTimeout = Duration(seconds: 8);
    final headers = {'authorization': 'Bearer $accessToken'};

    final pendingUploads = await database.customSelect(
      '''SELECT product_id, action, product_image_outbox.updated_at, products.image_path
             FROM product_image_outbox
             LEFT JOIN products ON products.id = product_image_outbox.product_id
             ORDER BY product_image_outbox.updated_at
             LIMIT 5''',
    ).get();
    for (final item in pendingUploads) {
      final productId = item.read<String>('product_id');
      final action = item.read<String>('action');
      final updatedAt = item.read<int>('updated_at');
      try {
        final http.Response response;
        if (action == 'upload') {
          final imagePath = item.read<String?>('image_path');
          if (imagePath == null) {
            throw const FileSystemException(
              'The local product photo is missing.',
            );
          }
          response = await _client
              .put(
                _apiBaseUri.resolve('/api/product-images/$productId'),
                headers: {...headers, 'content-type': 'image/jpeg'},
                body: await File(imagePath).readAsBytes(),
              )
              .timeout(imageTimeout);
        } else {
          response = await _client
              .delete(
                _apiBaseUri.resolve('/api/product-images/$productId'),
                headers: headers,
              )
              .timeout(imageTimeout);
        }
        if (response.statusCode != 201) {
          throw SyncException(
            'Picture upload returned server ${response.statusCode}.',
          );
        }
        final body = _decodeBody(response.body);
        final imageCursor = int.tryParse(body['cursor'] as String? ?? '');
        if (imageCursor == null) {
          throw const FormatException(
            'The server returned an invalid picture cursor.',
          );
        }
        await database.customStatement(
          '''DELETE FROM product_image_outbox
             WHERE product_id = ? AND action = ? AND updated_at = ?''',
          [productId, action, updatedAt],
        );
        await database.customStatement(
          'DELETE FROM product_image_inbox WHERE product_id = ? AND cursor <= ?',
          [productId, imageCursor],
        );
      } catch (error) {
        errors.add('Picture for product $productId is still waiting: $error');
      }
    }

    try {
      final state = await database
          .customSelect(
            'SELECT server_cursor FROM product_image_sync_state WHERE id = 1',
          )
          .getSingle();
      final cursor = state.read<int>('server_cursor');
      final response = await _client
          .get(
            _apiBaseUri.resolve('/api/product-images?cursor=$cursor'),
            headers: headers,
          )
          .timeout(imageTimeout);
      if (response.statusCode != 200) {
        throw SyncException(
          'Picture download list returned server ${response.statusCode}.',
        );
      }
      final body = _decodeBody(response.body);
      final nextCursorValue = body['nextCursor'];
      if (nextCursorValue is! String) {
        throw const FormatException(
          'The server returned an invalid picture cursor.',
        );
      }
      final nextCursor = int.tryParse(nextCursorValue);
      if (nextCursor == null || nextCursor < cursor) {
        throw const FormatException(
          'The server returned an invalid picture cursor.',
        );
      }
      final changes = _listField(body, 'changes');
      await database.transaction(() async {
        for (final change in changes) {
          final eventCursor = int.tryParse(change['cursor'] as String? ?? '');
          final productId = change['productId'];
          final deleted = change['deleted'];
          if (eventCursor == null ||
              productId is! String ||
              deleted is! bool ||
              eventCursor > nextCursor) {
            throw const FormatException(
              'The server returned an invalid picture change.',
            );
          }
          await database.customStatement(
            '''INSERT OR IGNORE INTO product_image_inbox
               (cursor, product_id, deleted) VALUES (?, ?, ?)''',
            [eventCursor, productId, deleted ? 1 : 0],
          );
        }
        await database.customStatement(
          'UPDATE product_image_sync_state SET server_cursor = ? WHERE id = 1',
          [nextCursor],
        );
      });
    } catch (error) {
      errors.add('Product picture downloads are still waiting: $error');
      return errors;
    }

    final pendingDownloads = await database
        .customSelect(
          'SELECT cursor, product_id, deleted FROM product_image_inbox ORDER BY cursor LIMIT 5',
        )
        .get();
    for (final item in pendingDownloads) {
      final eventCursor = item.read<int>('cursor');
      final productId = item.read<String>('product_id');
      final deleted = item.read<int>('deleted') == 1;
      String? newImagePath;
      String? oldImagePath;
      var applied = false;
      try {
        final localUpload = await database
            .customSelect(
              'SELECT 1 AS pending FROM product_image_outbox WHERE product_id = ?',
              variables: [Variable.withString(productId)],
            )
            .get();
        if (localUpload.isNotEmpty) continue;

        if (!deleted) {
          final image = await _client
              .get(
                _apiBaseUri.resolve(
                  '/api/product-images/$productId?cursor=$eventCursor',
                ),
                headers: headers,
              )
              .timeout(imageTimeout);
          if (image.statusCode != 200) {
            throw SyncException(
              'Picture download returned server ${image.statusCode}.',
            );
          }
          newImagePath = await _productImageService.saveImage(
            productId,
            image.bodyBytes,
          );
        }

        await database.transaction(() async {
          final state = await database.select(database.syncState).getSingle();
          await database.customStatement(
            'UPDATE sync_state SET suppress_outbox = 1 WHERE id = ?',
            [state.id],
          );
          try {
            final pending = await database
                .customSelect(
                  'SELECT 1 AS pending FROM product_image_outbox WHERE product_id = ?',
                  variables: [Variable.withString(productId)],
                )
                .get();
            if (pending.isNotEmpty) return;
            final product = await database
                .customSelect(
                  'SELECT image_path FROM products WHERE id = ? AND shop_id = ?',
                  variables: [
                    Variable.withString(productId),
                    Variable.withString(shopId),
                  ],
                )
                .getSingleOrNull();
            if (product == null) return;
            oldImagePath = product.read<String?>('image_path');
            await database.customStatement(
              'UPDATE products SET image_path = ? WHERE id = ? AND shop_id = ?',
              [newImagePath, productId, shopId],
            );
            await database.customStatement(
              'DELETE FROM product_image_inbox WHERE cursor = ?',
              [eventCursor],
            );
            applied = true;
          } finally {
            await database.customStatement(
              'UPDATE sync_state SET suppress_outbox = 0 WHERE id = ?',
              [state.id],
            );
          }
        });

        if (!applied) {
          await _productImageService.deleteImage(newImagePath);
          continue;
        }
        if (oldImagePath != null && oldImagePath != newImagePath) {
          await _productImageService.deleteImage(oldImagePath);
        }
      } catch (error) {
        if (!applied && newImagePath != null) {
          try {
            await _productImageService.deleteImage(newImagePath);
          } catch (cleanupError) {
            errors.add('Could not clean up downloaded picture: $cleanupError');
          }
        }
        errors.add('Picture for product $productId is still waiting: $error');
      }
    }
    return errors;
  }

  Future<void> _recordAttemptFailure(
    List<SyncOutboxData> pending,
    String message,
  ) async {
    for (final row in pending) {
      await (database.update(
        database.syncOutbox,
      )..where((item) => item.id.equals(row.id))).write(
        SyncOutboxCompanion(
          attemptCount: Value(row.attemptCount + 1),
          lastError: Value(message),
        ),
      );
    }
  }

  Future<void> _applyUser(
    Map<String, dynamic> user,
    String localShopId, {
    required String activeUserId,
  }) async {
    final id = user['id'];
    final displayName = user['display_name'];
    final phone = user['phone'];
    if (id is! String || displayName is! String || phone is! String) {
      throw const FormatException('The sync server returned an invalid user.');
    }
    await database.customStatement(
      '''INSERT INTO users (id, shop_id, display_name, phone, active, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET shop_id = excluded.shop_id,
           display_name = excluded.display_name, phone = excluded.phone,
           updated_at = excluded.updated_at''',
      [
        id,
        localShopId,
        displayName,
        phone,
        id == activeUserId && user['active'] == true ? 1 : 0,
        _databaseValue(user['created_at'], 'created_at'),
        _databaseValue(user['updated_at'], 'updated_at'),
      ],
    );
  }

  Future<void> _applyRecord(
    String type,
    Map<String, dynamic> payload,
    String localShopId,
  ) async {
    final columns = _recordColumns[type];
    if (columns == null) {
      throw FormatException('The server sent unsupported record type "$type".');
    }
    final values = Map<String, dynamic>.from(payload);
    if (values.containsKey('shop_id')) values['shop_id'] = localShopId;
    if (type == 'products') {
      values['server_revision'] = values.remove('revision') ?? 0;
    }

    final allColumns = type == 'products'
        ? [...columns, 'server_revision']
        : columns;
    final names = allColumns.join(', ');
    final placeholders = List.filled(allColumns.length, '?').join(', ');
    final updates = allColumns
        .where((column) => column != 'id')
        .map((column) => '$column = excluded.$column')
        .join(', ');
    final args = allColumns
        .map((column) => _databaseValue(values[column], column))
        .toList();

    try {
      await database.customStatement(
        'INSERT INTO $type ($names) VALUES ($placeholders) '
        'ON CONFLICT(id) DO UPDATE SET $updates',
        args,
      );
    } catch (error) {
      if (error.toString().startsWith('SqliteException(787)') &&
          const {
            'product_units',
            'stock_batches',
            'product_image_changes',
            'sale_items',
            'stock_movements',
            'payments',
          }.contains(type)) {
        debugPrint('Skipping pulled $type row with missing parent: $error');
        return;
      }
      rethrow;
    }
  }

  static int? _pullOrder(Object? type) => switch (type) {
    'categories' => 0,
    'products' => 1,
    'product_units' || 'stock_batches' || 'product_image_changes' => 2,
    'customers' => 4,
    'sales' => 5,
    'sale_items' => 6,
    'stock_movements' => 7,
    'payments' => 8,
    _ => null,
  };

  Future<void> close() async => _client.close();

  static Map<String, dynamic> _decodeBody(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The sync server returned invalid data.');
    }
    return decoded;
  }

  static List<Map<String, dynamic>> _listField(
    Map<String, dynamic> body,
    String key,
  ) {
    final value = body[key];
    if (value is! List) {
      throw FormatException('The sync server omitted "$key".');
    }
    return value
        .map((item) {
          _requireObject(item, key);
          return item;
        })
        .toList()
        .cast<Map<String, dynamic>>();
  }

  static Map<String, dynamic> _indexResults(
    List<Map<String, dynamic>> results,
  ) => {
    for (final result in results)
      if (result['outboxId'] is String) result['outboxId'] as String: result,
  };

  static void _requireObject(Object? value, String name) {
    if (value is! Map<String, dynamic>) {
      throw FormatException('The sync server returned an invalid $name.');
    }
  }

  static Object? _databaseValue(Object? value, String column) {
    if (value == null) return null;
    if (_dateColumns.contains(column)) {
      final date = value is String ? DateTime.tryParse(value) : null;
      if (date == null) {
        throw FormatException('The sync server returned an invalid $column.');
      }
      return date.toUtc().millisecondsSinceEpoch ~/ 1000;
    }
    if (_booleanColumns.contains(column)) return value == true ? 1 : 0;
    return value;
  }

  static DateTime? _syncTimestamp(Object? value) {
    if (value is String) return DateTime.tryParse(value);
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true);
    }
    return null;
  }

  static bool _sameProductContent(
    Map<String, dynamic> local,
    Map<String, dynamic> server,
  ) {
    for (final field in [
      'id',
      'shop_id',
      'category_id',
      'name',
      'base_stock_unit',
      'reorder_threshold',
      'active',
      'deleted_at',
    ]) {
      if (local[field] != server[field]) return false;
    }
    for (final field in ['created_at', 'updated_at']) {
      final localDate = _syncTimestamp(local[field]);
      final serverDate = _syncTimestamp(server[field]);
      if (localDate == null || serverDate == null) {
        if (local[field] != server[field]) return false;
      } else if (!localDate.isAtSameMomentAs(serverDate)) {
        return false;
      }
    }
    return true;
  }

  static const _dateColumns = {
    'created_at',
    'updated_at',
    'deleted_at',
    'sold_at',
    'received_at',
    'expiry_date',
    'paid_at',
    'occurred_at',
  };

  static const _booleanColumns = {
    'active',
    'is_default_for_sale',
    'is_default_for_purchase',
  };

  static const _recordColumns = <String, List<String>>{
    'categories': [
      'id',
      'shop_id',
      'name',
      'created_at',
      'updated_at',
      'deleted_at',
    ],
    'products': [
      'id',
      'shop_id',
      'category_id',
      'name',
      'base_stock_unit',
      'reorder_threshold',
      'active',
      'created_at',
      'updated_at',
      'deleted_at',
    ],
    'product_units': [
      'id',
      'product_id',
      'label',
      'unit_type',
      'quantity_in_stock_units',
      'selling_price_santim',
      'unit_role',
      'is_default_for_sale',
      'is_default_for_purchase',
      'created_at',
      'updated_at',
    ],
    'stock_batches': [
      'id',
      'product_id',
      'received_at',
      'expiry_date',
      'received_quantity',
      'purchase_cost_santim_per_stock_unit',
      'created_at',
    ],
    'customers': [
      'id',
      'shop_id',
      'name',
      'phone',
      'created_at',
      'updated_at',
      'deleted_at',
    ],
    'sales': [
      'id',
      'shop_id',
      'sold_at',
      'user_id',
      'payment_method',
      'customer_id',
      'created_at',
    ],
    'sale_items': [
      'id',
      'sale_id',
      'product_id',
      'product_name_snapshot',
      'unit_label_snapshot',
      'quantity_in_base_units',
      'quantity_per_sale_unit_at_sale',
      'selling_price_santim_at_sale',
      'cost_price_santim_at_sale',
      'created_at',
    ],
    'stock_movements': [
      'id',
      'product_id',
      'batch_id',
      'movement_type',
      'quantity_delta',
      'occurred_at',
      'user_id',
      'related_sale_id',
      'related_sale_item_id',
      'note',
      'created_at',
    ],
    'payments': [
      'id',
      'customer_id',
      'amount_santim',
      'paid_at',
      'user_id',
      'payment_method',
      'note',
      'created_at',
    ],
  };
}

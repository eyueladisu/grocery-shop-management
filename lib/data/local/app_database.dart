import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:ohana/data/local/sync_triggers.dart';

part 'app_database.g.dart';

const _uuid = Uuid();

DateTime _now() => DateTime.now();

String _demoId(String key) => _uuid.v5(Namespace.url.value, 'ohana-demo:$key');

class Shops extends Table {
  @override
  String get tableName => 'shops';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get name => text()();
  TextColumn get currencyCode => text().withDefault(const Constant('ETB'))();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Users extends Table {
  @override
  String get tableName => 'users';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get shopId => text().references(Shops, #id)();
  TextColumn get displayName => text()();
  TextColumn get phone => text()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Categories extends Table {
  @override
  String get tableName => 'categories';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get shopId => text().references(Shops, #id)();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Products extends Table {
  @override
  String get tableName => 'products';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get shopId => text().references(Shops, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get name => text()();
  TextColumn get baseStockUnit => text()();
  IntColumn get reorderThreshold => integer()();
  TextColumn get imagePath => text().nullable()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProductUnits extends Table {
  @override
  String get tableName => 'product_units';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get label => text()();
  TextColumn get unitType => text()();
  IntColumn get quantityInStockUnits => integer()();
  IntColumn get sellingPriceSantim => integer().nullable()();
  TextColumn get unitRole => text()();
  BoolColumn get isDefaultForSale =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isDefaultForPurchase =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StockBatches extends Table {
  @override
  String get tableName => 'stock_batches';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get productId => text().references(Products, #id)();
  DateTimeColumn get receivedAt => dateTime()();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  IntColumn get receivedQuantity => integer()();
  IntColumn get purchaseCostSantimPerStockUnit => integer()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Customers extends Table {
  @override
  String get tableName => 'customers';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get shopId => text().references(Shops, #id)();
  TextColumn get name => text()();
  TextColumn get phone => text()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Sales extends Table {
  @override
  String get tableName => 'sales';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get shopId => text().references(Shops, #id)();
  DateTimeColumn get soldAt => dateTime()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get paymentMethod => text()();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SaleItems extends Table {
  @override
  String get tableName => 'sale_items';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get productId => text().nullable().references(Products, #id)();
  TextColumn get productNameSnapshot => text()();
  TextColumn get unitLabelSnapshot => text()();
  IntColumn get quantityInBaseUnits => integer()();
  IntColumn get quantityPerSaleUnitAtSale => integer()();
  IntColumn get sellingPriceSantimAtSale => integer()();
  IntColumn get costPriceSantimAtSale => integer()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Payments extends Table {
  @override
  String get tableName => 'payments';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get customerId => text().references(Customers, #id)();
  IntColumn get amountSantim => integer()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StockMovements extends Table {
  @override
  String get tableName => 'stock_movements';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get batchId => text().nullable().references(StockBatches, #id)();
  TextColumn get movementType => text()();
  IntColumn get quantityDelta => integer()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get relatedSaleId => text().nullable().references(Sales, #id)();
  TextColumn get relatedSaleItemId =>
      text().nullable().references(SaleItems, #id)();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncOutbox extends Table {
  @override
  String get tableName => 'sync_outbox';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get recordType => text()();
  TextColumn get recordId => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SyncState extends Table {
  @override
  String get tableName => 'sync_state';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get deviceId => text().unique()();
  DateTimeColumn get lastSuccessfulSyncAt => dateTime().nullable()();
  TextColumn get serverCursor => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class _DemoProduct {
  const _DemoProduct({
    required this.name,
    required this.category,
    required this.sellingUnitType,
    required this.sellingUnitLabel,
    required this.stockUnitLabel,
    required this.baseStockUnit,
    required this.stockUnitQuantity,
    required this.saleUnitQuantity,
    required this.costSantim,
    required this.priceSantim,
    required this.stockQuantity,
    required this.threshold,
    this.expiryDate,
    this.additionalSaleUnits = const [],
  });

  final String name;
  final String category;
  final String sellingUnitType;
  final String sellingUnitLabel;
  final String stockUnitLabel;
  final String baseStockUnit;
  final int stockUnitQuantity;
  final int saleUnitQuantity;
  final int costSantim;
  final int priceSantim;
  final int stockQuantity;
  final int threshold;
  final DateTime? expiryDate;
  final List<_DemoSaleUnit> additionalSaleUnits;
}

class _DemoSaleUnit {
  const _DemoSaleUnit({
    required this.label,
    required this.unitType,
    required this.quantityInStockUnits,
    required this.priceSantim,
  });

  final String label;
  final String unitType;
  final int quantityInStockUnits;
  final int priceSantim;
}

@DriftDatabase(
  tables: [
    Shops,
    Users,
    Categories,
    Products,
    ProductUnits,
    StockBatches,
    Customers,
    Sales,
    SaleItems,
    Payments,
    StockMovements,
    SyncOutbox,
    SyncState,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'ohana'));

  AppDatabase.forTesting(super.executor);

  Future<void> bindLocalShopToServer({
    required String serverShopId,
    required String serverShopName,
  }) async {
    await transaction(() async {
      final localShop = await select(shops).getSingleOrNull();
      final now = DateTime.now();
      if (localShop == null) {
        await into(shops).insert(
          ShopsCompanion.insert(
            id: Value(serverShopId),
            name: serverShopName,
            updatedAt: Value(now),
          ),
        );
        return;
      }

      if (localShop.id != serverShopId) {
        final serverShop = await (select(
          shops,
        )..where((shop) => shop.id.equals(serverShopId))).getSingleOrNull();
        if (serverShop == null) {
          await into(shops).insert(
            ShopsCompanion.insert(
              id: Value(serverShopId),
              name: serverShopName,
              currencyCode: Value(localShop.currencyCode),
              createdAt: Value(localShop.createdAt),
              updatedAt: Value(now),
            ),
          );
        } else {
          await (update(
            shops,
          )..where((shop) => shop.id.equals(serverShopId))).write(
            ShopsCompanion(name: Value(serverShopName), updatedAt: Value(now)),
          );
        }

        await (update(users)..where((row) => row.shopId.equals(localShop.id)))
            .write(UsersCompanion(shopId: Value(serverShopId)));
        await (update(categories)
              ..where((row) => row.shopId.equals(localShop.id)))
            .write(CategoriesCompanion(shopId: Value(serverShopId)));
        await (update(products)
              ..where((row) => row.shopId.equals(localShop.id)))
            .write(ProductsCompanion(shopId: Value(serverShopId)));
        await (update(customers)
              ..where((row) => row.shopId.equals(localShop.id)))
            .write(CustomersCompanion(shopId: Value(serverShopId)));
        await (update(sales)..where((row) => row.shopId.equals(localShop.id)))
            .write(SalesCompanion(shopId: Value(serverShopId)));
        for (final tableName in syncTrackedTables) {
          await customStatement('UPDATE $tableName SET id = id');
        }
        await (delete(
          shops,
        )..where((shop) => shop.id.equals(localShop.id))).go();
      } else {
        await (update(
          shops,
        )..where((shop) => shop.id.equals(serverShopId))).write(
          ShopsCompanion(name: Value(serverShopName), updatedAt: Value(now)),
        );
      }
    });
  }

  Future<void> seedDemoDataIfEmpty() async {
    await transaction(() async {
      final existingState = await select(syncState).getSingleOrNull();
      final stateId = existingState?.id ?? _uuid.v4();
      if (existingState == null) {
        await into(syncState).insert(
          SyncStateCompanion.insert(id: Value(stateId), deviceId: _uuid.v4()),
        );
      }

      final existingShops = await select(shops).get();
      if (existingShops.isNotEmpty) {
        // await _seedDemoCustomersIfEmpty(existingShops.first.id);
        return;
      }

      final shopId = _demoId('shop');
      await into(shops).insert(
        ShopsCompanion.insert(id: Value(shopId), name: 'Ohana Mini Market'),
      );

      const categoryNames = [
        'Beverages',
        'Dairy',
        'Bakery',
        'Snacks',
        'Grains',
        'Household',
      ];
      final categoryIds = <String, String>{};
      for (final name in categoryNames) {
        final id = _demoId('category:$name');
        categoryIds[name] = id;
        await into(categories).insert(
          CategoriesCompanion.insert(id: Value(id), shopId: shopId, name: name),
        );
      }
return;
      final now = DateTime.now();
      final userId = _demoId('user');
      final demoProducts = [
        _DemoProduct(
          name: 'Ambo Water 1L',
          category: 'Beverages',
          sellingUnitType: 'volume',
          sellingUnitLabel: 'Volume (1L bottle)',
          stockUnitLabel: 'bottles',
          baseStockUnit: 'millilitre',
          stockUnitQuantity: 1000,
          saleUnitQuantity: 1000,
          costSantim: 3200,
          priceSantim: 4500,
          stockQuantity: 24000,
          threshold: 8000,
          expiryDate: DateTime(2027, 3, 15),
          additionalSaleUnits: [
            _DemoSaleUnit(
              label: 'Pack (12 bottles)',
              unitType: 'volume',
              quantityInStockUnits: 12000,
              priceSantim: 51000,
            ),
          ],
        ),
        _DemoProduct(
          name: 'Coca-Cola 500ml',
          category: 'Beverages',
          sellingUnitType: 'volume',
          sellingUnitLabel: 'Volume (500ml bottle)',
          stockUnitLabel: 'bottles',
          baseStockUnit: 'millilitre',
          stockUnitQuantity: 500,
          saleUnitQuantity: 500,
          costSantim: 4000,
          priceSantim: 5500,
          stockQuantity: 9000,
          threshold: 3000,
          expiryDate: DateTime(2027, 2, 20),
          additionalSaleUnits: [
            _DemoSaleUnit(
              label: 'Pack (24 bottles)',
              unitType: 'volume',
              quantityInStockUnits: 12000,
              priceSantim: 126000,
            ),
          ],
        ),
        _DemoProduct(
          name: 'Fanta 500ml',
          category: 'Beverages',
          sellingUnitType: 'volume',
          sellingUnitLabel: 'Volume (500ml bottle)',
          stockUnitLabel: 'bottles',
          baseStockUnit: 'millilitre',
          stockUnitQuantity: 500,
          saleUnitQuantity: 500,
          costSantim: 4000,
          priceSantim: 5500,
          stockQuantity: 6000,
          threshold: 3000,
          expiryDate: DateTime(2027, 4, 12),
        ),
        _DemoProduct(
          name: 'Fresh Milk 1L',
          category: 'Dairy',
          sellingUnitType: 'volume',
          sellingUnitLabel: 'Volume (1L bottle)',
          stockUnitLabel: 'bottles',
          baseStockUnit: 'millilitre',
          stockUnitQuantity: 1000,
          saleUnitQuantity: 1000,
          costSantim: 9500,
          priceSantim: 12000,
          stockQuantity: 3000,
          threshold: 5000,
          expiryDate: DateTime(2026, 12, 25),
        ),
        _DemoProduct(
          name: 'Macaroni 500g',
          category: 'Grains',
          sellingUnitType: 'pack',
          sellingUnitLabel: 'Pack (500g)',
          stockUnitLabel: 'packs',
          baseStockUnit: 'pack',
          stockUnitQuantity: 1,
          saleUnitQuantity: 1,
          costSantim: 6800,
          priceSantim: 8500,
          stockQuantity: 30,
          threshold: 10,
          expiryDate: DateTime(2027, 8, 10),
          additionalSaleUnits: [
            _DemoSaleUnit(
              label: 'Carton (20 packs)',
              unitType: 'pack',
              quantityInStockUnits: 20,
              priceSantim: 162000,
            ),
          ],
        ),
        _DemoProduct(
          name: 'Omo Detergent 500g',
          category: 'Household',
          sellingUnitType: 'pack',
          sellingUnitLabel: 'Pack (500g)',
          stockUnitLabel: 'packs',
          baseStockUnit: 'pack',
          stockUnitQuantity: 1,
          saleUnitQuantity: 1,
          costSantim: 11200,
          priceSantim: 14000,
          stockQuantity: 0,
          threshold: 5,
        ),
        _DemoProduct(
          name: 'Sliced White Bread',
          category: 'Bakery',
          sellingUnitType: 'piece',
          sellingUnitLabel: 'Piece (Loaf)',
          stockUnitLabel: 'loaves',
          baseStockUnit: 'piece',
          stockUnitQuantity: 1,
          saleUnitQuantity: 1,
          costSantim: 5000,
          priceSantim: 6500,
          stockQuantity: 4,
          threshold: 5,
          expiryDate: DateTime(2026, 12, 20),
        ),
        _DemoProduct(
          name: 'Sugar',
          category: 'Grains',
          sellingUnitType: 'weight',
          sellingUnitLabel: 'Weight (kg)',
          stockUnitLabel: 'kg',
          baseStockUnit: 'gram',
          stockUnitQuantity: 1000,
          saleUnitQuantity: 1000,
          costSantim: 7800,
          priceSantim: 9500,
          stockQuantity: 15000,
          threshold: 5000,
          additionalSaleUnits: [
            _DemoSaleUnit(
              label: '500 g',
              unitType: 'weight',
              quantityInStockUnits: 500,
              priceSantim: 4800,
            ),
          ],
        ),
        _DemoProduct(
          name: 'Sunflower Crisps',
          category: 'Snacks',
          sellingUnitType: 'singleFromPack',
          sellingUnitLabel: 'Single item from a pack (12/pack)',
          stockUnitLabel: 'packs',
          baseStockUnit: 'piece',
          stockUnitQuantity: 12,
          saleUnitQuantity: 1,
          costSantim: 2400,
          priceSantim: 3500,
          stockQuantity: 240,
          threshold: 72,
          expiryDate: DateTime(2027, 5, 5),
          additionalSaleUnits: [
            _DemoSaleUnit(
              label: 'Single pack',
              unitType: 'singleFromPack',
              quantityInStockUnits: 12,
              priceSantim: 3500,
            ),
            _DemoSaleUnit(
              label: 'Box (10 packs)',
              unitType: 'singleFromPack',
              quantityInStockUnits: 120,
              priceSantim: 32000,
            ),
          ],
        ),
        _DemoProduct(
          name: 'Yoghurt 250g',
          category: 'Dairy',
          sellingUnitType: 'piece',
          sellingUnitLabel: 'Piece (250g cup)',
          stockUnitLabel: 'cups',
          baseStockUnit: 'piece',
          stockUnitQuantity: 1,
          saleUnitQuantity: 1,
          costSantim: 5500,
          priceSantim: 7500,
          stockQuantity: 9,
          threshold: 4,
          expiryDate: DateTime(2026, 12, 26),
        ),
      ];

      for (final demo in demoProducts) {
        final productId = _demoId('product:${demo.name}');
        final categoryId = categoryIds[demo.category]!;
        await into(products).insert(
          ProductsCompanion.insert(
            id: Value(productId),
            shopId: shopId,
            categoryId: Value(categoryId),
            name: demo.name,
            baseStockUnit: demo.baseStockUnit,
            reorderThreshold: demo.threshold,
          ),
        );
        await into(productUnits).insert(
          ProductUnitsCompanion.insert(
            id: Value(_demoId('unit:${demo.name}:stock')),
            productId: productId,
            label: demo.stockUnitLabel,
            unitType: demo.sellingUnitType,
            quantityInStockUnits: demo.stockUnitQuantity,
            unitRole: 'stock',
          ),
        );
        await into(productUnits).insert(
          ProductUnitsCompanion.insert(
            id: Value(_demoId('unit:${demo.name}:default-sale')),
            productId: productId,
            label: demo.sellingUnitLabel,
            unitType: demo.sellingUnitType,
            quantityInStockUnits: demo.saleUnitQuantity,
            sellingPriceSantim: Value(demo.priceSantim),
            unitRole: 'sale',
            isDefaultForSale: const Value(true),
          ),
        );
        for (var index = 0; index < demo.additionalSaleUnits.length; index++) {
          final unit = demo.additionalSaleUnits[index];
          await into(productUnits).insert(
            ProductUnitsCompanion.insert(
              id: Value(_demoId('unit:${demo.name}:sale:$index')),
              productId: productId,
              label: unit.label,
              unitType: unit.unitType,
              quantityInStockUnits: unit.quantityInStockUnits,
              sellingPriceSantim: Value(unit.priceSantim),
              unitRole: 'sale',
            ),
          );
        }

        final batchId = _demoId('batch:${demo.name}');
        await into(stockBatches).insert(
          StockBatchesCompanion.insert(
            id: Value(batchId),
            productId: productId,
            receivedAt: now,
            expiryDate: Value(demo.expiryDate),
            receivedQuantity: demo.stockQuantity,
            purchaseCostSantimPerStockUnit: demo.costSantim,
          ),
        );
        if (demo.stockQuantity > 0) {
          await into(stockMovements).insert(
            StockMovementsCompanion.insert(
              id: Value(_demoId('opening-stock:${demo.name}')),
              productId: productId,
              batchId: Value(batchId),
              movementType: 'opening_balance',
              quantityDelta: demo.stockQuantity,
              occurredAt: now,
              userId: userId,
              note: const Value('First-launch demo stock'),
            ),
          );
        }
      }
    });
  }

  Future<void> _cleanupDemoData() async {
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS demo_cleanup_state (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          completed INTEGER NOT NULL
        )
      ''');
      final completed = await customSelect(
        'SELECT completed FROM demo_cleanup_state WHERE id = 1',
      ).getSingleOrNull();
      if (completed?.read<int>('completed') == 1) return;

      await transaction(() async {
        await customStatement('PRAGMA defer_foreign_keys = ON');
        final saleIds = [
          '39eb7b65-17ce-4d06-8c71-375b68052924',
          'c00b7331-18ea-4324-ad9a-b963fe7bc8ae',
        ];
        final customerIds = [
          '4ed167d0-afb9-599b-a6eb-cd16b0205c97',
          'be0183c5-2731-5558-9ba0-07c0dc42396c',
          '4582c159-08e6-586a-8d2b-795abf9efe93',
        ];
        final itemIds = await customSelect(
          'SELECT id FROM sale_items WHERE sale_id IN (?, ?)',
          variables: [
            Variable.withString(saleIds[0]),
            Variable.withString(saleIds[1]),
          ],
        ).get();
        await customStatement(
          'DELETE FROM sale_items WHERE sale_id IN (?, ?)',
          saleIds,
        );
        await customStatement(
          'DELETE FROM sales WHERE id IN (?, ?)',
          saleIds,
        );

        final movementColumns = await customSelect(
          "PRAGMA table_info('stock_movements')",
        ).get();
        final columns = movementColumns
            .map((row) => row.read<String>('name'))
            .toSet();
        final links = <String>[];
        final variables = <Object?>[];
        if (columns.contains('related_sale_id')) {
          links.add('related_sale_id IN (?, ?)');
          variables.addAll(saleIds);
        }
        if (columns.contains('related_sale_item_id') && itemIds.isNotEmpty) {
          final itemPlaceholders = List.filled(itemIds.length, '?').join(', ');
          links.add('related_sale_item_id IN ($itemPlaceholders)');
          variables.addAll(
            itemIds.map((row) => row.read<String>('id')),
          );
        }
        if (links.isNotEmpty) {
          await customStatement(
            'DELETE FROM stock_movements WHERE ${links.join(' OR ')}',
            variables,
          );
        }

        final customerPlaceholders = List.filled(customerIds.length, '?').join(', ');
        await customStatement(
          'DELETE FROM payments WHERE customer_id IN ($customerPlaceholders)',
          customerIds,
        );
        await customStatement(
          'DELETE FROM customers WHERE id IN ($customerPlaceholders)',
          customerIds,
        );
        await customStatement(
          'INSERT OR REPLACE INTO demo_cleanup_state (id, completed) VALUES (1, 1)',
        );
      });
    } catch (_) {
      // Startup must continue if cleanup is unavailable; a later open retries it.
    }
  }

  Future<void> _seedDemoCustomersIfEmpty(String shopId) async {
    final existing = await (select(
      customers,
    )..where((customer) => customer.shopId.equals(shopId))).get();
    if (existing.isNotEmpty) return;

    const demoCustomers = [
      ('Ohana Kebede', '+251 91 234 5678'),
      ('Tigist Haile', '+251 92 881 4410'),
      ('Mekonnen Tadesse', '+251 91 109 3321'),
    ];
    for (final (name, phone) in demoCustomers) {
      await into(customers).insert(
        CustomersCompanion.insert(
          id: Value(_demoId('customer:$phone')),
          shopId: shopId,
          name: name,
          phone: phone,
        ),
      );
    }
  }

  Future<void> _createProductImageSyncTables({
    required bool queueExistingImages,
  }) async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS product_image_outbox (
        product_id TEXT PRIMARY KEY NOT NULL,
        action TEXT NOT NULL CHECK (action IN ('upload', 'delete')),
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS product_image_inbox (
        cursor INTEGER PRIMARY KEY NOT NULL,
        product_id TEXT NOT NULL,
        deleted INTEGER NOT NULL CHECK (deleted IN (0, 1))
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS product_image_sync_state (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        server_cursor INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await customStatement(
      'INSERT OR IGNORE INTO product_image_sync_state (id, server_cursor) VALUES (1, 0)',
    );
    if (queueExistingImages) {
      await customStatement('''
        INSERT OR IGNORE INTO product_image_outbox (product_id, action, updated_at)
        SELECT id, 'upload', CAST(strftime('%s', 'now') AS INTEGER) * 1000000
        FROM products WHERE image_path IS NOT NULL
      ''');
    }
  }

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
      await customStatement(
        'ALTER TABLE products ADD COLUMN server_revision INTEGER NOT NULL DEFAULT 0',
      );
      await customStatement(
        'ALTER TABLE sync_state ADD COLUMN suppress_outbox INTEGER NOT NULL DEFAULT 0',
      );
      await _createProductImageSyncTables(queueExistingImages: false);
      for (final statement in syncTriggerStatements) {
        await customStatement(statement);
      }
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      if (from < 2) {
        await customStatement(
          'ALTER TABLE products ADD COLUMN server_revision INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'ALTER TABLE sync_state ADD COLUMN suppress_outbox INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (from < 3) {
        await customStatement(
          'ALTER TABLE products ADD COLUMN image_path TEXT',
        );
      }
      if (from < 4) {
        await _createProductImageSyncTables(queueExistingImages: true);
      }
      for (final statement in syncTriggerStatements) {
        await customStatement(statement);
      }
      if (from < 2) {
        await customStatement('UPDATE sync_state SET suppress_outbox = 1');
        try {
          for (final tableName in syncTrackedTables) {
            await customStatement('UPDATE $tableName SET id = id');
          }
        } finally {
          await customStatement('UPDATE sync_state SET suppress_outbox = 0');
        }
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

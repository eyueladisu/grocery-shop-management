import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';

const _uuid = Uuid();

DateTime _now() => DateTime.now();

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

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) => migrator.createAll(),
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

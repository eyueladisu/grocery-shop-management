import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:uuid/uuid.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('seeds demo inventory once with stock in base units', () async {
    await database.seedDemoDataIfEmpty();
    await database.seedDemoDataIfEmpty();

    expect(await database.select(database.shops).get(), hasLength(1));
    expect(await database.select(database.users).get(), hasLength(1));
    expect(await database.select(database.categories).get(), hasLength(6));
    expect(await database.select(database.products).get(), hasLength(10));

    final sugar = await (database.select(
      database.products,
    )..where((row) => row.name.equals('Sugar'))).getSingle();
    final movements = await (database.select(
      database.stockMovements,
    )..where((row) => row.productId.equals(sugar.id))).get();
    final stockUnit =
        await (database.select(database.productUnits)..where(
              (row) =>
                  row.productId.equals(sugar.id) & row.unitRole.equals('stock'),
            ))
            .getSingle();

    expect(sugar.baseStockUnit, 'gram');
    expect(
      movements.fold<int>(0, (total, row) => total + row.quantityDelta),
      15000,
    );
    expect(stockUnit.quantityInStockUnits, 1000);

    final water = await (database.select(
      database.products,
    )..where((row) => row.name.equals('Ambo Water 1L'))).getSingle();
    final waterMovements = await (database.select(
      database.stockMovements,
    )..where((row) => row.productId.equals(water.id))).get();
    expect(water.baseStockUnit, 'millilitre');
    expect(
      waterMovements.fold<int>(0, (total, row) => total + row.quantityDelta),
      24000,
    );

    final secondPhone = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(secondPhone.close);
    await secondPhone.seedDemoDataIfEmpty();
    expect(
      (await secondPhone.select(secondPhone.shops).getSingle()).id,
      (await database.select(database.shops).getSingle()).id,
    );
    final secondPhoneProducts = await secondPhone
        .select(secondPhone.products)
        .get();
    expect(
      secondPhoneProducts.map((product) => product.id).toSet(),
      (await database.select(database.products).get())
          .map((product) => product.id)
          .toSet(),
    );
    expect(await database.select(database.syncOutbox).get(), isNotEmpty);
  });

  test('saves and reads shop, product, sale, and sync data', () async {
    final userId = const Uuid().v4();
    final productId = const Uuid().v4();
    final batchId = const Uuid().v4();
    final customerId = const Uuid().v4();
    final saleId = const Uuid().v4();
    final saleItemId = const Uuid().v4();
    final deviceId = const Uuid().v4();
    final occurredAt = DateTime.utc(2026, 12, 25, 9);

    await database
        .into(database.shops)
        .insert(ShopsCompanion.insert(name: 'Test Shop'));
    final shop = await database.select(database.shops).getSingle();

    await database
        .into(database.users)
        .insert(
          UsersCompanion.insert(
            id: Value(userId),
            shopId: shop.id,
            displayName: 'Test User',
            phone: '+251900000000',
          ),
        );
    await database
        .into(database.categories)
        .insert(CategoriesCompanion.insert(shopId: shop.id, name: 'Food'));
    final category = await database.select(database.categories).getSingle();

    await database
        .into(database.products)
        .insert(
          ProductsCompanion.insert(
            id: Value(productId),
            shopId: shop.id,
            categoryId: Value(category.id),
            name: 'Sugar',
            baseStockUnit: 'gram',
            reorderThreshold: 1000,
          ),
        );
    await database
        .into(database.productUnits)
        .insert(
          ProductUnitsCompanion.insert(
            productId: productId,
            label: 'kg',
            unitType: 'weight',
            quantityInStockUnits: 1000,
            sellingPriceSantim: const Value(2500),
            unitRole: 'sale',
            isDefaultForSale: const Value(true),
          ),
        );
    await database
        .into(database.stockBatches)
        .insert(
          StockBatchesCompanion.insert(
            id: Value(batchId),
            productId: productId,
            receivedAt: occurredAt,
            expiryDate: Value(DateTime.utc(2027, 12, 25)),
            receivedQuantity: 5000,
            purchaseCostSantimPerStockUnit: 1800,
          ),
        );
    await database
        .into(database.customers)
        .insert(
          CustomersCompanion.insert(
            id: Value(customerId),
            shopId: shop.id,
            name: 'Test Customer',
            phone: '+251911111111',
          ),
        );
    await database
        .into(database.sales)
        .insert(
          SalesCompanion.insert(
            id: Value(saleId),
            shopId: shop.id,
            soldAt: occurredAt,
            userId: userId,
            paymentMethod: 'credit',
            customerId: Value(customerId),
          ),
        );
    await database
        .into(database.saleItems)
        .insert(
          SaleItemsCompanion.insert(
            id: Value(saleItemId),
            saleId: saleId,
            productId: Value(productId),
            productNameSnapshot: 'Sugar',
            unitLabelSnapshot: 'kg',
            quantityInBaseUnits: 500,
            quantityPerSaleUnitAtSale: 1000,
            sellingPriceSantimAtSale: 2500,
            costPriceSantimAtSale: 1800,
          ),
        );
    await database
        .into(database.payments)
        .insert(
          PaymentsCompanion.insert(
            customerId: customerId,
            amountSantim: 250,
            paidAt: occurredAt,
            userId: userId,
          ),
        );
    await database
        .into(database.stockMovements)
        .insert(
          StockMovementsCompanion.insert(
            productId: productId,
            batchId: Value(batchId),
            movementType: 'sale',
            quantityDelta: -500,
            occurredAt: occurredAt,
            userId: userId,
            relatedSaleId: Value(saleId),
            relatedSaleItemId: Value(saleItemId),
          ),
        );
    await database
        .into(database.syncState)
        .insert(SyncStateCompanion.insert(deviceId: deviceId));

    final storedUnit = await (database.select(
      database.productUnits,
    )..where((row) => row.productId.equals(productId))).getSingle();
    final storedBatch = await (database.select(
      database.stockBatches,
    )..where((row) => row.id.equals(batchId))).getSingle();
    final storedSaleItem = await (database.select(
      database.saleItems,
    )..where((row) => row.id.equals(saleItemId))).getSingle();
    final storedPayment = await database.select(database.payments).getSingle();
    final storedMovement = await database
        .select(database.stockMovements)
        .getSingle();
    final storedOutbox =
        await (database.select(database.syncOutbox)..where(
              (row) =>
                  row.recordId.equals(saleId) & row.recordType.equals('sales'),
            ))
            .getSingle();
    final storedSyncState = await database
        .select(database.syncState)
        .getSingle();

    expect(shop.currencyCode, 'ETB');
    expect(
      shop.id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(storedUnit.sellingPriceSantim, 2500);
    expect(storedBatch.expiryDate!.toUtc(), DateTime.utc(2027, 12, 25));
    expect(storedBatch.purchaseCostSantimPerStockUnit, 1800);
    expect(storedSaleItem.quantityInBaseUnits, 500);
    expect(storedSaleItem.sellingPriceSantimAtSale, 2500);
    expect(storedSaleItem.costPriceSantimAtSale, 1800);
    expect(storedPayment.amountSantim, 250);
    expect(storedMovement.quantityDelta, -500);
    expect(storedOutbox.operation, 'upsert');
    expect(storedSyncState.deviceId, deviceId);
  });
}

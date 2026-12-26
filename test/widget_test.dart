import 'package:drift/drift.dart' hide Column;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/main.dart';
import 'package:ohana/features/auth/presentation/screens/login_page.dart';
import 'package:ohana/features/credit/presentation/screens/credit_screen.dart';
import 'package:ohana/features/home/presentation/screens/home_page.dart';
import 'package:ohana/features/products/presentation/screens/products_screen.dart';
import 'package:ohana/features/reports/presentation/screens/reports_screen.dart';
import 'package:ohana/features/sales/presentation/screens/sell_screen.dart';

void main() {
  Future<AppDatabase> createSeededDatabase() async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedDemoDataIfEmpty();
    return database;
  }

  Future<String> addCreditSale(
    AppDatabase database,
    String customerId,
    int amountSantim,
  ) async {
    final shop = await database.select(database.shops).getSingle();
    final user = await database.select(database.users).getSingle();
    final now = DateTime.now();
    final sale = await database
        .into(database.sales)
        .insertReturning(
          SalesCompanion.insert(
            shopId: shop.id,
            soldAt: now,
            userId: user.id,
            paymentMethod: 'credit',
            customerId: Value(customerId),
          ),
        );
    await database
        .into(database.saleItems)
        .insert(
          SaleItemsCompanion.insert(
            saleId: sale.id,
            productNameSnapshot: 'Test Grocery',
            unitLabelSnapshot: 'piece',
            quantityInBaseUnits: 1,
            quantityPerSaleUnitAtSale: 1,
            sellingPriceSantimAtSale: amountSantim,
            costPriceSantimAtSale: 0,
          ),
        );
    return sale.id;
  }

  Future<String> addReportSale(
    AppDatabase database, {
    required DateTime soldAt,
    required String productName,
    required int quantity,
    required int sellingPriceSantim,
    required int costPriceSantim,
    String paymentMethod = 'cash',
  }) async {
    final shop = await database.select(database.shops).getSingle();
    final user = await database.select(database.users).getSingle();
    final customer = paymentMethod == 'credit'
        ? await (database.select(
            database.customers,
          )..where((row) => row.name.equals('Abebe Kebede'))).getSingle()
        : null;
    final sale = await database
        .into(database.sales)
        .insertReturning(
          SalesCompanion.insert(
            shopId: shop.id,
            soldAt: soldAt,
            userId: user.id,
            paymentMethod: paymentMethod,
            customerId: Value(customer?.id),
          ),
        );
    final product = await (database.select(
      database.products,
    )..where((row) => row.name.equals(productName))).getSingle();
    await database
        .into(database.saleItems)
        .insert(
          SaleItemsCompanion.insert(
            saleId: sale.id,
            productId: Value(product.id),
            productNameSnapshot: productName,
            unitLabelSnapshot: 'piece',
            quantityInBaseUnits: quantity,
            quantityPerSaleUnitAtSale: 1,
            sellingPriceSantimAtSale: sellingPriceSantim,
            costPriceSantimAtSale: costPriceSantim,
          ),
        );
    return sale.id;
  }

  testWidgets('home dashboard renders and sync status can be changed', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MyApp(database: database));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Abebe Mini Market'), findsOneWidget);
    expect(find.text("Today's Performance"), findsOneWidget);
    expect(find.text('No sales recorded today'), findsOneWidget);
    expect(find.text('ETB 0.00'), findsNWidgets(3));
    expect(find.text('Inventory Alerts'), findsOneWidget);
    expect(find.text('Outstanding Credit'), findsOneWidget);
    expect(find.text('Recent Sales'), findsOneWidget);
    expect(find.text('No sales recorded yet.'), findsOneWidget);

    await tester.tap(find.text('Sell'));
    await tester.pumpAndSettle();
    expect(find.byType(SellScreen), findsOneWidget);
    expect(find.text('Products').first, findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    await tester.tap(find.text('Synced'));
    await tester.pump();
    expect(find.text('Offline'), findsOneWidget);
    expect(
      find.text(
        'Locally saved transactions will synchronize when connectivity returns.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'home dashboard calculates sales, profit, credit, and recent sales',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = await createSeededDatabase();
      addTearDown(database.close);
      final now = DateTime.now();
      final customer = await (database.select(
        database.customers,
      )..where((row) => row.name.equals('Abebe Kebede'))).getSingle();
      await addReportSale(
        database,
        soldAt: now,
        productName: 'Ambo Water 1L',
        quantity: 2,
        sellingPriceSantim: 1000,
        costPriceSantim: 650,
      );
      await addReportSale(
        database,
        soldAt: now,
        productName: 'Sugar',
        quantity: 1,
        sellingPriceSantim: 1500,
        costPriceSantim: 900,
        paymentMethod: 'credit',
      );
      await addReportSale(
        database,
        soldAt: now.subtract(const Duration(days: 1)),
        productName: 'Macaroni 500g',
        quantity: 2,
        sellingPriceSantim: 1000,
        costPriceSantim: 500,
      );
      final user = await database.select(database.users).getSingle();
      await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              customerId: customer.id,
              amountSantim: 500,
              paidAt: now,
              userId: user.id,
            ),
          );

      final products =
          await (database.select(database.products)..where(
                (row) => row.active.equals(true) & row.deletedAt.isNull(),
              ))
              .get();
      final movements = await database.select(database.stockMovements).get();
      final stockByProduct = <String, int>{};
      for (final movement in movements) {
        stockByProduct.update(
          movement.productId,
          (quantity) => quantity + movement.quantityDelta,
          ifAbsent: () => movement.quantityDelta,
        );
      }
      final lowStockCount = products
          .where(
            (product) =>
                (stockByProduct[product.id] ?? 0) <= product.reorderThreshold,
          )
          .length;
      final batches = await database.select(database.stockBatches).get();
      final stockByBatch = <String, int>{};
      for (final movement in movements) {
        final batchId = movement.batchId;
        if (batchId != null) {
          stockByBatch.update(
            batchId,
            (quantity) => quantity + movement.quantityDelta,
            ifAbsent: () => movement.quantityDelta,
          );
        }
      }
      final today = DateTime(now.year, now.month, now.day);
      final expiringProductIds = <String>{};
      for (final batch in batches) {
        final expiry = batch.expiryDate?.toLocal();
        if (expiry == null) continue;
        final expiryDate = DateTime(expiry.year, expiry.month, expiry.day);
        if ((stockByBatch[batch.id] ?? batch.receivedQuantity) > 0 &&
            !expiryDate.isBefore(today) &&
            !expiryDate.isAfter(today.add(const Duration(days: 7)))) {
          expiringProductIds.add(batch.productId);
        }
      }

      await tester.pumpWidget(MaterialApp(home: HomePage(database: database)));
      await tester.pumpAndSettle();
      expect(find.text('ETB 35.00'), findsOneWidget);
      expect(find.text('ETB 13.00'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('ETB 10.00'), findsOneWidget);
      expect(
        find.text(
          '$lowStockCount ${lowStockCount == 1 ? 'product' : 'products'}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          '${expiringProductIds.length} ${expiringProductIds.length == 1 ? 'product' : 'products'}',
        ),
        findsOneWidget,
      );
      expect(find.text('Walk-in Customer'), findsWidgets);
      expect(find.text('Abebe Kebede'), findsOneWidget);
      expect(find.text('ETB 20.00'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('home dashboard refreshes when a sale is added', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MaterialApp(home: HomePage(database: database)));
    await tester.pumpAndSettle();
    expect(find.text('No sales recorded today'), findsOneWidget);

    await addReportSale(
      database,
      soldAt: DateTime.now(),
      productName: 'Ambo Water 1L',
      quantity: 1,
      sellingPriceSantim: 1200,
      costPriceSantim: 800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ETB 12.00'), findsWidgets);
    expect(find.text('1'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home shortcuts open their matching destinations', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MyApp(database: database));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductsScreen), findsOneWidget);
    expect(find.text('Add Product'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Record Payment'));
    await tester.pumpAndSettle();
    expect(find.byType(CreditScreen), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Low Stock'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Low Stock'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductsScreen), findsOneWidget);
    expect(find.text('Low Stock'), findsWidgets);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Expiring Soon'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Expiring Soon'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductsScreen), findsOneWidget);
    expect(find.text('Expiring Soon'), findsWidgets);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('View All'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('View All'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(find.text('All Sales'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'sell screen supports adding an item and completing a cash sale',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = await createSeededDatabase();
      addTearDown(database.close);
      await tester.pumpWidget(
        MaterialApp(home: SellScreen(database: database)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ambo Water 1L'));
      await tester.pumpAndSettle();
      expect(find.text('Selling Unit'), findsOneWidget);
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();

      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('ETB 45.00'), findsNWidgets(2));

      await tester.tap(find.text('View Cart'));
      await tester.pumpAndSettle();
      expect(find.text('Current Cart'), findsOneWidget);
      await tester.tap(find.text('Proceed to Checkout'));
      await tester.pumpAndSettle();

      expect(find.text('Amount Due'), findsOneWidget);
      expect(find.text('ETB 45.00'), findsOneWidget);
      await tester.tap(find.text('Complete Sale'));
      await tester.pumpAndSettle();

      expect(find.text('Sale Completed!'), findsOneWidget);
      expect(find.text('ETB 45.00'), findsOneWidget);
      final sale = await database.select(database.sales).getSingle();
      final saleItems = await (database.select(
        database.saleItems,
      )..where((item) => item.saleId.equals(sale.id))).get();
      final saleMovements = await (database.select(
        database.stockMovements,
      )..where((movement) => movement.relatedSaleId.equals(sale.id))).get();
      expect(sale.paymentMethod, 'cash');
      expect(saleItems, hasLength(1));
      expect(saleItems.single.productNameSnapshot, 'Ambo Water 1L');
      expect(saleItems.single.sellingPriceSantimAtSale, 4500);
      expect(saleItems.single.costPriceSantimAtSale, 3200);
      expect(saleMovements, hasLength(1));
      expect(saleMovements.single.quantityDelta, -1000);
      expect(saleMovements.single.batchId != null, isTrue);
    },
  );

  testWidgets('sale takes stock from the earliest-expiry batch first', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final product = await (database.select(
      database.products,
    )..where((row) => row.name.equals('Ambo Water 1L'))).getSingle();
    final user = await database.select(database.users).getSingle();
    final now = DateTime.now();
    final earlyBatch = await database
        .into(database.stockBatches)
        .insertReturning(
          StockBatchesCompanion.insert(
            productId: product.id,
            receivedAt: now,
            expiryDate: Value(DateTime(2027, 1, 15)),
            receivedQuantity: 1000,
            purchaseCostSantimPerStockUnit: 3300,
          ),
        );
    await database
        .into(database.stockMovements)
        .insert(
          StockMovementsCompanion.insert(
            productId: product.id,
            batchId: Value(earlyBatch.id),
            movementType: 'restock',
            quantityDelta: 1000,
            occurredAt: now,
            userId: user.id,
          ),
        );

    await tester.pumpWidget(MaterialApp(home: SellScreen(database: database)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ambo Water 1L'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete Sale'));
    await tester.pumpAndSettle();

    final sale = await database.select(database.sales).getSingle();
    final movement = await (database.select(
      database.stockMovements,
    )..where((row) => row.relatedSaleId.equals(sale.id))).getSingle();
    final item = await (database.select(
      database.saleItems,
    )..where((row) => row.saleId.equals(sale.id))).getSingle();
    expect(movement.batchId, earlyBatch.id);
    expect(movement.quantityDelta, -1000);
    expect(item.costPriceSantimAtSale, 3300);
  });

  testWidgets('sale rejects stock that expired after it entered the cart', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MaterialApp(home: SellScreen(database: database)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ambo Water 1L'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    final product = await (database.select(
      database.products,
    )..where((row) => row.name.equals('Ambo Water 1L'))).getSingle();
    await (database.update(
      database.stockBatches,
    )..where((batch) => batch.productId.equals(product.id))).write(
      StockBatchesCompanion(expiryDate: Value(DateTime(2026, 11, 30))),
    );

    await tester.tap(find.text('View Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete Sale'));
    await tester.pumpAndSettle();

    expect(
      find.text('Not enough unexpired stock for Ambo Water 1L.'),
      findsOneWidget,
    );
    expect(await database.select(database.sales).get(), isEmpty);
    final stock = await (database.select(
      database.stockMovements,
    )..where((movement) => movement.productId.equals(product.id))).get();
    expect(
      stock.fold<int>(0, (total, movement) => total + movement.quantityDelta),
      24000,
    );
  });

  testWidgets('sale rejects a cart that exceeds stock at checkout', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MaterialApp(home: SellScreen(database: database)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ambo Water 1L'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();

    final product = await (database.select(
      database.products,
    )..where((row) => row.name.equals('Ambo Water 1L'))).getSingle();
    final batch = await (database.select(
      database.stockBatches,
    )..where((row) => row.productId.equals(product.id))).getSingle();
    final user = await database.select(database.users).getSingle();
    await database
        .into(database.stockMovements)
        .insert(
          StockMovementsCompanion.insert(
            productId: product.id,
            batchId: Value(batch.id),
            movementType: 'adjustment',
            quantityDelta: -24000,
            occurredAt: DateTime.now(),
            userId: user.id,
          ),
        );

    await tester.tap(find.text('View Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete Sale'));
    await tester.pumpAndSettle();

    expect(
      find.text('Not enough unexpired stock for Ambo Water 1L.'),
      findsOneWidget,
    );
    expect(await database.select(database.sales).get(), isEmpty);
  });

  testWidgets('products screen filters inventory and supports restocking', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedDemoDataIfEmpty();
    addTearDown(database.close);

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductsScreen), findsOneWidget);
    expect(find.text('10 Products'), findsOneWidget);
    expect(find.text('10 items'), findsOneWidget);

    await tester.tap(find.text('Coca-Cola 500ml').first);
    await tester.pumpAndSettle();
    expect(find.text('Financial Information'), findsOneWidget);
    expect(find.text('ETB 40.00'), findsOneWidget);

    await tester.ensureVisible(find.text('Restock'));
    await tester.tap(find.text('Restock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update Stock'));
    await tester.pumpAndSettle();
    expect(find.text('30 bottles'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Back to products'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Product').first);
    await tester.pumpAndSettle();
    expect(find.text('Product Name'), findsOneWidget);
  });

  testWidgets('products screen saves new and edited products', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedDemoDataIfEmpty();
    addTearDown(database.close);

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Products').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Product').first);
    await tester.pumpAndSettle();

    Future<void> enterField(String label, String value) async {
      final labelFinder = find.text(label);
      await tester.ensureVisible(labelFinder);
      final field = find.descendant(
        of: find.ancestor(of: labelFinder, matching: find.byType(Column)).first,
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field, value);
    }

    await enterField('Product Name', 'New Demo Product');
    await enterField('Cost Price (ETB)', '50.00');
    await enterField('Selling Price (ETB)', '60.00');
    await enterField('Stock Quantity', '4');
    await enterField('Measurement Unit', 'bottles');
    await enterField('Low-Stock Alert Threshold', '2');
    await tester.ensureVisible(find.text('Save Product'));
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    var product = await (database.select(
      database.products,
    )..where((row) => row.name.equals('New Demo Product'))).getSingle();
    var saleUnit =
        await (database.select(database.productUnits)..where(
              (row) =>
                  row.productId.equals(product.id) &
                  row.unitRole.equals('sale'),
            ))
            .getSingle();
    var movements = await (database.select(
      database.stockMovements,
    )..where((row) => row.productId.equals(product.id))).get();
    expect(saleUnit.sellingPriceSantim, 6000);
    expect(
      movements.fold<int>(0, (total, row) => total + row.quantityDelta),
      4,
    );

    await tester.scrollUntilVisible(
      find.text('New Demo Product'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('New Demo Product'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit Product'));
    await tester.tap(find.text('Edit Product'));
    await tester.pumpAndSettle();

    await enterField('Product Name', 'Edited Demo Product');
    await enterField('Cost Price (ETB)', '55.00');
    await enterField('Selling Price (ETB)', '65.50');
    await enterField('Stock Quantity', '7');
    await tester.ensureVisible(find.text('Save Product'));
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    product = await (database.select(
      database.products,
    )..where((row) => row.id.equals(product.id))).getSingle();
    saleUnit =
        await (database.select(database.productUnits)..where(
              (row) =>
                  row.productId.equals(product.id) &
                  row.unitRole.equals('sale'),
            ))
            .getSingle();
    movements = await (database.select(
      database.stockMovements,
    )..where((row) => row.productId.equals(product.id))).get();
    expect(product.name, 'Edited Demo Product');
    expect(saleUnit.sellingPriceSantim, 6550);
    expect(
      movements.fold<int>(0, (total, row) => total + row.quantityDelta),
      7,
    );
  });

  testWidgets('credit ledger filters customers and opens account history', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final abebe = await (database.select(
      database.customers,
    )..where((customer) => customer.name.equals('Abebe Kebede'))).getSingle();
    await addCreditSale(database, abebe.id, 40000);
    final user = await database.select(database.users).getSingle();
    await database
        .into(database.payments)
        .insert(
          PaymentsCompanion.insert(
            customerId: abebe.id,
            amountSantim: 10000,
            paidAt: DateTime.now(),
            userId: user.id,
          ),
        );

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();

    expect(find.byType(CreditScreen), findsOneWidget);
    expect(find.text('ETB 300.00'), findsNWidgets(2));
    expect(find.text('3 customers'), findsOneWidget);

    await tester.tap(find.text('Paid off').first);
    await tester.pumpAndSettle();
    expect(find.text('Mekonnen Tadesse'), findsOneWidget);
    expect(find.text('2 customers'), findsOneWidget);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Abebe Kebede'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abebe Kebede'));
    await tester.pumpAndSettle();
    expect(find.text('Transaction History'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('+ ETB 400.00'), findsOneWidget);
    expect(find.text('− ETB 100.00'), findsOneWidget);
    expect(find.text('2 entries'), findsOneWidget);
  });

  testWidgets('credit screen records a partial payment in santim', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final abebe = await (database.select(
      database.customers,
    )..where((customer) => customer.name.equals('Abebe Kebede'))).getSingle();
    await addCreditSale(database, abebe.id, 125000);

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synced'));
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);
    expect(
      find.text(
        'Offline mode: recorded payments save on device and sync when connection returns.',
      ),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('Abebe Kebede'), findsOneWidget);
    await tester.tap(find.text('Abebe Kebede').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partial payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2.50');
    await tester.pumpAndSettle();

    expect(find.text('ETB 1,247.50'), findsOneWidget);
    await tester.tap(find.text('Confirm Payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap Again to Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Payment recorded successfully'), findsOneWidget);
    expect(find.text('ETB 2.50'), findsOneWidget);
    expect(find.text('ETB 1,247.50'), findsNWidgets(2));
    expect(find.text('Saved locally · Waiting to sync'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('ETB 1,247.50'), findsOneWidget);
    expect(find.text('Waiting to sync'), findsOneWidget);
    final savedPayments = await (database.select(
      database.payments,
    )..where((payment) => payment.customerId.equals(abebe.id))).get();
    expect(savedPayments, hasLength(1));
    expect(savedPayments.single.amountSantim, 250);
    expect(
      savedPayments.single.userId,
      (await database.select(database.users).getSingle()).id,
    );
    expect(
      savedPayments.single.paidAt.isAfter(
        DateTime.now().subtract(const Duration(minutes: 1)),
      ),
      isTrue,
    );
  });

  testWidgets('credit screen validates and adds a customer', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Customer'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Customer'));
    await tester.tap(find.text('Save Customer'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the customer name.'), findsOneWidget);
    expect(find.text('Enter the customer phone number.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'New Credit Customer',
    );
    await tester.enterText(find.byType(TextFormField).last, '+251 91 000 0000');
    await tester.ensureVisible(find.text('Save Customer'));
    await tester.tap(find.text('Save Customer'));
    await tester.pumpAndSettle();
    expect(find.text('New Credit Customer'), findsOneWidget);
    final customer = await (database.select(
      database.customers,
    )..where((row) => row.name.equals('New Credit Customer'))).getSingle();
    expect(customer.phone, '+251 91 000 0000');
  });

  testWidgets('credit payments reject zero and amounts above the balance', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final customer = await (database.select(
      database.customers,
    )..where((row) => row.name.equals('Abebe Kebede'))).getSingle();
    await addCreditSale(database, customer.id, 10000);

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abebe Kebede'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partial payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '0.00');
    await tester.tap(find.text('Confirm Payment'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid amount up to the outstanding balance.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).last, '100.01');
    await tester.tap(find.text('Confirm Payment'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid amount up to the outstanding balance.'),
      findsOneWidget,
    );
    expect(await database.select(database.payments).get(), isEmpty);
  });

  testWidgets('full payment is saved and settles the account', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final customer = await (database.select(
      database.customers,
    )..where((row) => row.name.equals('Abebe Kebede'))).getSingle();
    await addCreditSale(database, customer.id, 12500);

    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abebe Kebede'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap Again to Confirm'));
    await tester.pumpAndSettle();

    final payment = await database.select(database.payments).getSingle();
    expect(payment.customerId, customer.id);
    expect(payment.amountSantim, 12500);
    expect(find.text('ETB 0.00'), findsNWidgets(2));
    expect(find.text('Payment recorded successfully'), findsOneWidget);
  });

  testWidgets(
    'reports calculates persisted totals and builds period chart details',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = await createSeededDatabase();
      addTearDown(database.close);
      final now = DateTime.now();
      final customer = await (database.select(
        database.customers,
      )..where((row) => row.name.equals('Abebe Kebede'))).getSingle();
      await addReportSale(
        database,
        soldAt: now,
        productName: 'Ambo Water 1L',
        quantity: 2,
        sellingPriceSantim: 1000,
        costPriceSantim: 650,
      );
      await addReportSale(
        database,
        soldAt: now,
        productName: 'Sugar',
        quantity: 1,
        sellingPriceSantim: 1500,
        costPriceSantim: 900,
        paymentMethod: 'credit',
      );
      await addReportSale(
        database,
        soldAt: now.subtract(const Duration(days: 15)),
        productName: 'Macaroni 500g',
        quantity: 5,
        sellingPriceSantim: 1000,
        costPriceSantim: 500,
      );
      final user = await database.select(database.users).getSingle();
      await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              customerId: customer.id,
              amountSantim: 500,
              paidAt: now,
              userId: user.id,
            ),
          );

      await tester.pumpWidget(MyApp(database: database));
      await tester.tap(find.text('Reports').last);
      await tester.pumpAndSettle();

      expect(find.byType(ReportsScreen), findsOneWidget);
      expect(find.text('ETB 35.00'), findsOneWidget);
      expect(find.text('ETB 13.00'), findsOneWidget);
      expect(find.text('2 transactions'), findsOneWidget);
      expect(find.textContaining('ETB 20.00'), findsWidgets);
      expect(find.text('Payment Breakdown'), findsOneWidget);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('ETB 35.00'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(find.text('ETB 35.00'), findsOneWidget);
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(find.text('ETB 85.00'), findsOneWidget);
      final weekTwoBar = find.bySemanticsLabel(
        'W2: Sales ETB 50.00, Profit ETB 25.00',
      );
      await tester.scrollUntilVisible(
        weekTwoBar,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(weekTwoBar);
      await tester.pumpAndSettle();
      expect(
        find.text('W2 — Sales: ETB 50.00 · Profit: ETB 25.00'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Top-Selling Products'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Top-Selling Products'), findsOneWidget);
      expect(find.textContaining('Ambo Water 1L'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Expired Stock Losses'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Expired Stock Losses'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('reports refresh when new sale rows are written', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(
      MaterialApp(home: ReportsScreen(database: database)),
    );
    await tester.pumpAndSettle();
    expect(find.text('No sales recorded for this period.'), findsOneWidget);

    await addReportSale(
      database,
      soldAt: DateTime.now(),
      productName: 'Ambo Water 1L',
      quantity: 1,
      sellingPriceSantim: 1000,
      costPriceSantim: 500,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ETB 10.00'), findsOneWidget);
    expect(find.text('1 transaction'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reports applies a custom date range', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await addReportSale(
      database,
      soldAt: DateTime.now(),
      productName: 'Ambo Water 1L',
      quantity: 1,
      sellingPriceSantim: 1200,
      costPriceSantim: 800,
    );
    await tester.pumpWidget(
      MaterialApp(home: ReportsScreen(database: database)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom dates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply Date Range'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Custom range'), findsOneWidget);
    expect(find.text('ETB 12.00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reports screen opens sale details and navigates to credit', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await addReportSale(
      database,
      soldAt: DateTime.now(),
      productName: 'Ambo Water 1L',
      quantity: 2,
      sellingPriceSantim: 4500,
      costPriceSantim: 3200,
    );
    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Reports').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sales History'),
      280,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('Sales History'), findsOneWidget);
    final firstSale = find.text('Ambo Water 1L × 2 piece');
    await tester.scrollUntilVisible(
      firstSale,
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(firstSale);
    await tester.pumpAndSettle();
    await tester.tap(firstSale);
    await tester.pumpAndSettle();
    expect(find.text('Sale Details'), findsOneWidget);
    expect(find.text('ETB 90.00'), findsWidgets);
    expect(find.text('ETB 26.00'), findsOneWidget);

    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit').last);
    await tester.pumpAndSettle();
    expect(find.byType(CreditScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reports View all filters database sales by date and search', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    final now = DateTime.now();
    await addReportSale(
      database,
      soldAt: now,
      productName: 'Ambo Water 1L',
      quantity: 1,
      sellingPriceSantim: 1000,
      costPriceSantim: 500,
    );
    await addReportSale(
      database,
      soldAt: now.subtract(const Duration(days: 1)),
      productName: 'Fresh Milk 1L',
      quantity: 1,
      sellingPriceSantim: 2000,
      costPriceSantim: 1000,
    );
    await addReportSale(
      database,
      soldAt: now,
      productName: 'Sugar',
      quantity: 1,
      sellingPriceSantim: 3000,
      costPriceSantim: 1500,
      paymentMethod: 'credit',
    );
    await addReportSale(
      database,
      soldAt: now.subtract(const Duration(days: 10)),
      productName: 'Macaroni 500g',
      quantity: 1,
      sellingPriceSantim: 4000,
      costPriceSantim: 2000,
      paymentMethod: 'credit',
    );
    await tester.pumpWidget(MyApp(database: database));
    await tester.tap(find.text('Reports').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sales History'),
      280,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();

    expect(find.text('All Sales'), findsOneWidget);
    expect(find.text('4 sales'), findsOneWidget);

    await tester.tap(find.text('Cash').first);
    await tester.pumpAndSettle();
    expect(find.text('2 sales'), findsOneWidget);
    expect(find.text('Ambo Water 1L × 1 piece'), findsOneWidget);
    expect(find.text('Fresh Milk 1L × 1 piece'), findsOneWidget);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('1 sale'), findsOneWidget);
    expect(find.text('Ambo Water 1L × 1 piece'), findsOneWidget);

    await tester.tap(find.text('Credit').first);
    await tester.pumpAndSettle();
    expect(find.text('Sugar × 1 piece'), findsOneWidget);
    await tester.tap(find.text('Sugar × 1 piece'));
    await tester.pumpAndSettle();
    expect(find.text('Sale Details'), findsOneWidget);

    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Sugar');
    await tester.pumpAndSettle();
    expect(find.text('1 sale'), findsOneWidget);
    expect(find.text('Sugar × 1 piece'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to reports'));
    await tester.pumpAndSettle();
    expect(find.text('Sales & Profit'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('credit sale requires a selected customer', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await createSeededDatabase();
    addTearDown(database.close);
    await tester.pumpWidget(MaterialApp(home: SellScreen(database: database)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ambo Water 1L'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Credit'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Complete Sale'));
    await tester.pumpAndSettle();
    expect(
      find.text('Please select a customer for credit sales.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Abebe Kebede'));
    await tester.tap(find.text('Complete Sale'));
    await tester.pumpAndSettle();
    expect(find.text('Sale Completed!'), findsOneWidget);
    expect(find.text('Credit (Abebe Kebede)'), findsOneWidget);
  });

  testWidgets('login page renders and requires credentials', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: LoginPage(onSignIn: (_, _) async {})),
    );

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in to Ohana'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Enter your phone number'), findsNothing);
    expect(find.text('Password is required'), findsNothing);

    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();

    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.tap(find.byType(TextFormField).first);
    await tester.pump();
    expect(find.text('Enter your phone number'), findsNothing);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.tap(find.byType(TextFormField).last);
    await tester.pump();
    expect(find.text('Password is required'), findsNothing);

    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '912345678');
    await tester.pump();
    expect(find.text('Enter your phone number'), findsNothing);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, 'test-password');
    await tester.pump();
    expect(find.text('Password is required'), findsNothing);
    expect(find.text('Enter your password'), findsOneWidget);
  });
}

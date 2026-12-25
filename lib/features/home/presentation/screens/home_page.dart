// ignore_for_file: file_names

import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/data/local/app_database.dart';

const _forest = Color(0xFF0B3D2E);
const _orange = Color(0xFFFF9F1C);
const _cream = Color(0xFFFBF9F3);
const _ink = Color(0xFF1B1C19);
const _mutedInk = Color(0xFF414944);
const _outline = Color(0xFFDCE4DF);
const _mint = Color(0xFFCAFCE5);
const _orangeContainer = Color(0xFFFFDCBC);

enum _SyncStatus { synced, offline, waiting }

class _HomeSale {
  const _HomeSale({
    required this.customer,
    required this.details,
    required this.amountSantim,
    required this.paymentType,
    required this.date,
  });

  final String customer;
  final String details;
  final int amountSantim;
  final String paymentType;
  final DateTime date;
}

class _HomeData {
  const _HomeData({
    required this.shopName,
    required this.userName,
    required this.todaySalesSantim,
    required this.todayProfitSantim,
    required this.todaySaleCount,
    required this.lowStockCount,
    required this.expiringProductCount,
    required this.creditOwedSantim,
    required this.creditCustomerCount,
    required this.recentSales,
  });

  final String shopName;
  final String userName;
  final int todaySalesSantim;
  final int todayProfitSantim;
  final int todaySaleCount;
  final int lowStockCount;
  final int expiringProductCount;
  final int creditOwedSantim;
  final int creditCustomerCount;
  final List<_HomeSale> recentSales;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  _SyncStatus _syncStatus = _SyncStatus.synced;
  bool _showSyncBanner = true;
  late final StreamSubscription<_HomeData> _dataSubscription;
  _HomeData? _homeData;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    final database = widget.database;
    final updates = database
        .customSelect(
          'SELECT 1',
          readsFrom: {
            database.shops,
            database.users,
            database.sales,
            database.saleItems,
            database.products,
            database.stockMovements,
            database.stockBatches,
            database.customers,
            database.payments,
          },
        )
        .watch()
        .asyncMap((_) => _loadHomeData());
    _dataSubscription = updates.listen(
      (data) {
        if (!mounted) return;
        setState(() {
          _homeData = data;
          _loadError = null;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;
        setState(() => _loadError = error);
      },
    );
  }

  Future<_HomeData> _loadHomeData() async {
    final database = widget.database;
    final shop = await database.select(database.shops).getSingleOrNull();
    final users = shop == null
        ? <User>[]
        : await (database.select(
            database.users,
          )..where((user) => user.shopId.equals(shop.id))).get();
    final activeUsers = users.where((user) => user.active).toList()
      ..sort(
        (first, second) => first.displayName.compareTo(second.displayName),
      );
    final products = shop == null
        ? <Product>[]
        : await (database.select(database.products)..where(
                (product) =>
                    product.shopId.equals(shop.id) &
                    product.active.equals(true) &
                    product.deletedAt.isNull(),
              ))
              .get();
    final productIds = products.map((product) => product.id).toSet();
    final sales = shop == null
        ? <Sale>[]
        : await (database.select(
            database.sales,
          )..where((sale) => sale.shopId.equals(shop.id))).get();
    final saleIds = sales.map((sale) => sale.id).toSet();
    final saleItems = saleIds.isEmpty
        ? <SaleItem>[]
        : await (database.select(
            database.saleItems,
          )..where((item) => item.saleId.isIn(saleIds))).get();
    final customers = shop == null
        ? <Customer>[]
        : await (database.select(database.customers)..where(
                (customer) =>
                    customer.shopId.equals(shop.id) &
                    customer.deletedAt.isNull(),
              ))
              .get();
    final customerIds = customers.map((customer) => customer.id).toSet();
    final creditSales = sales
        .where(
          (sale) =>
              sale.paymentMethod.toLowerCase() == 'credit' &&
              sale.customerId != null &&
              customerIds.contains(sale.customerId),
        )
        .toList();
    final payments = customerIds.isEmpty
        ? <Payment>[]
        : await (database.select(
            database.payments,
          )..where((payment) => payment.customerId.isIn(customerIds))).get();
    final movements = productIds.isEmpty
        ? <StockMovement>[]
        : await (database.select(
            database.stockMovements,
          )..where((movement) => movement.productId.isIn(productIds))).get();
    final productBatches = productIds.isEmpty
        ? <StockBatche>[]
        : await (database.select(
            database.stockBatches,
          )..where((batch) => batch.productId.isIn(productIds))).get();

    final itemsBySale = <String, List<SaleItem>>{};
    for (final item in saleItems) {
      itemsBySale.putIfAbsent(item.saleId, () => []).add(item);
    }
    final saleAmounts = <String, int>{};
    final saleProfits = <String, int>{};
    for (final sale in sales) {
      final items = itemsBySale[sale.id] ?? const <SaleItem>[];
      saleAmounts[sale.id] = items.fold<int>(
        0,
        (total, item) =>
            total +
            _roundRatio(
              item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
              item.quantityPerSaleUnitAtSale,
            ),
      );
      saleProfits[sale.id] = items.fold<int>(
        0,
        (total, item) =>
            total +
            _roundRatio(
              item.quantityInBaseUnits *
                  (item.sellingPriceSantimAtSale - item.costPriceSantimAtSale),
              item.quantityPerSaleUnitAtSale,
            ),
      );
    }

    final today = _dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final todaysSales = sales.where((sale) {
      final soldAt = sale.soldAt.toLocal();
      return !soldAt.isBefore(today) && soldAt.isBefore(tomorrow);
    }).toList();
    var todaySalesSantim = 0;
    var todayProfitSantim = 0;
    for (final sale in todaysSales) {
      todaySalesSantim += saleAmounts[sale.id] ?? 0;
      todayProfitSantim += saleProfits[sale.id] ?? 0;
    }

    final stockByProduct = <String, int>{};
    final stockByBatch = <String, int>{};
    for (final movement in movements) {
      stockByProduct.update(
        movement.productId,
        (quantity) => quantity + movement.quantityDelta,
        ifAbsent: () => movement.quantityDelta,
      );
      final batchId = movement.batchId;
      if (batchId != null) {
        stockByBatch.update(
          batchId,
          (quantity) => quantity + movement.quantityDelta,
          ifAbsent: () => movement.quantityDelta,
        );
      }
    }
    final lowStockCount = products.where((product) {
      final stock = stockByProduct[product.id] ?? 0;
      return stock <= product.reorderThreshold;
    }).length;
    final expiringProductIds = <String>{};
    final lastExpiringDate = today.add(const Duration(days: 7));
    for (final batch in productBatches) {
      final expiry = batch.expiryDate?.toLocal();
      if (expiry == null) continue;
      final expiryDate = _dateOnly(expiry);
      final remaining = stockByBatch[batch.id] ?? batch.receivedQuantity;
      if (remaining > 0 &&
          !expiryDate.isBefore(today) &&
          !expiryDate.isAfter(lastExpiringDate)) {
        expiringProductIds.add(batch.productId);
      }
    }

    final creditByCustomer = <String, int>{};
    for (final sale in creditSales) {
      final customerId = sale.customerId!;
      creditByCustomer.update(
        customerId,
        (total) => total + (saleAmounts[sale.id] ?? 0),
        ifAbsent: () => saleAmounts[sale.id] ?? 0,
      );
    }
    final paymentsByCustomer = <String, int>{};
    for (final payment in payments) {
      paymentsByCustomer.update(
        payment.customerId,
        (total) => total + payment.amountSantim,
        ifAbsent: () => payment.amountSantim,
      );
    }
    var creditOwedSantim = 0;
    var creditCustomerCount = 0;
    for (final customer in customers) {
      final balance =
          (creditByCustomer[customer.id] ?? 0) -
          (paymentsByCustomer[customer.id] ?? 0);
      if (balance > 0) {
        creditOwedSantim += balance;
        creditCustomerCount++;
      }
    }

    final customerNames = {
      for (final customer in customers) customer.id: customer.name,
    };
    final userNames = {for (final user in users) user.id: user.displayName};
    final recentSales = sales.map((sale) {
      final date = sale.soldAt.toLocal();
      final paymentType = sale.paymentMethod.toLowerCase() == 'cash'
          ? 'Cash'
          : 'Credit';
      final customerName = sale.customerId == null
          ? 'Walk-in Customer'
          : customerNames[sale.customerId] ?? 'Credit Customer';
      final userName = userNames[sale.userId] ?? 'Unknown user';
      return _HomeSale(
        customer: customerName,
        details: '${_formatHomeSaleDate(date, today)} · $userName',
        amountSantim: saleAmounts[sale.id] ?? 0,
        paymentType: paymentType,
        date: date,
      );
    }).toList()..sort((first, second) => second.date.compareTo(first.date));

    return _HomeData(
      shopName: shop?.name ?? 'Grocery Shop',
      userName: activeUsers.isEmpty
          ? 'Shopkeeper'
          : activeUsers.first.displayName,
      todaySalesSantim: todaySalesSantim,
      todayProfitSantim: todayProfitSantim,
      todaySaleCount: todaysSales.length,
      lowStockCount: lowStockCount,
      expiringProductCount: expiringProductIds.length,
      creditOwedSantim: creditOwedSantim,
      creditCustomerCount: creditCustomerCount,
      recentSales: recentSales.take(3).toList(),
    );
  }

  @override
  void dispose() {
    unawaited(_dataSubscription.cancel());
    super.dispose();
  }

  void _cycleSyncStatus() {
    setState(() {
      _syncStatus = _SyncStatus
          .values[(_syncStatus.index + 1) % _SyncStatus.values.length];
      _showSyncBanner = _syncStatus != _SyncStatus.synced;
    });
  }

  void _showNotReady(String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature will be available soon.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final data = _homeData;
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            children: [
              _buildHeader(data),
              Expanded(
                child: _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Could not load dashboard data: $_loadError',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _mutedInk),
                          ),
                        ),
                      )
                    : data == null
                    ? const Center(
                        child: CircularProgressIndicator(color: _forest),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_syncStatus != _SyncStatus.synced &&
                                _showSyncBanner) ...[
                              _buildSyncBanner(),
                              const SizedBox(height: 16),
                            ],
                            _buildPerformanceCard(data),
                            const SizedBox(height: 16),
                            _buildNewSaleButton(),
                            const SizedBox(height: 16),
                            _buildQuickActions(),
                            const SizedBox(height: 16),
                            _buildInventoryAlerts(data),
                            const SizedBox(height: 16),
                            _buildCreditCard(data),
                            const SizedBox(height: 16),
                            _buildRecentSales(data),
                          ],
                        ),
                      ),
              ),
              AppBottomNavigationBar(
                selectedDestination: AppDestination.home,
                onDestinationSelected: (destination) =>
                    AppNavigation.goTo(context, destination),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(_HomeData? data) {
    final syncLabel = switch (_syncStatus) {
      _SyncStatus.synced => 'Synced',
      _SyncStatus.offline => 'Offline',
      _SyncStatus.waiting => 'Waiting to sync',
    };
    final syncIcon = switch (_syncStatus) {
      _SyncStatus.synced => Icons.check_circle,
      _SyncStatus.offline => Icons.cloud_off,
      _SyncStatus.waiting => Icons.sync,
    };
    final syncIconColor = _syncStatus == _SyncStatus.synced ? _mint : _orange;

    return Container(
      width: double.infinity,
      color: _forest,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 16,
        20,
        16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_greeting()}, ${data?.userName ?? 'Shopkeeper'}',
                  style: const TextStyle(
                    color: _mint,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data?.shopName ?? 'Grocery Shop',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatHeaderDate(DateTime.now()),
                  style: const TextStyle(
                    color: Color(0xCCCAFCE5),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: _cycleSyncStatus,
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(syncIcon, size: 15, color: syncIconColor),
                        const SizedBox(width: 4),
                        Text(
                          syncLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _showNotReady('Notifications'),
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(
                          Icons.notifications,
                          color: Colors.white,
                          size: 19,
                        ),
                        Positioned(
                          top: 7,
                          right: 8,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: _orange,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncBanner() {
    final isOffline = _syncStatus == _SyncStatus.offline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _orangeContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _orange.withValues(alpha: 0.4)),
        boxShadow: _cardShadow,
      ),
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.cloud_off : Icons.sync,
            color: const Color(0xFF2C1700),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isOffline
                  ? 'Locally saved transactions will synchronize when connectivity returns.'
                  : '1 local transaction awaiting synchronization.',
              style: const TextStyle(
                color: Color(0xFF2C1700),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss banner',
            onPressed: () => setState(() => _showSyncBanner = false),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 16, color: Color(0xFF2C1700)),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceCard(_HomeData data) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_forest, Color(0xFF0D523D), Color(0xFF0F7D59)],
          stops: [0, 0.6, 1],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x472B5A46),
            offset: Offset(0, 16),
            blurRadius: 28,
          ),
          BoxShadow(
            color: Color(0x242B5A46),
            offset: Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            "Today's Performance",
            style: TextStyle(
              color: _mint,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          if (data.todaySaleCount == 0) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.receipt_long_outlined, color: _mint, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No sales recorded today',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Daily totals will appear after the first sale.',
                          style: TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: _metricColumn(
                  label: 'Total Sales',
                  value: _formatMoney(data.todaySalesSantim),
                ),
              ),
              Container(
                width: 1,
                height: 55,
                color: Colors.white.withValues(alpha: 0.15),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _metricColumn(
                  label: 'Net Profit',
                  value: _formatMoney(data.todayProfitSantim),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.15)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Transactions',
                style: TextStyle(
                  color: Color(0xCCFFFFFF),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${data.todaySaleCount}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricColumn({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xCCFFFFFF),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewSaleButton() {
    return Material(
      color: _forest,
      borderRadius: BorderRadius.circular(24),
      elevation: 3,
      shadowColor: _forest.withValues(alpha: 0.3),
      child: InkWell(
        onTap: () => AppNavigation.goTo(context, AppDestination.sell),
        borderRadius: BorderRadius.circular(24),
        child: const SizedBox(
          height: 56,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'New Sale',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                CircleAvatar(
                  radius: 16,
                  backgroundColor: _orange,
                  child: Icon(
                    Icons.arrow_forward,
                    color: Color(0xFF2C1700),
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _quickAction(
            icon: Icons.add_box_outlined,
            label: 'Add Product',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _quickAction(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Record Payment',
          ),
        ),
      ],
    );
  }

  Widget _quickAction({required IconData icon, required String label}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () => _showNotReady(label),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _outline),
            boxShadow: _cardShadow,
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: _forest),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInventoryAlerts(_HomeData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeading('Inventory Alerts'),
        const SizedBox(height: 8),
        _card(
          child: Column(
            children: [
              _alertRow(
                icon: Icons.warning_amber_rounded,
                title: 'Low Stock',
                subtitle:
                    '${data.lowStockCount} ${data.lowStockCount == 1 ? 'product' : 'products'}',
                count: '${data.lowStockCount}',
              ),
              const Divider(height: 1, color: _outline),
              _alertRow(
                icon: Icons.event_busy_outlined,
                title: 'Expiring Soon',
                subtitle:
                    '${data.expiringProductCount} ${data.expiringProductCount == 1 ? 'product' : 'products'}',
                count: '${data.expiringProductCount}',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _alertRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required String count,
  }) {
    return InkWell(
      onTap: () => _showNotReady(title),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _orangeContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF2C1700)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: _mutedInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _orange,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                count,
                style: const TextStyle(
                  color: Color(0xFF2C1700),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18, color: _mutedInk),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditCard(_HomeData data) {
    return _card(
      color: const Color(0xFFF2F1EB),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: _SectionHeading('Outstanding Credit')),
              const SizedBox(width: 8),
              Text(
                '${data.creditCustomerCount} ${data.creditCustomerCount == 1 ? 'customer' : 'customers'}',
                style: const TextStyle(
                  color: _mutedInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formatMoney(data.creditOwedSantim),
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    AppNavigation.goTo(context, AppDestination.credit),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward, size: 16),
                label: const Text('View Credit'),
                style: TextButton.styleFrom(
                  foregroundColor: _forest,
                  padding: const EdgeInsets.only(left: 8),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSales(_HomeData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _SectionHeading('Recent Sales'),
            TextButton(
              onPressed: () => _showNotReady('Sales history'),
              style: TextButton.styleFrom(
                foregroundColor: _forest,
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _card(
          child: data.recentSales.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No sales recorded yet.',
                    style: TextStyle(color: _mutedInk, fontSize: 13),
                  ),
                )
              : Column(
                  children: [
                    for (
                      var index = 0;
                      index < data.recentSales.length;
                      index++
                    ) ...[
                      _saleRow(
                        customer: data.recentSales[index].customer,
                        details: data.recentSales[index].details,
                        amount: _formatMoney(
                          data.recentSales[index].amountSantim,
                        ),
                        paymentType: data.recentSales[index].paymentType,
                        pending:
                            index == 0 && _syncStatus != _SyncStatus.synced,
                      ),
                      if (index != data.recentSales.length - 1)
                        const Divider(height: 1, color: _outline),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _saleRow({
    required String customer,
    required String details,
    required String amount,
    required String paymentType,
    bool pending = false,
  }) {
    final isCredit = paymentType == 'Credit';
    final tagColor = isCredit ? _orangeContainer : _mint;
    final tagTextColor = isCredit
        ? const Color(0xFF2C1700)
        : const Color(0xFF002116);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      customer,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (pending)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _orangeContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Pending',
                          style: TextStyle(
                            color: Color(0xFF2C1700),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  details,
                  style: const TextStyle(
                    color: _mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tagColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  paymentType,
                  style: TextStyle(
                    color: tagTextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card({
    required Widget child,
    Color color = Colors.white,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
        boxShadow: _cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }

  static const _cardShadow = [
    BoxShadow(color: Color(0x120B3D2E), offset: Offset(0, 6), blurRadius: 14),
    BoxShadow(color: Color(0x0A0B3D2E), offset: Offset(0, 1), blurRadius: 4),
  ];
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: _forest,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

int _roundRatio(int numerator, int denominator) {
  if (denominator <= 0) {
    throw ArgumentError.value(denominator, 'denominator', 'Must be positive.');
  }
  final halfDenominator = denominator ~/ 2;
  return numerator < 0
      ? -((-numerator + halfDenominator) ~/ denominator)
      : (numerator + halfDenominator) ~/ denominator;
}

String _formatMoney(int santim) {
  final isNegative = santim < 0;
  final absoluteSantim = santim.abs();
  final birr = absoluteSantim ~/ 100;
  final grouped = birr.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'ETB ${isNegative ? '-' : ''}$grouped.${(absoluteSantim % 100).toString().padLeft(2, '0')}';
}

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String _formatHeaderDate(DateTime date) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}

String _formatHomeSaleDate(DateTime date, DateTime today) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final time = '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  if (_dateOnly(date) == today) return time;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '$time · ${date.day} ${months[date.month - 1]}';
}

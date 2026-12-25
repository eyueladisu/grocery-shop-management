// ignore_for_file: file_names

import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_offline_notice.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:uuid/uuid.dart';

const _forest = Color(0xFF0B3D2E);
const _orange = Color(0xFFFF9F1C);
const _cream = Color(0xFFFBF9F3);
const _ink = Color(0xFF1B1C19);
const _mutedInk = Color(0xFF414944);
const _outline = Color(0xFFDCE4DF);
const _mint = Color(0xFFCAFCE5);
const _mintDark = Color(0xFF002116);
const _surface = Color(0xFFF2F1EB);
const _orangeContainer = Color(0xFFFFDCBC);
const _orangeInk = Color(0xFF2C1700);
const _error = Color(0xFFBA1A1A);

enum _SyncStatus { synced, offline, waiting }

enum _ProductStatus { normal, low, expired }

enum _SellView { products, cart, checkout, success }

enum _PaymentMethod { cash, credit }

class _SellUnit {
  const _SellUnit({
    required this.id,
    required this.label,
    required this.priceSantim,
    required this.stockStep,
    required this.unitType,
  });

  final String id;
  final String label;
  final int priceSantim;
  final int stockStep;
  final String unitType;
}

class _SellBatch {
  _SellBatch({
    required this.id,
    required this.expiryDate,
    required this.remainingQuantity,
    required this.costSantim,
    required this.receivedAt,
  });

  final String id;
  final DateTime? expiryDate;
  int remainingQuantity;
  final int costSantim;
  final DateTime receivedAt;

  bool get isExpired {
    final expiry = expiryDate;
    return expiry != null &&
        DateUtils.dateOnly(expiry).isBefore(DateUtils.dateOnly(DateTime.now()));
  }
}

class _SellProduct {
  _SellProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.priceSantim,
    required this.stock,
    required this.stockUnit,
    required this.stockUnitQuantity,
    required this.baseStockQuantity,
    required this.threshold,
    required this.units,
    required this.batches,
    this.status = _ProductStatus.normal,
  });

  final String id;
  final String name;
  final String category;
  final int priceSantim;
  double stock;
  final String stockUnit;
  final int stockUnitQuantity;
  final int baseStockQuantity;
  final int threshold;
  final List<_SellUnit> units;
  final List<_SellBatch> batches;
  _ProductStatus status;

  int get sellableBaseStock => batches
      .where((batch) => !batch.isExpired)
      .fold(0, (total, batch) => total + batch.remainingQuantity);

  bool get isBlocked =>
      status == _ProductStatus.expired || sellableBaseStock <= 0;
}

class _CartLine {
  _CartLine({
    required this.productId,
    required this.unitId,
    required this.name,
    required this.unitLabel,
    required this.unitPriceSantim,
    required this.quantity,
    required this.stockStep,
    required this.quantityPerSaleUnitAtSale,
    required this.unitType,
  });

  final String productId;
  final String unitId;
  final String name;
  final String unitLabel;
  final int unitPriceSantim;
  int quantity;
  final int stockStep;
  final int quantityPerSaleUnitAtSale;
  final String unitType;

  int get totalSantim => unitPriceSantim * quantity;
}

class _SellCustomer {
  _SellCustomer({
    required this.id,
    required this.name,
    required this.phone,
    required this.balanceSantim,
  });

  final String id;
  final String name;
  final String phone;
  int balanceSantim;
}

class _BatchAllocation {
  const _BatchAllocation({required this.batch, required this.quantity});

  final _SellBatch batch;
  final int quantity;
}

class _PreparedSaleLine {
  const _PreparedSaleLine({
    required this.cartLine,
    required this.product,
    required this.unit,
    required this.allocations,
    required this.costPriceSantim,
  });

  final _CartLine cartLine;
  final Product product;
  final ProductUnit unit;
  final List<_BatchAllocation> allocations;
  final int costPriceSantim;
}

class _SaleValidationException implements Exception {
  const _SaleValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SellScreen extends StatefulWidget {
  const SellScreen({super.key, required this.database});

  final AppDatabase database;

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _searchController = TextEditingController();
  final _cashReceivedController = TextEditingController();
  final _customerSearchController = TextEditingController();
  final _newCustomerNameController = TextEditingController();
  final _newCustomerPhoneController = TextEditingController();
  final _newCustomerFormKey = GlobalKey<FormState>();

  final List<_SellProduct> _products = [];
  final List<_SellCustomer> _customers = [];
  final List<_CartLine> _cart = [];
  final List<String> _categories = ['All'];

  String _activeCategory = 'All';
  _SyncStatus _syncStatus = _SyncStatus.synced;
  _SellView _view = _SellView.products;
  _PaymentMethod _paymentMethod = _PaymentMethod.cash;
  String? _selectedCustomerId;
  String? _customerFormError;
  bool _showNewCustomerForm = false;
  String? _checkoutError;
  int _changeDueSantim = 0;
  int _saleTotalSantim = 0;
  int _saleChangeSantim = 0;
  String _salePaymentLabel = 'Cash';
  String _saleSyncLabel = 'Synced';
  String _shopName = '';
  String? _loadError;
  bool _isLoading = true;
  bool _isSaving = false;
  late String _shopId;
  late String _userId;

  @override
  void initState() {
    super.initState();
    _loadSaleData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _cashReceivedController.dispose();
    _customerSearchController.dispose();
    _newCustomerNameController.dispose();
    _newCustomerPhoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSaleData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final database = widget.database;
      final shop = await database.select(database.shops).getSingle();
      final activeUsers =
          await (database.select(database.users)..where(
                (user) =>
                    user.shopId.equals(shop.id) & user.active.equals(true),
              ))
              .get();
      if (activeUsers.isEmpty) {
        throw StateError('No active user is available for this shop.');
      }

      final categoryRows =
          await (database.select(database.categories)..where(
                (category) =>
                    category.shopId.equals(shop.id) &
                    category.deletedAt.isNull(),
              ))
              .get();
      final categoryNames = {
        for (final category in categoryRows) category.id: category.name,
      };
      final productRows =
          await (database.select(database.products)..where(
                (product) =>
                    product.shopId.equals(shop.id) &
                    product.deletedAt.isNull() &
                    product.active.equals(true),
              ))
              .get();
      final productIds = productRows.map((product) => product.id).toList();
      final unitRows = <ProductUnit>[];
      final batchRows = <StockBatche>[];
      final movementRows = <StockMovement>[];
      if (productIds.isNotEmpty) {
        unitRows.addAll(
          await (database.select(
            database.productUnits,
          )..where((unit) => unit.productId.isIn(productIds))).get(),
        );
        batchRows.addAll(
          await (database.select(
            database.stockBatches,
          )..where((batch) => batch.productId.isIn(productIds))).get(),
        );
        movementRows.addAll(
          await (database.select(
            database.stockMovements,
          )..where((movement) => movement.productId.isIn(productIds))).get(),
        );
      }

      final unitsByProduct = <String, List<ProductUnit>>{};
      for (final unit in unitRows) {
        unitsByProduct.putIfAbsent(unit.productId, () => []).add(unit);
      }
      final batchesByProduct = <String, List<StockBatche>>{};
      for (final batch in batchRows) {
        batchesByProduct.putIfAbsent(batch.productId, () => []).add(batch);
      }
      final movementsByProduct = <String, List<StockMovement>>{};
      for (final movement in movementRows) {
        movementsByProduct
            .putIfAbsent(movement.productId, () => [])
            .add(movement);
      }

      final loadedProducts = <_SellProduct>[];
      for (final row in productRows) {
        final productUnits = unitsByProduct[row.id] ?? [];
        final stockUnit = productUnits
            .where((unit) => unit.unitRole == 'stock')
            .firstOrNull;
        if (stockUnit == null || stockUnit.quantityInStockUnits <= 0) {
          throw StateError('Product "${row.name}" has an invalid stock unit.');
        }

        final units =
            productUnits
                .where(
                  (unit) =>
                      unit.unitRole == 'sale' &&
                      unit.sellingPriceSantim != null &&
                      unit.quantityInStockUnits > 0,
                )
                .map(
                  (unit) => _SellUnit(
                    id: unit.id,
                    label: unit.label,
                    priceSantim: unit.sellingPriceSantim!,
                    stockStep: unit.quantityInStockUnits,
                    unitType: unit.unitType,
                  ),
                )
                .toList()
              ..sort((a, b) {
                final aDefault = productUnits
                    .firstWhere((unit) => unit.id == a.id)
                    .isDefaultForSale;
                final bDefault = productUnits
                    .firstWhere((unit) => unit.id == b.id)
                    .isDefaultForSale;
                return aDefault == bDefault
                    ? 0
                    : aDefault
                    ? -1
                    : 1;
              });
        if (units.isEmpty) {
          throw StateError('Product "${row.name}" has no selling unit.');
        }

        final productMovements = movementsByProduct[row.id] ?? [];
        final stockQuantity = productMovements.fold<int>(
          0,
          (total, movement) => total + movement.quantityDelta,
        );
        final batches = _buildBatches(
          batchesByProduct[row.id] ?? [],
          productMovements,
          stockQuantity < 0 ? 0 : stockQuantity,
        );
        final sellableQuantity = batches
            .where((batch) => !batch.isExpired)
            .fold(0, (total, batch) => total + batch.remainingQuantity);
        final status = stockQuantity > 0 && sellableQuantity == 0
            ? _ProductStatus.expired
            : stockQuantity > 0 && stockQuantity <= row.reorderThreshold
            ? _ProductStatus.low
            : _ProductStatus.normal;

        loadedProducts.add(
          _SellProduct(
            id: row.id,
            name: row.name,
            category: categoryNames[row.categoryId] ?? 'Uncategorised',
            priceSantim: units.first.priceSantim,
            stock:
                (stockQuantity < 0 ? 0 : stockQuantity) /
                stockUnit.quantityInStockUnits,
            stockUnit: stockUnit.label,
            stockUnitQuantity: stockUnit.quantityInStockUnits,
            baseStockQuantity: stockQuantity < 0 ? 0 : stockQuantity,
            threshold: row.reorderThreshold,
            units: units,
            batches: batches,
            status: status,
          ),
        );
      }
      loadedProducts.sort((a, b) => a.name.compareTo(b.name));

      final customerRows =
          await (database.select(database.customers)..where(
                (customer) =>
                    customer.shopId.equals(shop.id) &
                    customer.deletedAt.isNull(),
              ))
              .get();
      final creditSales =
          await (database.select(database.sales)..where(
                (sale) =>
                    sale.shopId.equals(shop.id) &
                    sale.paymentMethod.equals('credit') &
                    sale.customerId.isNotNull(),
              ))
              .get();
      final salesById = {for (final sale in creditSales) sale.id: sale};
      final creditSaleItems = creditSales.isEmpty
          ? <SaleItem>[]
          : await (database.select(
              database.saleItems,
            )..where((item) => item.saleId.isIn(salesById.keys))).get();
      final creditByCustomer = <String, int>{};
      for (final item in creditSaleItems) {
        final sale = salesById[item.saleId]!;
        final customerId = sale.customerId!;
        creditByCustomer.update(
          customerId,
          (total) =>
              total +
              _roundRatio(
                item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
                item.quantityPerSaleUnitAtSale,
              ),
          ifAbsent: () => _roundRatio(
            item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
            item.quantityPerSaleUnitAtSale,
          ),
        );
      }
      final customerIds = customerRows.map((customer) => customer.id).toList();
      final paymentRows = customerIds.isEmpty
          ? <Payment>[]
          : await (database.select(
              database.payments,
            )..where((payment) => payment.customerId.isIn(customerIds))).get();
      final paymentsByCustomer = <String, int>{};
      for (final payment in paymentRows) {
        paymentsByCustomer.update(
          payment.customerId,
          (total) => total + payment.amountSantim,
          ifAbsent: () => payment.amountSantim,
        );
      }
      final loadedCustomers =
          customerRows
              .map(
                (customer) => _SellCustomer(
                  id: customer.id,
                  name: customer.name,
                  phone: customer.phone,
                  balanceSantim:
                      (creditByCustomer[customer.id] ?? 0) -
                      (paymentsByCustomer[customer.id] ?? 0),
                ),
              )
              .toList()
            ..sort((a, b) => a.name.compareTo(b.name));

      if (!mounted) return;
      _shopId = shop.id;
      _userId = activeUsers.first.id;
      setState(() {
        _shopName = shop.name;
        _products
          ..clear()
          ..addAll(loadedProducts);
        _customers
          ..clear()
          ..addAll(loadedCustomers);
        _categories
          ..clear()
          ..add('All')
          ..addAll(
            categoryRows.map((category) => category.name).toSet().toList()
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
          );
        if (!_categories.contains(_activeCategory)) {
          _activeCategory = 'All';
        }
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  List<_SellBatch> _buildBatches(
    List<StockBatche> batches,
    List<StockMovement> movements,
    int totalStock,
  ) {
    final movementsByBatch = <String, int>{};
    for (final movement in movements) {
      final batchId = movement.batchId;
      if (batchId == null) continue;
      movementsByBatch.update(
        batchId,
        (total) => total + movement.quantityDelta,
        ifAbsent: () => movement.quantityDelta,
      );
    }
    final result = batches
        .map(
          (batch) => _SellBatch(
            id: batch.id,
            expiryDate: batch.expiryDate,
            remainingQuantity: movementsByBatch[batch.id] ?? 0,
            costSantim: batch.purchaseCostSantimPerStockUnit,
            receivedAt: batch.receivedAt,
          ),
        )
        .toList();
    final batchTotal = result.fold<int>(
      0,
      (total, batch) => total + batch.remainingQuantity,
    );
    var unassignedReduction = batchTotal - totalStock;
    if (unassignedReduction > 0) {
      final reductionOrder = [...result]
        ..sort((a, b) {
          final aSellable = a.isExpired ? 1 : 0;
          final bSellable = b.isExpired ? 1 : 0;
          if (aSellable != bSellable) {
            return aSellable.compareTo(bSellable);
          }
          final expiryOrder = _compareExpiry(a.expiryDate, b.expiryDate);
          return expiryOrder != 0
              ? expiryOrder
              : a.receivedAt.compareTo(b.receivedAt);
        });
      for (final batch in reductionOrder) {
        if (unassignedReduction <= 0) break;
        final reduction = batch.remainingQuantity < unassignedReduction
            ? batch.remainingQuantity
            : unassignedReduction;
        batch.remainingQuantity -= reduction;
        unassignedReduction -= reduction;
      }
    }
    result.removeWhere((batch) => batch.remainingQuantity <= 0);
    result.sort((a, b) {
      final expiryOrder = _compareExpiry(a.expiryDate, b.expiryDate);
      return expiryOrder != 0
          ? expiryOrder
          : a.receivedAt.compareTo(b.receivedAt);
    });
    return result;
  }

  static int _compareExpiry(DateTime? first, DateTime? second) {
    if (first == null && second == null) return 0;
    if (first == null) return 1;
    if (second == null) return -1;
    return DateUtils.dateOnly(first).compareTo(DateUtils.dateOnly(second));
  }

  static int _roundRatio(int numerator, int denominator) {
    if (denominator <= 0) {
      throw StateError('A unit conversion must be greater than zero.');
    }
    return (numerator + denominator ~/ 2) ~/ denominator;
  }

  int get _cartCount => _cart.fold(0, (total, line) => total + line.quantity);

  int get _cartTotalSantim =>
      _cart.fold(0, (total, line) => total + line.totalSantim);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: switch (_view) {
            _SellView.products => _buildProductsView(),
            _SellView.cart => _buildCartView(),
            _SellView.checkout => _buildCheckoutView(),
            _SellView.success => _buildSuccessView(),
          },
        ),
      ),
    );
  }

  Widget _buildProductsView() {
    final visibleProducts = _products.where((product) {
      final matchesCategory =
          _activeCategory == 'All' || product.category == _activeCategory;
      final matchesSearch = product.name.toLowerCase().contains(
        _searchController.text.trim().toLowerCase(),
      );
      return matchesCategory && matchesSearch;
    }).toList()..sort((a, b) => a.name.compareTo(b.name));

    return Column(
      children: [
        _buildProductsHeader(),
        if (_syncStatus != _SyncStatus.synced) _buildOfflineBanner(),
        _buildSearchAndCategories(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Products',
                      style: TextStyle(
                        color: _forest,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${visibleProducts.length} ${visibleProducts.length == 1 ? 'item' : 'items'}',
                      style: const TextStyle(
                        color: _mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_isLoading)
                  const Expanded(
                    child: Center(
                      child: CircularProgressIndicator(color: _forest),
                    ),
                  )
                else if (_loadError != null)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Could not load products: $_loadError',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _error),
                          ),
                          TextButton(
                            onPressed: _loadSaleData,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (visibleProducts.isEmpty)
                  Expanded(child: _buildEmptySearchState())
                else
                  Expanded(
                    child: _card(
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: visibleProducts.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: _outline),
                        itemBuilder: (context, index) =>
                            _buildProductRow(visibleProducts[index]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_cart.isNotEmpty) _buildCartBar(),
        AppBottomNavigationBar(
          selectedDestination: AppDestination.sell,
          onDestinationSelected: _handleDestinationSelected,
        ),
      ],
    );
  }

  Widget _buildProductsHeader() {
    final (label, icon, iconColor) = switch (_syncStatus) {
      _SyncStatus.synced => ('Synced', Icons.check_circle, _mint),
      _SyncStatus.offline => ('Offline', Icons.cloud_off, _orange),
      _SyncStatus.waiting => ('Waiting to sync', Icons.sync, _orange),
    };
    return AppScreenHeader(
      title: 'Sell',
      subtitle: _shopName,
      bottomPadding: 24,
      subtitleGap: 0,
      subtitleFontWeight: FontWeight.w600,
      trailing: AppSyncStatusPill(
        label: label,
        icon: icon,
        iconColor: iconColor,
        onTap: _cycleSyncStatus,
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return const AppOfflineNotice(
      message: 'Offline mode: using local stock. Completed sales save on device as Waiting to sync.',
      margin: EdgeInsets.fromLTRB(20, 8, 20, 0),
      lineHeight: 1.35,
    );
  }

  Widget _buildSearchAndCategories() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        children: [
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _outline),
              boxShadow: _cardShadow,
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: _mutedInk, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: _ink, fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: 'Search products by name...',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18, color: _mutedInk),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final active = category == _activeCategory;
                return ChoiceChip(
                  label: Text(category),
                  selected: active,
                  onSelected: (_) => setState(() => _activeCategory = category),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : _mutedInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  backgroundColor: Colors.white,
                  selectedColor: _forest,
                  side: BorderSide(color: active ? _forest : _outline),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductRow(_SellProduct product) {
    final isBlocked = product.isBlocked;
    final status = switch (product.status) {
      _ProductStatus.low when !isBlocked =>
        'Low · ${_formatQuantity(product.stock)} ${product.stockUnit}',
      _ProductStatus.expired => 'Expired',
      _ when product.stock <= 0 => 'Out of stock',
      _ => '${_formatQuantity(product.stock)} ${product.stockUnit}',
    };

    return InkWell(
      onTap: isBlocked ? null : () => _openUnitSelector(product),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isBlocked ? _mutedInk : _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _formatMoney(product.priceSantim),
                        style: const TextStyle(
                          color: _forest,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      _buildStockBadge(product, status, isBlocked),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isBlocked ? _surface : _mint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isBlocked ? Icons.block : Icons.add,
                color: isBlocked ? _mutedInk : _forest,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockBadge(_SellProduct product, String status, bool isBlocked) {
    if (product.status == _ProductStatus.low && !isBlocked) {
      return _badge(
        status,
        background: _orangeContainer,
        foreground: _orangeInk,
      );
    }
    if (isBlocked) {
      return _badge(
        status,
        background: _error.withValues(alpha: 0.1),
        foreground: _error,
      );
    }
    return Text(
      status,
      style: const TextStyle(
        color: _mutedInk,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildEmptySearchState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, color: _mutedInk, size: 28),
          SizedBox(height: 4),
          Text(
            'No matching products',
            style: TextStyle(
              color: _ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Try a different product name or switch category.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mutedInk,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Material(
        color: _forest,
        elevation: 8,
        shadowColor: _forest.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: () => setState(() => _view = _SellView.cart),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _badge(
                  '$_cartCount ${_cartCount == 1 ? 'item' : 'items'}',
                  background: _orange,
                  foreground: _orangeInk,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _formatMoney(_cartTotalSantim),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Text(
                  'View Cart',
                  style: TextStyle(
                    color: _mint,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward, color: _orange, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCartView() {
    return Column(
      children: [
        _buildFullPageHeader(
          title: 'Current Cart',
          leading: Icons.arrow_back,
          onLeadingPressed: () => setState(() => _view = _SellView.products),
          trailing: '$_cartCount ${_cartCount == 1 ? 'item' : 'items'}',
        ),
        Expanded(
          child: _cart.isEmpty
              ? _buildEmptyCart()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  itemCount: _cart.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _buildCartLine(_cart[index]),
                ),
        ),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: _outline)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Order Total',
                      style: TextStyle(
                        color: _mutedInk,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        _formatMoney(_cartTotalSantim),
                        style: const TextStyle(
                          color: _forest,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: _cart.isEmpty ? null : _openCheckout,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward, color: _orange),
                  label: const Text('Proceed to Checkout'),
                  style: _primaryButtonStyle(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyCart() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_cart_outlined, size: 40, color: _mutedInk),
            SizedBox(height: 8),
            Text(
              'Your cart is empty',
              style: TextStyle(
                color: _ink,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartLine(_CartLine line) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${line.unitLabel} · ${_formatMoney(line.unitPriceSantim)}',
                      style: const TextStyle(color: _mutedInk, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _removeCartLine(line),
                style: TextButton.styleFrom(
                  foregroundColor: _error,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Remove'),
              ),
            ],
          ),
          const Divider(height: 20, color: _outline),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _quantityButton(
                      icon: Icons.remove,
                      label: 'Decrease quantity',
                      onPressed: () => _decreaseCartLine(line),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${line.quantity}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _quantityButton(
                      icon: Icons.add,
                      label: 'Increase quantity',
                      primary: true,
                      onPressed: () => _increaseCartLine(line),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formatMoney(line.totalSantim),
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutView() {
    final totalSantim = _cartTotalSantim;
    final visibleCustomers = _customers.where((customer) {
      final query = _customerSearchController.text.trim().toLowerCase();
      return customer.name.toLowerCase().contains(query) ||
          customer.phone.toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        _buildFullPageHeader(
          title: 'Checkout',
          leading: Icons.arrow_back,
          onLeadingPressed: () => setState(() => _view = _SellView.cart),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _forest,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Amount Due',
                          style: TextStyle(
                            color: _mint,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            _formatMoney(totalSantim),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _paymentMethodButton(
                        method: _PaymentMethod.cash,
                        icon: Icons.payments_outlined,
                        label: 'Cash',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _paymentMethodButton(
                        method: _PaymentMethod.credit,
                        icon: Icons.person_outline,
                        label: 'Credit',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (_paymentMethod == _PaymentMethod.cash)
                  _buildCashPanel(totalSantim)
                else
                  _buildCreditPanel(visibleCustomers),
                if (_checkoutError != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _checkoutError!,
                    style: const TextStyle(
                      color: _error,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: _outline)),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _completeSale,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.check_circle, color: _orange),
              label: const Text('Complete Sale'),
              style: _primaryButtonStyle(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCashPanel(int totalSantim) {
    final presets = <int>[];
    for (final preset in [totalSantim, 20000, 50000, 100000]) {
      if (!presets.contains(preset)) presets.add(preset);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Amount Received (ETB)',
          style: TextStyle(
            color: _ink,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _cashReceivedController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) {
            setState(() {
              _changeDueSantim = _calculateChange(totalSantim);
              _checkoutError = null;
            });
          },
          decoration: const InputDecoration(
            hintText: '200',
            prefixText: 'ETB ',
          ),
          style: const TextStyle(
            color: _ink,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in presets)
              ActionChip(
                label: Text(
                  preset == totalSantim
                      ? 'Exact'
                      : _formatMoney(preset).split('.').first,
                ),
                onPressed: () {
                  setState(() {
                    _cashReceivedController.text = _decimalBirr(preset);
                    _changeDueSantim = _calculateChange(totalSantim);
                    _checkoutError = null;
                  });
                },
                backgroundColor: _surface,
                side: const BorderSide(color: _outline),
                labelStyle: const TextStyle(
                  color: _forest,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Change Due',
                  style: TextStyle(
                    color: _mutedInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formatMoney(_changeDueSantim),
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCreditPanel(List<_SellCustomer> visibleCustomers) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Select Customer',
                style: TextStyle(
                  color: _ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _showNewCustomerForm = !_showNewCustomerForm;
                _customerFormError = null;
              }),
              style: TextButton.styleFrom(
                foregroundColor: _forest,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(
                _showNewCustomerForm ? 'Cancel' : '+ Add New Customer',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        TextField(
          controller: _customerSearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search by name or +251 phone...',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (_showNewCustomerForm) ...[
          const SizedBox(height: 12),
          Form(
            key: _newCustomerFormKey,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _outline),
              ),
              child: Column(
                children: [
                  TextFormField(
                    controller: _newCustomerNameController,
                    decoration: const InputDecoration(
                      hintText: 'Customer full name',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the customer name'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _newCustomerPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(hintText: '+251 91 ...'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the customer phone number'
                        : null,
                  ),
                  if (_customerFormError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _customerFormError!,
                      style: const TextStyle(color: _error, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: FilledButton(
                      onPressed: _saveAndSelectCustomer,
                      style: _primaryButtonStyle(),
                      child: const Text('Save & Select'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (visibleCustomers.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _outline),
            ),
            child: const Text(
              'No matching customers.',
              style: TextStyle(color: _mutedInk, fontSize: 13),
            ),
          )
        else
          _card(
            child: Column(
              children: [
                for (var index = 0; index < visibleCustomers.length; index++)
                  Column(
                    children: [
                      _customerRow(visibleCustomers[index]),
                      if (index != visibleCustomers.length - 1)
                        const Divider(height: 1, color: _outline),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _customerRow(_SellCustomer customer) {
    final selected = customer.id == _selectedCustomerId;
    return Material(
      color: selected ? _mint : Colors.white,
      child: InkWell(
        onTap: () => setState(() {
          _selectedCustomerId = customer.id;
          _checkoutError = null;
        }),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      customer.phone,
                      style: const TextStyle(color: _mutedInk, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Balance',
                    style: TextStyle(color: _mutedInk, fontSize: 11),
                  ),
                  Text(
                    _formatMoney(customer.balanceSantim),
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessView() {
    final isCredit = _paymentMethod == _PaymentMethod.credit;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 32,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      color: _mint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle,
                      size: 44,
                      color: _forest,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sale Completed!',
                    style: TextStyle(
                      color: _forest,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ref: TXN-2026-0842',
                    style: TextStyle(
                      color: _mutedInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: _outline),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: _cardShadow,
                    ),
                    child: Column(
                      children: [
                        _summaryRow(
                          'Total Amount',
                          _formatMoney(_saleTotalSantim),
                          valueColor: _forest,
                        ),
                        const SizedBox(height: 12),
                        _summaryRow('Payment Method', _salePaymentLabel),
                        if (!isCredit) ...[
                          const SizedBox(height: 12),
                          _summaryRow(
                            'Change Due',
                            _formatMoney(_saleChangeSantim),
                            valueColor: _forest,
                          ),
                        ],
                        const Divider(height: 24, color: _outline),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Sync Status',
                              style: TextStyle(color: _mutedInk, fontSize: 12),
                            ),
                            _badge(
                              _saleSyncLabel,
                              background: _saleSyncLabel == 'Synced'
                                  ? _mint
                                  : _orangeContainer,
                              foreground: _saleSyncLabel == 'Synced'
                                  ? _mintDark
                                  : _orangeInk,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: () =>
                  _showMessage('Receipt preview is not ready yet.'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _forest,
                side: const BorderSide(color: _outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: const Text('View Receipt'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: _startNewSale,
              icon: const Icon(Icons.add_shopping_cart, color: _orange),
              label: const Text('New Sale'),
              style: _primaryButtonStyle(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: _mutedInk, fontSize: 14),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor ?? _ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFullPageHeader({
    required String title,
    required IconData leading,
    required VoidCallback onLeadingPressed,
    String? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 12,
        20,
        12,
      ),
      color: _forest,
      child: Row(
        children: [
          IconButton(
            onPressed: onLeadingPressed,
            tooltip: 'Back',
            icon: Icon(leading, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              fixedSize: const Size(40, 40),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              trailing ?? '',
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _mint,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentMethodButton({
    required _PaymentMethod method,
    required IconData icon,
    required String label,
  }) {
    final selected = method == _paymentMethod;
    return SizedBox(
      height: 56,
      child: OutlinedButton.icon(
        onPressed: () => setState(() {
          _paymentMethod = method;
          _checkoutError = null;
        }),
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? _mintDark : _ink,
          backgroundColor: selected ? _mint : Colors.white,
          side: BorderSide(
            color: selected ? _forest : _outline,
            width: selected ? 2 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _quantityButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool primary = false,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon, color: _forest, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: primary ? _mint : _surface,
        fixedSize: const Size(36, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  Widget _badge(
    String text, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(24),
        boxShadow: _cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  ButtonStyle _primaryButtonStyle() {
    return FilledButton.styleFrom(
      backgroundColor: _forest,
      foregroundColor: Colors.white,
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    );
  }

  void _handleDestinationSelected(AppDestination destination) {
    AppNavigation.goTo(context, destination);
  }

  void _cycleSyncStatus() {
    setState(() {
      _syncStatus = _SyncStatus
          .values[(_syncStatus.index + 1) % _SyncStatus.values.length];
    });
  }

  void _openUnitSelector(_SellProduct product) {
    var selectedUnitIndex = 0;
    var quantity = 1;
    final quantityController = TextEditingController(text: '1');
    final available =
        product.sellableBaseStock - _quantityAlreadyInCart(product.id);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
      barrierColor: _forest.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final unit = product.units[selectedUnitIndex];
          final maxQuantity = available ~/ unit.stockStep;
          final subtotal = unit.priceSantim * quantity;
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                16,
                24,
                MediaQuery.viewInsetsOf(context).bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _outline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${_formatQuantity(product.stock)} ${product.stockUnit} available',
                              style: const TextStyle(
                                color: _mutedInk,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close unit selector',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close, color: _mutedInk),
                        style: IconButton.styleFrom(backgroundColor: _surface),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Selling Unit',
                    style: TextStyle(
                      color: _forest,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GridView.builder(
                    shrinkWrap: true,
                    itemCount: product.units.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          mainAxisExtent: 64,
                        ),
                    itemBuilder: (context, index) {
                      final unitOption = product.units[index];
                      final selected = index == selectedUnitIndex;
                      return OutlinedButton(
                        onPressed: () {
                          setSheetState(() {
                            selectedUnitIndex = index;
                            final newMax = available ~/ unitOption.stockStep;
                            quantity = quantity
                                .clamp(1, newMax < 1 ? 1 : newMax)
                                .toInt();
                            quantityController.text = '$quantity';
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          foregroundColor: _ink,
                          backgroundColor: selected ? _mint : Colors.white,
                          side: BorderSide(
                            color: selected ? _forest : _outline,
                            width: selected ? 2 : 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              unitOption.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              _formatMoney(unitOption.priceSantim),
                              style: const TextStyle(
                                color: _forest,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: _outline),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _quantityButton(
                          icon: Icons.remove,
                          label: 'Decrease quantity',
                          onPressed: quantity <= 1
                              ? () {}
                              : () => setSheetState(() {
                                  quantity--;
                                  quantityController.text = '$quantity';
                                }),
                        ),
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: quantityController,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                            ),
                            onChanged: (value) {
                              final parsed = int.tryParse(value);
                              setSheetState(() {
                                quantity = parsed == null || parsed < 1
                                    ? 1
                                    : parsed
                                          .clamp(
                                            1,
                                            maxQuantity < 1 ? 1 : maxQuantity,
                                          )
                                          .toInt();
                              });
                            },
                          ),
                        ),
                        _quantityButton(
                          icon: Icons.add,
                          label: 'Increase quantity',
                          primary: true,
                          onPressed: maxQuantity <= quantity
                              ? () {}
                              : () => setSheetState(() {
                                  quantity++;
                                  quantityController.text = '$quantity';
                                }),
                        ),
                      ],
                    ),
                  ),
                  if (maxQuantity < 1) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Not enough stock for this selling unit.',
                      style: TextStyle(color: _error, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Subtotal',
                          style: TextStyle(color: _mutedInk, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            _formatMoney(subtotal),
                            style: const TextStyle(
                              color: _forest,
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: maxQuantity < quantity
                          ? null
                          : () {
                              _addToCart(product, unit, quantity);
                              Navigator.pop(sheetContext);
                            },
                      icon: const Icon(Icons.add_shopping_cart),
                      label: const Text('Add to Cart'),
                      style: _primaryButtonStyle(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(quantityController.dispose);
  }

  void _addToCart(_SellProduct product, _SellUnit unit, int quantity) {
    setState(() {
      final existing = _cart.where(
        (line) => line.productId == product.id && line.unitId == unit.id,
      );
      if (existing.isNotEmpty) {
        existing.first.quantity += quantity;
      } else {
        _cart.add(
          _CartLine(
            productId: product.id,
            unitId: unit.id,
            name: product.name,
            unitLabel: unit.label,
            unitPriceSantim: unit.priceSantim,
            quantity: quantity,
            stockStep: unit.stockStep,
            quantityPerSaleUnitAtSale: unit.stockStep,
            unitType: unit.unitType,
          ),
        );
      }
    });
  }

  void _removeCartLine(_CartLine line) {
    setState(() => _cart.remove(line));
    if (_cart.isEmpty) setState(() => _view = _SellView.products);
  }

  void _decreaseCartLine(_CartLine line) {
    setState(() {
      if (line.quantity > 1) {
        line.quantity--;
      } else {
        _cart.remove(line);
        if (_cart.isEmpty) _view = _SellView.products;
      }
    });
  }

  void _increaseCartLine(_CartLine line) {
    final product = _products.firstWhere(
      (candidate) => candidate.id == line.productId,
    );
    final reserved = _cart
        .where((item) => item.productId == product.id)
        .fold<int>(0, (total, item) => total + item.quantity * item.stockStep);
    if ((product.sellableBaseStock - reserved) < line.stockStep) return;
    setState(() => line.quantity++);
  }

  void _openCheckout() {
    final roundedCash = ((_cartTotalSantim + 4999) ~/ 5000) * 5000;
    setState(() {
      _view = _SellView.checkout;
      _paymentMethod = _PaymentMethod.cash;
      _selectedCustomerId = null;
      _customerSearchController.clear();
      _cashReceivedController.text = _decimalBirr(roundedCash);
      _changeDueSantim = roundedCash - _cartTotalSantim;
      _checkoutError = null;
      _showNewCustomerForm = false;
      _customerFormError = null;
    });
  }

  int _calculateChange(int totalSantim) {
    final receivedSantim = _parseBirrToSantim(_cashReceivedController.text);
    return receivedSantim > totalSantim ? receivedSantim - totalSantim : 0;
  }

  Future<void> _saveAndSelectCustomer() async {
    if (!_newCustomerFormKey.currentState!.validate()) {
      setState(() => _customerFormError = 'Complete both customer fields.');
      return;
    }

    final name = _newCustomerNameController.text.trim();
    final phone = _newCustomerPhoneController.text.trim();
    try {
      final allCustomers =
          await (widget.database.select(widget.database.customers)..where(
                (customer) =>
                    customer.shopId.equals(_shopId) &
                    customer.deletedAt.isNull(),
              ))
              .get();
      final normalizedPhone = phone.replaceAll(RegExp(r'\s+'), '');
      final existing = allCustomers.where(
        (customer) =>
            customer.phone.replaceAll(RegExp(r'\s+'), '') == normalizedPhone,
      );
      final customerId = existing.isNotEmpty
          ? existing.first.id
          : const Uuid().v4();
      if (existing.isEmpty) {
        await widget.database
            .into(widget.database.customers)
            .insert(
              CustomersCompanion.insert(
                id: Value(customerId),
                shopId: _shopId,
                name: name,
                phone: phone,
              ),
            );
      }

      if (!mounted) return;
      setState(() {
        final customerRow = existing.isNotEmpty ? existing.first : null;
        final customer = _SellCustomer(
          id: customerId,
          name: customerRow?.name ?? name,
          phone: customerRow?.phone ?? phone,
          balanceSantim:
              _customers
                  .where((item) => item.id == customerId)
                  .firstOrNull
                  ?.balanceSantim ??
              0,
        );
        _customers.removeWhere((item) => item.id == customerId);
        _customers.insert(0, customer);
        _selectedCustomerId = customerId;
        _customerSearchController.clear();
        _newCustomerNameController.clear();
        _newCustomerPhoneController.clear();
        _showNewCustomerForm = false;
        _customerFormError = null;
        _checkoutError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _customerFormError = 'Could not save customer: $error');
    }
  }

  Future<void> _completeSale() async {
    if (_cart.isEmpty) {
      setState(
        () => _checkoutError = 'Add a product before completing a sale.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _checkoutError = null;
    });

    try {
      final saleId = const Uuid().v4();
      final now = DateTime.now();
      final paymentMethod = _paymentMethod;
      final selectedCustomerId = _selectedCustomerId;
      final cashReceivedText = _cashReceivedController.text;
      final shopId = _shopId;
      final userId = _userId;
      final cartSnapshot = _cart
          .map(
            (line) => _CartLine(
              productId: line.productId,
              unitId: line.unitId,
              name: line.name,
              unitLabel: line.unitLabel,
              unitPriceSantim: line.unitPriceSantim,
              quantity: line.quantity,
              stockStep: line.stockStep,
              quantityPerSaleUnitAtSale: line.quantityPerSaleUnitAtSale,
              unitType: line.unitType,
            ),
          )
          .toList();
      final (
        totalSantim,
        changeSantim,
        paymentLabel,
      ) = await widget.database.transaction(() async {
        Customer? creditCustomer;
        if (paymentMethod == _PaymentMethod.credit) {
          final customerId = selectedCustomerId;
          if (customerId == null) {
            throw const _SaleValidationException(
              'Please select a customer for credit sales.',
            );
          }
          creditCustomer =
              await (widget.database.select(widget.database.customers)..where(
                    (customer) =>
                        customer.id.equals(customerId) &
                        customer.shopId.equals(shopId) &
                        customer.deletedAt.isNull(),
                  ))
                  .getSingleOrNull();
          if (creditCustomer == null ||
              creditCustomer.name.trim().isEmpty ||
              creditCustomer.phone.trim().isEmpty) {
            throw const _SaleValidationException(
              'Credit sales need a customer name and phone number.',
            );
          }
        }

        final productsById = <String, Product>{};
        final unitsById = <String, ProductUnit>{};
        var saleTotal = 0;
        for (final line in cartSnapshot) {
          final product =
              productsById[line.productId] ??
              await (widget.database.select(widget.database.products)..where(
                    (row) =>
                        row.id.equals(line.productId) &
                        row.shopId.equals(shopId) &
                        row.deletedAt.isNull() &
                        row.active.equals(true),
                  ))
                  .getSingleOrNull();
          if (product == null) {
            throw _SaleValidationException(
              '${line.name} is no longer available.',
            );
          }
          productsById[line.productId] = product;

          final unit =
              await (widget.database.select(widget.database.productUnits)
                    ..where(
                      (row) =>
                          row.id.equals(line.unitId) &
                          row.productId.equals(line.productId) &
                          row.unitRole.equals('sale'),
                    ))
                  .getSingleOrNull();
          if (unit == null ||
              unit.sellingPriceSantim == null ||
              unit.quantityInStockUnits <= 0) {
            throw _SaleValidationException(
              'The selling unit for ${line.name} is no longer available.',
            );
          }
          if (unit.sellingPriceSantim != line.unitPriceSantim ||
              unit.quantityInStockUnits != line.quantityPerSaleUnitAtSale) {
            throw _SaleValidationException(
              'The price or unit for ${line.name} changed. Remove it from the cart and add it again.',
            );
          }
          unitsById[line.unitId] = unit;
          saleTotal += unit.sellingPriceSantim! * line.quantity;
        }

        final receivedSantim = paymentMethod == _PaymentMethod.cash
            ? _parseBirrToSantim(cashReceivedText)
            : saleTotal;
        if (paymentMethod == _PaymentMethod.cash &&
            receivedSantim < saleTotal) {
          throw _SaleValidationException(
            'Amount received must be at least ${_formatMoney(saleTotal)}.',
          );
        }

        final linesByProduct = <String, List<_CartLine>>{};
        for (final line in cartSnapshot) {
          linesByProduct.putIfAbsent(line.productId, () => []).add(line);
        }
        final preparedLines = <_PreparedSaleLine>[];
        for (final entry in linesByProduct.entries) {
          final product = productsById[entry.key]!;
          final stockUnit =
              await (widget.database.select(widget.database.productUnits)
                    ..where(
                      (unit) =>
                          unit.productId.equals(product.id) &
                          unit.unitRole.equals('stock'),
                    ))
                  .getSingleOrNull();
          if (stockUnit == null || stockUnit.quantityInStockUnits <= 0) {
            throw _SaleValidationException(
              '${product.name} has an invalid stock conversion.',
            );
          }

          final batchRows = await (widget.database.select(
            widget.database.stockBatches,
          )..where((batch) => batch.productId.equals(product.id))).get();
          final movementRows = await (widget.database.select(
            widget.database.stockMovements,
          )..where((movement) => movement.productId.equals(product.id))).get();
          final productStock = movementRows.fold<int>(
            0,
            (total, movement) => total + movement.quantityDelta,
          );
          final batches = _buildBatches(
            batchRows,
            movementRows,
            productStock < 0 ? 0 : productStock,
          );
          final sellableBatches = batches
              .where((batch) => !batch.isExpired)
              .toList();
          final requestedQuantity = entry.value.fold<int>(
            0,
            (total, line) => total + line.quantity * line.stockStep,
          );
          final availableQuantity = sellableBatches.fold<int>(
            0,
            (total, batch) => total + batch.remainingQuantity,
          );
          if (requestedQuantity > availableQuantity) {
            throw _SaleValidationException(
              'Not enough unexpired stock for ${product.name}.',
            );
          }

          for (final line in entry.value) {
            var remainingQuantity = line.quantity * line.stockStep;
            final allocations = <_BatchAllocation>[];
            var costNumerator = 0;
            for (final batch in sellableBatches) {
              if (remainingQuantity == 0) break;
              if (batch.remainingQuantity <= 0) continue;
              final allocated = batch.remainingQuantity < remainingQuantity
                  ? batch.remainingQuantity
                  : remainingQuantity;
              batch.remainingQuantity -= allocated;
              remainingQuantity -= allocated;
              costNumerator += batch.costSantim * allocated;
              allocations.add(
                _BatchAllocation(batch: batch, quantity: allocated),
              );
            }
            if (remainingQuantity != 0) {
              throw _SaleValidationException(
                'Not enough unexpired stock for ${product.name}.',
              );
            }
            final totalCostSantim = _roundRatio(
              costNumerator,
              stockUnit.quantityInStockUnits,
            );
            preparedLines.add(
              _PreparedSaleLine(
                cartLine: line,
                product: product,
                unit: unitsById[line.unitId]!,
                allocations: allocations,
                costPriceSantim: _roundRatio(totalCostSantim, line.quantity),
              ),
            );
          }
        }

        await widget.database
            .into(widget.database.sales)
            .insert(
              SalesCompanion.insert(
                id: Value(saleId),
                shopId: _shopId,
                soldAt: now,
                userId: userId,
                paymentMethod: paymentMethod.name,
                customerId: Value(creditCustomer?.id),
              ),
            );

        for (final prepared in preparedLines) {
          final line = prepared.cartLine;
          final saleItemId = const Uuid().v4();
          await widget.database
              .into(widget.database.saleItems)
              .insert(
                SaleItemsCompanion.insert(
                  id: Value(saleItemId),
                  saleId: saleId,
                  productId: Value(prepared.product.id),
                  productNameSnapshot: prepared.product.name,
                  unitLabelSnapshot: prepared.unit.label,
                  quantityInBaseUnits: line.quantity * line.stockStep,
                  quantityPerSaleUnitAtSale: prepared.unit.quantityInStockUnits,
                  sellingPriceSantimAtSale: prepared.unit.sellingPriceSantim!,
                  costPriceSantimAtSale: prepared.costPriceSantim,
                ),
              );
          for (final allocation in prepared.allocations) {
            await widget.database
                .into(widget.database.stockMovements)
                .insert(
                  StockMovementsCompanion.insert(
                    productId: prepared.product.id,
                    batchId: Value(allocation.batch.id),
                    movementType: 'sale',
                    quantityDelta: -allocation.quantity,
                    occurredAt: now,
                    userId: userId,
                    relatedSaleId: Value(saleId),
                    relatedSaleItemId: Value(saleItemId),
                  ),
                );
          }
        }

        return (
          saleTotal,
          paymentMethod == _PaymentMethod.cash ? receivedSantim - saleTotal : 0,
          paymentMethod == _PaymentMethod.credit
              ? 'Credit (${creditCustomer!.name})'
              : 'Cash',
        );
      });

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _salePaymentLabel = paymentLabel;
        _saleChangeSantim = changeSantim;
        _saleTotalSantim = totalSantim;
        if (_syncStatus == _SyncStatus.synced) {
          _saleSyncLabel = 'Synced';
        } else {
          _syncStatus = _SyncStatus.waiting;
          _saleSyncLabel = 'Waiting to sync';
        }
        _view = _SellView.success;
      });
      await _loadSaleData();
    } on _SaleValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _checkoutError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _checkoutError = 'Could not complete sale: $error';
      });
    }
  }

  void _startNewSale() {
    setState(() {
      _cart.clear();
      _selectedCustomerId = null;
      _view = _SellView.products;
      _paymentMethod = _PaymentMethod.cash;
      _checkoutError = null;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  int _quantityAlreadyInCart(String productId) {
    return _cart
        .where((line) => line.productId == productId)
        .fold<int>(0, (total, line) => total + line.quantity * line.stockStep);
  }

  static String _formatMoney(int santim) {
    final birr = santim ~/ 100;
    final cents = (santim % 100).toString().padLeft(2, '0');
    final groupedBirr = birr.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return 'ETB $groupedBirr.$cents';
  }

  static String _decimalBirr(int santim) {
    return '${santim ~/ 100}.${(santim % 100).toString().padLeft(2, '0')}';
  }

  static int _parseBirrToSantim(String text) {
    final value = double.tryParse(text.trim()) ?? 0;
    return (value * 100).round();
  }

  static String _formatQuantity(double quantity) {
    return quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toString();
  }

  static const _cardShadow = [
    BoxShadow(color: Color(0x140B3D2E), offset: Offset(0, 6), blurRadius: 16),
    BoxShadow(color: Color(0x0A0B3D2E), offset: Offset(0, 1), blurRadius: 4),
  ];
}

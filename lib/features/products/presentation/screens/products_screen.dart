import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_input_label.dart';
import 'package:ohana/core/presentation/widgets/app_offline_notice.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/products/data/product_image_service.dart';
import 'package:ohana/features/products/presentation/widgets/product_image_avatar.dart';
import 'package:uuid/uuid.dart';

const _forest = Color(0xFF0B3D2E);
const _orange = Color(0xFFFF9F1C);
const _cream = Color(0xFFFBF9F3);
const _ink = Color(0xFF1B1C19);
const _mutedInk = Color(0xFF414944);
const _outline = Color(0xFFDCE4DF);
const _mint = Color(0xFFCAFCE5);
const _mintInk = Color(0xFF002116);
const _surface = Color(0xFFF2F1EB);
const _orangeContainer = Color(0xFFFFDCBC);
const _orangeInk = Color(0xFF2C1700);
const _error = Color(0xFFBA1A1A);

enum _InventoryStatus { normal, low, expiring, expired, out }

enum _ProductsView { list, details, form }

enum _SellingUnitType {
  piece('Piece'),
  weight('Weight (kg or g)'),
  volume('Volume (L or ml)'),
  pack('Pack'),
  singleFromPack('Single item from a pack');

  const _SellingUnitType(this.label);

  final String label;
}

class _ProductUnitConfig {
  const _ProductUnitConfig({
    required this.baseStockUnit,
    required this.stockUnitLabel,
    required this.stockUnitQuantity,
    required this.saleUnitQuantity,
    required this.saleUnitLabel,
  });

  final String baseStockUnit;
  final String stockUnitLabel;
  final int stockUnitQuantity;
  final int saleUnitQuantity;
  final String saleUnitLabel;
}

class _InventoryProduct {
  _InventoryProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.sellingUnitType,
    required this.sellingUnitLabel,
    required this.costSantim,
    required this.priceSantim,
    required this.stock,
    required this.unit,
    required this.baseStockUnit,
    required this.stockUnitQuantity,
    required this.saleUnitQuantity,
    required this.threshold,
    required this.expiry,
    required this.itemsPerPack,
    required this.imagePath,
  });

  final String id;
  String name;
  String category;
  _SellingUnitType sellingUnitType;
  String sellingUnitLabel;
  int costSantim;
  int priceSantim;
  double stock;
  String unit;
  String baseStockUnit;
  int stockUnitQuantity;
  int saleUnitQuantity;
  double threshold;
  DateTime? expiry;
  int? itemsPerPack;
  String? imagePath;
  bool pendingSync = false;

  _InventoryStatus get status {
    if (stock <= 0) return _InventoryStatus.out;
    final expiryDate = expiry;
    if (expiryDate != null) {
      final today = DateUtils.dateOnly(DateTime.now());
      final daysLeft = DateUtils.dateOnly(expiryDate).difference(today).inDays;
      if (daysLeft < 0) return _InventoryStatus.expired;
      if (daysLeft <= 7) return _InventoryStatus.expiring;
    }
    if (stock <= threshold) return _InventoryStatus.low;
    return _InventoryStatus.normal;
  }
}

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({
    super.key,
    required this.database,
    this.initialStatus = 'All',
    this.openAddForm = false,
  });

  final AppDatabase database;
  final String initialStatus;
  final bool openAddForm;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _newCategoryController = TextEditingController();
  final _itemsPerPackController = TextEditingController();
  final _packPriceController = TextEditingController();
  final _boxSizeController = TextEditingController();
  final _boxPriceController = TextEditingController();
  final _costController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();
  final _unitController = TextEditingController();
  final _thresholdController = TextEditingController();
  final _productImageService = ProductImageService();

  final List<_InventoryProduct> _products = [];
  final List<String> _categories = [];

  late String _activeStatus;
  String _activeCategory = 'All Categories';
  _SyncStatus _syncStatus = _SyncStatus.synced;
  _ProductsView _view = _ProductsView.list;
  _InventoryProduct? _activeProduct;
  _InventoryProduct? _editingProduct;
  _SellingUnitType _selectedUnitType = _SellingUnitType.piece;
  DateTime? _formExpiryDate;
  Uint8List? _selectedImageBytes;
  bool _removeProductImage = false;
  String _selectedCategory = '';
  bool _formReturnToDetails = false;
  int _catalogCount = 0;
  bool _isLoading = true;
  String? _loadError;
  late String _shopId;
  late String _userId;

  static const _statusFilters = [
    'All',
    'Low Stock',
    'Expiring Soon',
    'Expired',
  ];

  @override
  void initState() {
    super.initState();
    _activeStatus = widget.initialStatus;
    if (widget.openAddForm) {
      _loadProducts().then((_) {
        if (mounted && _loadError == null) _openForm();
      });
    } else {
      _loadProducts();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
    _newCategoryController.dispose();
    _itemsPerPackController.dispose();
    _packPriceController.dispose();
    _boxSizeController.dispose();
    _boxPriceController.dispose();
    _costController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _unitController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final shop = await widget.database
          .select(widget.database.shops)
          .getSingle();
      final users =
          await (widget.database.select(widget.database.users)..where(
                (user) =>
                    user.shopId.equals(shop.id) & user.active.equals(true),
              ))
              .get();
      if (users.isEmpty) {
        throw StateError('No active user is available for this shop.');
      }

      final categoryRows =
          await (widget.database.select(widget.database.categories)..where(
                (category) =>
                    category.shopId.equals(shop.id) &
                    category.deletedAt.isNull(),
              ))
              .get();
      final productRows =
          await (widget.database.select(widget.database.products)..where(
                (product) =>
                    product.shopId.equals(shop.id) & product.deletedAt.isNull(),
              ))
              .get();
      final productIds = productRows.map((product) => product.id).toList();
      final unitRows = <ProductUnit>[];
      final batchRows = <StockBatche>[];
      final movementRows = <StockMovement>[];
      if (productIds.isNotEmpty) {
        unitRows.addAll(
          await (widget.database.select(
            widget.database.productUnits,
          )..where((unit) => unit.productId.isIn(productIds))).get(),
        );
        batchRows.addAll(
          await (widget.database.select(
            widget.database.stockBatches,
          )..where((batch) => batch.productId.isIn(productIds))).get(),
        );
        movementRows.addAll(
          await (widget.database.select(
            widget.database.stockMovements,
          )..where((movement) => movement.productId.isIn(productIds))).get(),
        );
      }

      final categoriesById = {
        for (final category in categoryRows) category.id: category.name,
      };
      final unitsByProduct = <String, List<ProductUnit>>{};
      for (final unit in unitRows) {
        unitsByProduct.putIfAbsent(unit.productId, () => []).add(unit);
      }
      final batchesByProduct = <String, List<StockBatche>>{};
      for (final batch in batchRows) {
        batchesByProduct.putIfAbsent(batch.productId, () => []).add(batch);
      }
      final stockByProduct = <String, int>{};
      final stockByBatch = <String, int>{};
      for (final movement in movementRows) {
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

      final loadedProducts = <_InventoryProduct>[];
      for (final row in productRows) {
        final productUnits = unitsByProduct[row.id] ?? [];
        if (productUnits.isEmpty) {
          throw StateError('Product "${row.name}" has no unit records.');
        }
        final saleUnit = productUnits.firstWhere(
          (unit) => unit.unitRole == 'sale',
          orElse: () => productUnits.first,
        );
        final stockUnit = productUnits.firstWhere(
          (unit) => unit.unitRole == 'stock',
          orElse: () => saleUnit,
        );
        if (stockUnit.quantityInStockUnits <= 0) {
          throw StateError('Product "${row.name}" has an invalid stock unit.');
        }

        final productBatches = batchesByProduct[row.id] ?? [];
        productBatches.sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
        final expiryBatches =
            productBatches
                .where(
                  (batch) =>
                      batch.expiryDate != null &&
                      (stockByBatch[batch.id] ?? batch.receivedQuantity) > 0,
                )
                .toList()
              ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
        final sellingUnitType = _SellingUnitType.values.firstWhere(
          (unitType) => unitType.name == saleUnit.unitType,
          orElse: () => _SellingUnitType.piece,
        );
        final baseStockQuantity = stockByProduct[row.id] ?? 0;
        loadedProducts.add(
          _InventoryProduct(
            id: row.id,
            name: row.name,
            category: categoriesById[row.categoryId] ?? 'Uncategorised',
            sellingUnitType: sellingUnitType,
            sellingUnitLabel: saleUnit.label,
            costSantim: productBatches.isEmpty
                ? 0
                : productBatches.first.purchaseCostSantimPerStockUnit,
            priceSantim: saleUnit.sellingPriceSantim ?? 0,
            stock: baseStockQuantity / stockUnit.quantityInStockUnits,
            unit: stockUnit.label,
            baseStockUnit: row.baseStockUnit,
            stockUnitQuantity: stockUnit.quantityInStockUnits,
            saleUnitQuantity: saleUnit.quantityInStockUnits,
            threshold: row.reorderThreshold / stockUnit.quantityInStockUnits,
            expiry: expiryBatches.isEmpty
                ? null
                : expiryBatches.first.expiryDate,
            itemsPerPack: sellingUnitType == _SellingUnitType.singleFromPack
                ? stockUnit.quantityInStockUnits
                : null,
            imagePath: row.imagePath,
          ),
        );
      }
      loadedProducts.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

      if (!mounted) return;
      _shopId = shop.id;
      _userId = users.first.id;
      final productsById = {
        for (final product in loadedProducts) product.id: product,
      };
      setState(() {
        _products
          ..clear()
          ..addAll(loadedProducts);
        _categories
          ..clear()
          ..addAll(categoryRows.map((category) => category.name));
        _catalogCount = loadedProducts.length;
        _activeProduct = _activeProduct == null
            ? null
            : productsById[_activeProduct!.id];
        _editingProduct = _editingProduct == null
            ? null
            : productsById[_editingProduct!.id];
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

  List<_InventoryProduct> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    return _products.where((product) {
        final matchesCategory =
            _activeCategory == 'All Categories' ||
            product.category == _activeCategory;
        final matchesSearch =
            query.isEmpty ||
            product.name.toLowerCase().contains(query) ||
            product.category.toLowerCase().contains(query);
        final matchesStatus = switch (_activeStatus) {
          'Low Stock' => product.status == _InventoryStatus.low,
          'Expiring Soon' => product.status == _InventoryStatus.expiring,
          'Expired' => product.status == _InventoryStatus.expired,
          _ => true,
        };
        return matchesCategory && matchesSearch && matchesStatus;
      }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: switch (_view) {
            _ProductsView.list => _buildListView(),
            _ProductsView.details => _buildDetailsView(),
            _ProductsView.form => _buildFormView(),
          },
        ),
      ),
    );
  }

  Widget _buildListView() {
    final visibleProducts = _visibleProducts;
    return Stack(
      children: [
        Column(
          children: [
            _buildListHeader(),
            if (_syncStatus != _SyncStatus.synced) _buildOfflineBanner(),
            _buildFilters(),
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
                          'Inventory',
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
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(color: _forest),
                            )
                          : _loadError != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Could not load products: $_loadError',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: _error),
                                  ),
                                  TextButton(
                                    onPressed: _loadProducts,
                                    child: const Text('Try again'),
                                  ),
                                ],
                              ),
                            )
                          : _products.isEmpty
                          ? _buildEmptyInventory()
                          : visibleProducts.isEmpty
                          ? _buildNoMatchingProducts()
                          : _buildProductList(visibleProducts),
                    ),
                  ],
                ),
              ),
            ),
            AppBottomNavigationBar(
              selectedDestination: AppDestination.products,
              onDestinationSelected: _handleDestinationSelected,
            ),
          ],
        ),
        Positioned(
          right: 20,
          bottom: MediaQuery.paddingOf(context).bottom + 84,
          child: FloatingActionButton.extended(
            onPressed: () => _openForm(),
            backgroundColor: _forest,
            foregroundColor: Colors.white,
            elevation: 8,
            icon: const Icon(Icons.add),
            label: const Text('Add Product'),
          ),
        ),
      ],
    );
  }

  Widget _buildListHeader() {
    return AppScreenHeader(
      title: 'Products',
      subtitle: '$_catalogCount ${_catalogCount == 1 ? 'Product' : 'Products'}',
      bottomPadding: 24,
      subtitleGap: 0,
      subtitleFontWeight: FontWeight.w600,
      trailing: AppSyncStatusPill(database: widget.database),
    );
  }

  Widget _buildOfflineBanner() {
    final waiting = _syncStatus == _SyncStatus.waiting;
    return AppOfflineNotice(
      icon: waiting ? Icons.sync : Icons.cloud_off,
      message: waiting
          ? 'Local inventory changes saved on device. Waiting for connection to sync.'
          : 'Offline mode: product additions, edits, and restocks save on device and sync when online.',
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      lineHeight: 1.35,
    );
  }

  Widget _buildFilters() {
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
          _filterChips(
            values: _statusFilters,
            selected: _activeStatus,
            height: 34,
            activeColor: _forest,
            onSelected: (value) => setState(() => _activeStatus = value),
          ),
          const SizedBox(height: 4),
          _filterChips(
            values: ['All Categories', ..._categories],
            selected: _activeCategory,
            height: 32,
            activeColor: _forest,
            onSelected: (value) => setState(() => _activeCategory = value),
          ),
        ],
      ),
    );
  }

  Widget _filterChips({
    required List<String> values,
    required String selected,
    required double height,
    required Color activeColor,
    required ValueChanged<String> onSelected,
  }) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = values[index];
          final active = selected == value;
          return ChoiceChip(
            label: Text(value),
            selected: active,
            onSelected: (_) => onSelected(value),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            labelStyle: TextStyle(
              color: active ? Colors.white : _mutedInk,
              fontSize: height == 34 ? 13 : 12,
              fontWeight: FontWeight.w500,
            ),
            backgroundColor: Colors.white,
            selectedColor: activeColor,
            side: BorderSide(color: active ? activeColor : _outline),
            shape: const StadiumBorder(),
          );
        },
      ),
    );
  }

  Widget _buildProductList(List<_InventoryProduct> products) {
    return _card(
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: products.length,
        separatorBuilder: (_, _) => const Divider(height: 1, color: _outline),
        itemBuilder: (context, index) => _productRow(products[index]),
      ),
    );
  }

  Widget _productRow(_InventoryProduct product) {
    final status = product.status;
    final price =
        '${_formatMoney(product.priceSantim)}${product.unit == 'kg' ? '/kg' : ''}';
    final expiryMeta = product.expiry == null
        ? ''
        : ' · Exp: ${_formatDate(product.expiry!)}';

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => setState(() {
          _activeProduct = product;
          _view = _ProductsView.details;
        }),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ProductImageAvatar(imagePath: product.imagePath),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (product.pendingSync)
                          _badge(
                            'Pending sync',
                            background: _orangeContainer,
                            foreground: _orangeInk,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${product.category} · ${_formatQuantity(product.stock)} ${product.unit}$expiryMeta',
                      style: const TextStyle(
                        color: _mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          price,
                          style: const TextStyle(
                            color: _forest,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _statusBadge(status),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: _mutedInk, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoMatchingProducts() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(24),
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
            'Try another product name or reset your filters.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _mutedInk, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyInventory() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(24),
        boxShadow: _cardShadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _mint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.inventory_2, color: _forest, size: 34),
          ),
          const SizedBox(height: 16),
          const Text(
            'Your inventory is empty',
            style: TextStyle(
              color: _forest,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Start by adding your first product.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _mutedInk, fontSize: 14),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Add Your First Product'),
            style: _primaryButtonStyle(),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsView() {
    final product = _activeProduct;
    if (product == null) {
      return const SizedBox.shrink();
    }
    final status = product.status;
    final profit = product.priceSantim - product.costSantim;
    final margin = product.priceSantim > 0
        ? profit / product.priceSantim * 100
        : 0.0;

    return Column(
      children: [
        Container(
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
                tooltip: 'Back to products',
                onPressed: () => setState(() => _view = _ProductsView.list),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  fixedSize: const Size(40, 40),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      product.category,
                      style: const TextStyle(color: _mint, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (product.pendingSync)
                _badge(
                  'Waiting to sync',
                  background: _orangeContainer,
                  foreground: _orangeInk,
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionCard(
                  title: 'Product Information',
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: _statusBadge(status),
                      ),
                      _detailLine('Product Name', product.name),
                      _detailLine('Category', product.category),
                      _detailLine('Selling Unit', product.sellingUnitLabel),
                      _detailLine(
                        'Current Stock',
                        '${_formatQuantity(product.stock)} ${product.unit}',
                      ),
                      _detailLine(
                        'Expiry Date',
                        product.expiry == null
                            ? 'N/A'
                            : _formatDate(product.expiry!),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Financial Information',
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _financialTile(
                              'Cost Price',
                              _formatMoney(product.costSantim),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _financialTile(
                              'Selling Price',
                              _formatMoney(product.priceSantim),
                              highlighted: true,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24, color: _outline),
                      Row(
                        children: [
                          Expanded(
                            child: _financialMetric(
                              'Profit per Selling Unit',
                              _formatMoney(profit),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _financialMetric(
                              'Profit Margin',
                              '${margin.toStringAsFixed(1)}%',
                              alignEnd: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Stock Information',
                  child: Column(
                    children: [
                      _detailLine(
                        'Available Stock',
                        '${_formatQuantity(product.stock)} ${product.unit}',
                      ),
                      _detailLine(
                        'Low-Stock Threshold',
                        '${_formatQuantity(product.threshold)} ${product.unit}',
                      ),
                      _detailLine('Stock Status', _statusLabel(status)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: () => _showRestockSheet(product),
                    icon: const Icon(Icons.add_box, color: _orange),
                    label: const Text('Restock'),
                    style: _primaryButtonStyle(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openForm(product: product),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit Product'),
                        style: _secondaryButtonStyle(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmDelete(product),
                        icon: const Icon(Icons.delete, size: 18),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _error,
                          backgroundColor: _error.withValues(alpha: 0.08),
                          side: BorderSide(
                            color: _error.withValues(alpha: 0.25),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormView() {
    return Column(
      children: [
        Container(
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
                tooltip: 'Cancel and go back',
                onPressed: _closeForm,
                icon: const Icon(Icons.close, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  fixedSize: const Size(40, 40),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _editingProduct == null ? 'Add Product' : 'Edit Product',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _sectionCard(
                  title: 'Product Photo',
                  child: Column(
                    children: [
                      ProductImageAvatar(
                        imagePath: _removeProductImage
                            ? null
                            : _selectedImageBytes == null
                            ? _editingProduct?.imagePath
                            : null,
                        imageBytes: _selectedImageBytes,
                        size: 96,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _chooseProductImage(camera: false),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Choose photo'),
                          ),
                          if (!kIsWeb &&
                              defaultTargetPlatform != TargetPlatform.linux)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _chooseProductImage(camera: true),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Take photo'),
                            ),
                          if (_selectedImageBytes != null ||
                              (_editingProduct?.imagePath != null &&
                                  !_removeProductImage))
                            TextButton.icon(
                              onPressed: _clearProductImage,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Remove'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Basic Information',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _formField(
                        label: 'Product Name',
                        controller: _nameController,
                        hint: 'e.g. Ambo Water 1L',
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Product name is required.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      const AppInputLabel('Category'),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedCategory,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        items: [
                          for (final category in _categories)
                            DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                          const DropdownMenuItem(
                            value: '__new__',
                            child: Text('+ Create new category...'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedCategory = value);
                          }
                        },
                      ),
                      if (_selectedCategory == '__new__') ...[
                        const SizedBox(height: 12),
                        _formField(
                          label: 'New Category Name',
                          controller: _newCategoryController,
                          hint: 'e.g. Spices',
                          validator: (value) =>
                              _selectedCategory == '__new__' &&
                                  (value == null || value.trim().isEmpty)
                              ? 'Enter a name for the new category.'
                              : null,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Selling Unit Configuration',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final unitType in _SellingUnitType.values)
                            ChoiceChip(
                              label: Text(unitType.label),
                              selected: unitType == _selectedUnitType,
                              onSelected: (_) =>
                                  setState(() => _selectedUnitType = unitType),
                              showCheckmark: false,
                              labelStyle: TextStyle(
                                color: unitType == _selectedUnitType
                                    ? Colors.white
                                    : _ink,
                                fontSize: 12,
                              ),
                              backgroundColor: _cream,
                              selectedColor: _forest,
                              side: BorderSide(
                                color: unitType == _selectedUnitType
                                    ? _forest
                                    : _outline,
                              ),
                            ),
                        ],
                      ),
                      if (_selectedUnitType ==
                          _SellingUnitType.singleFromPack) ...[
                        const Divider(height: 24, color: _outline),
                        _formField(
                          label: 'Items per pack',
                          controller: _itemsPerPackController,
                          hint: 'e.g. 12',
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (_selectedUnitType !=
                                _SellingUnitType.singleFromPack) {
                              return null;
                            }
                            final count = int.tryParse(value ?? '');
                            return count == null || count < 2
                                ? 'Enter at least 2 items per pack.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _formField(
                          label: 'Pack Price (ETB)',
                          controller: _packPriceController,
                          hint: 'e.g. 120.00',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: _validateOptionalPackPrice,
                        ),
                        const SizedBox(height: 12),
                        _formField(
                          label: 'Packs per box (optional)',
                          controller: _boxSizeController,
                          hint: 'e.g. 10',
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if ((value ?? '').trim().isEmpty) return null;
                            final count = int.tryParse(value!);
                            return count == null || count < 2
                                ? 'Enter at least 2 packs per box.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _formField(
                          label: 'Box Price (ETB)',
                          controller: _boxPriceController,
                          hint: 'e.g. 1000.00',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: _validateOptionalBoxPrice,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Supports selling both complete packs and individual items with automatic stock conversion.',
                          style: TextStyle(color: _mutedInk, fontSize: 12),
                        ),
                      ] else if (_selectedUnitType != _SellingUnitType.pack) ...[
                        const Divider(height: 24, color: _outline),
                        _formField(
                          label: 'Items per pack (optional)',
                          controller: _itemsPerPackController,
                          hint: 'e.g. 24',
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            final size = (value ?? '').trim();
                            if (size.isEmpty &&
                                _packPriceController.text.trim().isEmpty) {
                              return null;
                            }
                            final count = int.tryParse(size);
                            return count == null || count < 2
                                ? 'Enter at least 2 items per pack.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _formField(
                          label: 'Pack Price (ETB)',
                          controller: _packPriceController,
                          hint: 'e.g. 120.00',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: _validateOptionalPackPrice,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Pricing',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _formField(
                              label: 'Cost Price (ETB)',
                              controller: _costController,
                              hint: '40.00',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                final amount = _parseBirr(value);
                                return amount == null || amount < 0
                                    ? 'Enter a valid cost.'
                                    : null;
                              },
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _formField(
                              label: 'Selling Price (ETB)',
                              controller: _priceController,
                              hint: '55.00',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                final amount = _parseBirr(value);
                                return amount == null || amount <= 0
                                    ? 'Enter a valid price.'
                                    : null;
                              },
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _mint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Text(
                              'Profit Preview',
                              style: TextStyle(color: _mintInk, fontSize: 12),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _profitPreview,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: _forest,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Inventory',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _formField(
                              label: 'Stock Quantity',
                              controller: _stockController,
                              hint: '24',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                final stock = double.tryParse(value ?? '');
                                return stock == null || stock < 0
                                    ? 'Enter a valid stock quantity.'
                                    : null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _formField(
                              label: 'Measurement Unit',
                              controller: _unitController,
                              hint: 'bottles, kg, packs',
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Enter a measurement unit.'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _formField(
                        label: 'Low-Stock Alert Threshold',
                        controller: _thresholdController,
                        hint: '5',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          final threshold = double.tryParse(value);
                          return threshold == null || threshold < 0
                              ? 'Enter a valid threshold.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                      const AppInputLabel('Expiry Date (optional)'),
                      OutlinedButton.icon(
                        onPressed: _chooseExpiryDate,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(
                          _formExpiryDate == null
                              ? 'Choose expiry date'
                              : _formatDate(_formExpiryDate!),
                          textAlign: TextAlign.start,
                        ),
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          foregroundColor: _ink,
                          side: const BorderSide(color: _outline),
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Leave blank for non-perishable items such as sugar or detergent.',
                        style: TextStyle(color: _mutedInk, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _saveProduct,
                    style: _primaryButtonStyle(),
                    child: const Text('Save Product'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String get _profitPreview {
    final cost = _parseBirr(_costController.text) ?? 0;
    final price = _parseBirr(_priceController.text) ?? 0;
    final profit = price - cost;
    final margin = price > 0 ? profit / price * 100 : 0.0;
    return '${_formatMoney(profit)} / unit (${margin.toStringAsFixed(1)}%)';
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

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _outline),
        borderRadius: BorderRadius.circular(24),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _forest,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _mutedInk, fontSize: 14),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _financialTile(
    String label,
    String value, {
    bool highlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: highlighted ? _mint : _surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: highlighted ? _mintInk : _mutedInk,
              fontSize: 12,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlighted ? _forest : _ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _financialMetric(String label, String value, {bool alignEnd = false}) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _mutedInk, fontSize: 11)),
        Text(
          value,
          style: const TextStyle(
            color: _forest,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _formField({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppInputLabel(label),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(_InventoryStatus status) {
    final (label, background, foreground) = switch (status) {
      _InventoryStatus.low => ('Low Stock', _orangeContainer, _orangeInk),
      _InventoryStatus.expiring => (
        'Expiring Soon',
        const Color(0x40FF9F1C),
        _orangeInk,
      ),
      _InventoryStatus.expired => (
        'Expired',
        _error.withValues(alpha: 0.1),
        _error,
      ),
      _InventoryStatus.out => ('Out of Stock', _surface, _error),
      _InventoryStatus.normal => ('Normal', _mint, _mintInk),
    };
    return _badge(label, background: background, foreground: foreground);
  }

  Widget _badge(
    String label, {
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
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _statusLabel(_InventoryStatus status) => switch (status) {
    _InventoryStatus.normal => 'Normal',
    _InventoryStatus.low => 'Low Stock',
    _InventoryStatus.expiring => 'Expiring Soon',
    _InventoryStatus.expired => 'Expired',
    _InventoryStatus.out => 'Out of Stock',
  };

  ButtonStyle _primaryButtonStyle() {
    return FilledButton.styleFrom(
      backgroundColor: _forest,
      foregroundColor: Colors.white,
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  ButtonStyle _secondaryButtonStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: _forest,
      backgroundColor: _surface,
      side: const BorderSide(color: _outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
  }

  void _handleDestinationSelected(AppDestination destination) {
    AppNavigation.goTo(context, destination);
  }

  Future<void> _openForm({_InventoryProduct? product}) async {
    _editingProduct = product;
    _formReturnToDetails = product != null;
    _selectedCategory =
        product?.category ??
        (_categories.contains('Beverages')
            ? 'Beverages'
            : _categories.isEmpty
            ? '__new__'
            : _categories.first);
    _selectedUnitType = product?.sellingUnitType ?? _SellingUnitType.piece;
    _formExpiryDate = product?.expiry;
    _selectedImageBytes = null;
    _removeProductImage = false;
    _nameController.text = product?.name ?? '';
    _newCategoryController.clear();
    _itemsPerPackController.text = '${product?.itemsPerPack ?? ''}';
    _packPriceController.clear();
    _boxSizeController.clear();
    _boxPriceController.clear();
    _costController.text = product == null
        ? ''
        : _decimalBirr(product.costSantim);
    _priceController.text = product == null
        ? ''
        : _decimalBirr(product.priceSantim);
    _stockController.text = product == null
        ? ''
        : _formatQuantity(product.stock);
    _unitController.text = product?.unit ?? 'bottles';
    _thresholdController.text = product == null
        ? '5'
        : _formatQuantity(product.threshold);
    if (product != null) {
      final saleUnits =
          await (widget.database.select(widget.database.productUnits)
                ..where(
                  (unit) =>
                      unit.productId.equals(product.id) &
                      unit.unitRole.equals('sale'),
                ))
              .get();
      final packUnit = saleUnits
          .where(
            (unit) =>
                unit.unitType == 'pack' ||
                unit.label.toLowerCase().startsWith('pack') ||
                unit.label.toLowerCase() == 'single pack',
          )
          .firstOrNull;
      final boxUnit = saleUnits
          .where(
            (unit) =>
                unit.unitType == 'box' ||
                unit.label.toLowerCase().startsWith('box'),
          )
          .firstOrNull;
      if (packUnit != null) {
        if (_selectedUnitType != _SellingUnitType.singleFromPack) {
          _itemsPerPackController.text = '${packUnit.quantityInStockUnits}';
        }
        if (packUnit.sellingPriceSantim != null) {
          _packPriceController.text = _decimalBirr(
            packUnit.sellingPriceSantim!,
          );
        }
      }
      if (boxUnit != null && packUnit != null) {
        _boxSizeController.text =
            '${boxUnit.quantityInStockUnits ~/ packUnit.quantityInStockUnits}';
        if (boxUnit.sellingPriceSantim != null) {
          _boxPriceController.text = _decimalBirr(
            boxUnit.sellingPriceSantim!,
          );
        }
      }
    }
    setState(() => _view = _ProductsView.form);
  }

  String? _validateOptionalPackPrice(String? value) {
    final size = _itemsPerPackController.text.trim();
    if (value == null || value.trim().isEmpty) {
      return size.isNotEmpty && _selectedUnitType != _SellingUnitType.singleFromPack
          ? 'Enter the pack price.'
          : null;
    }
    final price = _parseBirr(value);
    return price == null || price <= 0
        ? 'Enter a valid pack price.'
        : size.isEmpty
        ? 'Enter the items per pack.'
        : null;
  }

  String? _validateOptionalBoxPrice(String? value) {
    final size = _boxSizeController.text.trim();
    if (value == null || value.trim().isEmpty) {
      return size.isNotEmpty ? 'Enter the box price.' : null;
    }
    final price = _parseBirr(value);
    return price == null || price <= 0
        ? 'Enter a valid box price.'
        : size.isEmpty
        ? 'Enter the packs per box.'
        : null;
  }

  void _closeForm() {
    setState(() {
      _selectedImageBytes = null;
      _removeProductImage = false;
      _view = _formReturnToDetails ? _ProductsView.details : _ProductsView.list;
    });
  }

  Future<void> _chooseProductImage({required bool camera}) async {
    try {
      final bytes = camera
          ? await _productImageService.takePhoto()
          : await _productImageService.chooseImageFile();
      if (bytes == null || !mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
        _removeProductImage = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load product photo: $error')),
      );
    }
  }

  void _clearProductImage() {
    setState(() {
      _selectedImageBytes = null;
      _removeProductImage = true;
    });
  }

  Future<void> _chooseExpiryDate() async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate: _formExpiryDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
    );
    if (chosen != null) setState(() => _formExpiryDate = chosen);
  }

  _ProductUnitConfig _unitConfig(
    _SellingUnitType unitType,
    String stockUnitLabel,
    int? itemsPerPack,
    _InventoryProduct? existingProduct,
  ) {
    final normalizedUnit = stockUnitLabel.trim().toLowerCase();
    if (existingProduct != null &&
        unitType == existingProduct.sellingUnitType &&
        stockUnitLabel == existingProduct.unit &&
        (unitType != _SellingUnitType.singleFromPack ||
            itemsPerPack == existingProduct.itemsPerPack)) {
      return _ProductUnitConfig(
        baseStockUnit: existingProduct.baseStockUnit,
        stockUnitLabel: stockUnitLabel,
        stockUnitQuantity: existingProduct.stockUnitQuantity,
        saleUnitQuantity: existingProduct.saleUnitQuantity,
        saleUnitLabel: existingProduct.sellingUnitLabel,
      );
    }

    return switch (unitType) {
      _SellingUnitType.weight => _ProductUnitConfig(
        baseStockUnit: 'gram',
        stockUnitLabel: stockUnitLabel,
        stockUnitQuantity:
            normalizedUnit == 'kg' ||
                normalizedUnit == 'kilogram' ||
                normalizedUnit == 'kilograms'
            ? 1000
            : 1,
        saleUnitQuantity:
            normalizedUnit == 'kg' ||
                normalizedUnit == 'kilogram' ||
                normalizedUnit == 'kilograms'
            ? 1000
            : 1,
        saleUnitLabel: unitType.label,
      ),
      _SellingUnitType.volume =>
        normalizedUnit == 'ml' ||
                normalizedUnit == 'millilitre' ||
                normalizedUnit == 'millilitres' ||
                normalizedUnit == 'l' ||
                normalizedUnit == 'litre' ||
                normalizedUnit == 'litres' ||
                normalizedUnit == 'liter' ||
                normalizedUnit == 'liters'
            ? _ProductUnitConfig(
                baseStockUnit: 'millilitre',
                stockUnitLabel: stockUnitLabel,
                stockUnitQuantity:
                    normalizedUnit == 'l' ||
                        normalizedUnit == 'litre' ||
                        normalizedUnit == 'litres' ||
                        normalizedUnit == 'liter' ||
                        normalizedUnit == 'liters'
                    ? 1000
                    : 1,
                saleUnitQuantity:
                    normalizedUnit == 'l' ||
                        normalizedUnit == 'litre' ||
                        normalizedUnit == 'litres' ||
                        normalizedUnit == 'liter' ||
                        normalizedUnit == 'liters'
                    ? 1000
                    : 1,
                saleUnitLabel: unitType.label,
              )
            : _ProductUnitConfig(
                baseStockUnit: 'piece',
                stockUnitLabel: stockUnitLabel,
                stockUnitQuantity: 1,
                saleUnitQuantity: 1,
                saleUnitLabel: unitType.label,
              ),
      _SellingUnitType.piece => _ProductUnitConfig(
        baseStockUnit: 'piece',
        stockUnitLabel: stockUnitLabel,
        stockUnitQuantity: 1,
        saleUnitQuantity: 1,
        saleUnitLabel: unitType.label,
      ),
      _SellingUnitType.pack => _ProductUnitConfig(
        baseStockUnit: 'pack',
        stockUnitLabel: stockUnitLabel,
        stockUnitQuantity: 1,
        saleUnitQuantity: 1,
        saleUnitLabel: unitType.label,
      ),
      _SellingUnitType.singleFromPack => _ProductUnitConfig(
        baseStockUnit: 'piece',
        stockUnitLabel: stockUnitLabel,
        stockUnitQuantity: itemsPerPack ?? 1,
        saleUnitQuantity: 1,
        saleUnitLabel: 'Single item from a pack (${itemsPerPack ?? 1}/pack)',
      ),
    };
  }

  Future<String> _categoryId(String name) async {
    final rows = await (widget.database.select(
      widget.database.categories,
    )..where((category) => category.shopId.equals(_shopId))).get();
    for (final row in rows) {
      if (row.name.toLowerCase() == name.toLowerCase()) return row.id;
    }

    final id = const Uuid().v4();
    await widget.database
        .into(widget.database.categories)
        .insert(
          CategoriesCompanion.insert(
            id: Value(id),
            shopId: _shopId,
            name: name,
          ),
        );
    return id;
  }

  Future<void> _upsertProductUnit({
    required ProductUnit? existing,
    required String productId,
    required String label,
    required String unitType,
    required int quantityInStockUnits,
    required String unitRole,
    required int? sellingPriceSantim,
    required bool isDefaultForSale,
  }) async {
    if (existing == null) {
      await widget.database
          .into(widget.database.productUnits)
          .insert(
            ProductUnitsCompanion.insert(
              productId: productId,
              label: label,
              unitType: unitType,
              quantityInStockUnits: quantityInStockUnits,
              sellingPriceSantim: Value(sellingPriceSantim),
              unitRole: unitRole,
              isDefaultForSale: Value(isDefaultForSale),
            ),
          );
      return;
    }

    await (widget.database.update(
      widget.database.productUnits,
    )..where((unit) => unit.id.equals(existing.id))).write(
      ProductUnitsCompanion(
        label: Value(label),
        unitType: Value(unitType),
        quantityInStockUnits: Value(quantityInStockUnits),
        sellingPriceSantim: Value(sellingPriceSantim),
        unitRole: Value(unitRole),
        isDefaultForSale: Value(isDefaultForSale),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    final category = _selectedCategory == '__new__'
        ? _newCategoryController.text.trim()
        : _selectedCategory;
    final cost = _parseBirr(_costController.text)!;
    final price = _parseBirr(_priceController.text)!;
    final itemsPerPack = _selectedUnitType == _SellingUnitType.singleFromPack
        ? int.parse(_itemsPerPackController.text)
        : null;
    final stock = double.parse(_stockController.text);
    final threshold = double.tryParse(_thresholdController.text) ?? 5;
    final stockUnitLabel = _unitController.text.trim();
    final unitConfig = _unitConfig(
      _selectedUnitType,
      stockUnitLabel,
      itemsPerPack,
      _editingProduct,
    );
    final desiredStock = (stock * unitConfig.stockUnitQuantity).round();
    final desiredThreshold = (threshold * unitConfig.stockUnitQuantity).round();
    final productId = _editingProduct?.id ?? const Uuid().v4();
    final now = DateTime.now();
    final oldImagePath = _editingProduct?.imagePath;
    String? newImagePath;

    try {
      final selectedImageBytes = _selectedImageBytes;
      if (selectedImageBytes != null) {
        newImagePath = await _productImageService.saveImage(
          productId,
          selectedImageBytes,
        );
      }
      await widget.database.transaction(() async {
        final categoryId = await _categoryId(category);
        final editingProduct = _editingProduct;
        if (editingProduct != null &&
            editingProduct.baseStockUnit != unitConfig.baseStockUnit) {
          throw StateError(
            'The stock measurement type cannot be changed after a product is created.',
          );
        }

        if (editingProduct == null) {
          await widget.database
              .into(widget.database.products)
              .insert(
                ProductsCompanion.insert(
                  id: Value(productId),
                  shopId: _shopId,
                  categoryId: Value(categoryId),
                  name: _nameController.text.trim(),
                  baseStockUnit: unitConfig.baseStockUnit,
                  reorderThreshold: desiredThreshold,
                  imagePath: Value(newImagePath),
                ),
              );
        } else {
          await (widget.database.update(
            widget.database.products,
          )..where((product) => product.id.equals(productId))).write(
            ProductsCompanion(
              categoryId: Value(categoryId),
              name: Value(_nameController.text.trim()),
              baseStockUnit: Value(unitConfig.baseStockUnit),
              reorderThreshold: Value(desiredThreshold),
              imagePath: Value(
                _removeProductImage
                    ? null
                    : newImagePath ?? editingProduct.imagePath,
              ),
              updatedAt: Value(now),
            ),
          );
        }
        if (newImagePath != null || _removeProductImage) {
          await widget.database.customStatement(
            '''INSERT INTO product_image_outbox (product_id, action, updated_at)
             VALUES (?, ?, ?)
             ON CONFLICT(product_id) DO UPDATE SET
               action = excluded.action, updated_at = excluded.updated_at''',
            [
              productId,
              _removeProductImage ? 'delete' : 'upload',
              now.microsecondsSinceEpoch,
            ],
          );
        }

        final existingUnits = await (widget.database.select(
          widget.database.productUnits,
        )..where((unit) => unit.productId.equals(productId))).get();
        final stockUnit = existingUnits
            .where((unit) => unit.unitRole == 'stock')
            .firstOrNull;
        final saleUnit = existingUnits
            .where(
              (unit) => unit.unitRole == 'sale' && unit.isDefaultForSale,
            )
            .firstOrNull;
        await _upsertProductUnit(
          existing: stockUnit,
          productId: productId,
          label: unitConfig.stockUnitLabel,
          unitType: _selectedUnitType.name,
          quantityInStockUnits: unitConfig.stockUnitQuantity,
          unitRole: 'stock',
          sellingPriceSantim: null,
          isDefaultForSale: false,
        );
        await _upsertProductUnit(
          existing: saleUnit,
          productId: productId,
          label: unitConfig.saleUnitLabel,
          unitType: _selectedUnitType.name,
          quantityInStockUnits: unitConfig.saleUnitQuantity,
          unitRole: 'sale',
          sellingPriceSantim: price,
          isDefaultForSale: true,
        );
        final extraSaleUnits = existingUnits.where(
          (unit) => unit.unitRole == 'sale' && !unit.isDefaultForSale,
        );
        final packUnit = extraSaleUnits
            .where(
              (unit) =>
                  unit.unitType == 'pack' ||
                  unit.label.toLowerCase().startsWith('pack') ||
                  unit.label.toLowerCase() == 'single pack',
            )
            .firstOrNull;
        final boxUnit = extraSaleUnits
            .where(
              (unit) =>
                  unit.unitType == 'box' ||
                  unit.label.toLowerCase().startsWith('box'),
            )
            .firstOrNull;
        final packSize = _selectedUnitType == _SellingUnitType.singleFromPack
            ? itemsPerPack
            : int.tryParse(_itemsPerPackController.text);
        final packPrice = _parseBirr(_packPriceController.text);
        if (packSize != null && packPrice != null) {
          await _upsertProductUnit(
            existing: packUnit,
            productId: productId,
            label: _selectedUnitType == _SellingUnitType.singleFromPack
                ? 'Single pack'
                : 'Pack ($packSize $stockUnitLabel)',
            unitType: 'pack',
            quantityInStockUnits: packSize,
            unitRole: 'sale',
            sellingPriceSantim: packPrice,
            isDefaultForSale: false,
          );
        }
        final packsPerBox = int.tryParse(_boxSizeController.text);
        final boxPrice = _parseBirr(_boxPriceController.text);
        if (_selectedUnitType == _SellingUnitType.singleFromPack &&
            packSize != null &&
            packsPerBox != null &&
            boxPrice != null) {
          await _upsertProductUnit(
            existing: boxUnit,
            productId: productId,
            label: 'Box ($packsPerBox packs)',
            unitType: 'box',
            quantityInStockUnits: packsPerBox * packSize,
            unitRole: 'sale',
            sellingPriceSantim: boxPrice,
            isDefaultForSale: false,
          );
        }

        final movements = await (widget.database.select(
          widget.database.stockMovements,
        )..where((movement) => movement.productId.equals(productId))).get();
        final currentStock = movements.fold<int>(
          0,
          (sum, movement) => sum + movement.quantityDelta,
        );
        final stockChange = desiredStock - currentStock;
        final batches =
            await (widget.database.select(
                widget.database.stockBatches,
              )..where((batch) => batch.productId.equals(productId))).get()
              ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

        if (editingProduct == null || stockChange > 0 || batches.isEmpty) {
          final batchId = const Uuid().v4();
          await widget.database
              .into(widget.database.stockBatches)
              .insert(
                StockBatchesCompanion.insert(
                  id: Value(batchId),
                  productId: productId,
                  receivedAt: now,
                  expiryDate: Value(_formExpiryDate),
                  receivedQuantity: editingProduct == null
                      ? desiredStock
                      : stockChange > 0
                      ? stockChange
                      : 0,
                  purchaseCostSantimPerStockUnit: cost,
                ),
              );
          if (editingProduct == null && desiredStock > 0 || stockChange > 0) {
            await widget.database
                .into(widget.database.stockMovements)
                .insert(
                  StockMovementsCompanion.insert(
                    productId: productId,
                    batchId: Value(batchId),
                    movementType: editingProduct == null
                        ? 'opening_balance'
                        : 'stock_adjustment',
                    quantityDelta: editingProduct == null
                        ? desiredStock
                        : stockChange,
                    occurredAt: now,
                    userId: _userId,
                  ),
                );
          }
        } else {
          await (widget.database.update(
            widget.database.stockBatches,
          )..where((batch) => batch.id.equals(batches.first.id))).write(
            StockBatchesCompanion(
              expiryDate: Value(_formExpiryDate),
              purchaseCostSantimPerStockUnit: Value(cost),
            ),
          );
          if (stockChange != 0) {
            await widget.database
                .into(widget.database.stockMovements)
                .insert(
                  StockMovementsCompanion.insert(
                    productId: productId,
                    movementType: 'stock_adjustment',
                    quantityDelta: stockChange,
                    occurredAt: now,
                    userId: _userId,
                  ),
                );
          }
        }
      });
    } catch (error) {
      var errorMessage = error.toString();
      if (newImagePath != null) {
        try {
          await _productImageService.deleteImage(newImagePath);
        } catch (cleanupError) {
          errorMessage =
              '$errorMessage (Could not clean up new photo: $cleanupError)';
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save product: $errorMessage')),
      );
      return;
    }

    final savedImagePath = _removeProductImage
        ? null
        : newImagePath ?? oldImagePath;
    if (oldImagePath != null && oldImagePath != savedImagePath) {
      try {
        await _productImageService.deleteImage(oldImagePath);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Product saved, but old photo could not be removed: $error',
              ),
            ),
          );
        }
      }
    }

    await _loadProducts();
    if (!mounted) return;
    setState(() {
      final savedProduct = _products
          .where((product) => product.id == productId)
          .firstOrNull;
      if (savedProduct != null) savedProduct.pendingSync = true;
      _syncStatus = _SyncStatus.waiting;
      _selectedCategory = category;
      _activeProduct = _editingProduct == null ? null : savedProduct;
      _selectedImageBytes = null;
      _removeProductImage = false;
      _view = _editingProduct == null
          ? _ProductsView.list
          : _ProductsView.details;
    });
  }

  Future<void> _showRestockSheet(_InventoryProduct product) async {
    final quantityController = TextEditingController(text: '12');
    var quantity = 12.0;
    var showError = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cream,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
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
                            const Text(
                              'Restock Inventory',
                              style: TextStyle(
                                color: _forest,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${product.name} · Current: ${_formatQuantity(product.stock)} ${product.unit}',
                              style: const TextStyle(
                                color: _mutedInk,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close restock dialog',
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close, color: _mutedInk),
                        style: IconButton.styleFrom(backgroundColor: _surface),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const AppInputLabel('Additional Stock Quantity'),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: quantityController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (value) {
                            setSheetState(() {
                              quantity = double.tryParse(value) ?? 0;
                              showError = false;
                            });
                          },
                          decoration: const InputDecoration(hintText: '12'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          product.unit,
                          style: const TextStyle(
                            color: _mutedInk,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'New stock total: ${_formatQuantity(product.stock + (quantity > 0 ? quantity : 0))} ${product.unit}',
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (showError) ...[
                    const SizedBox(height: 4),
                    const Text(
                      'Enter a quantity greater than 0.',
                      style: TextStyle(color: _error, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: () async {
                        if (quantity <= 0) {
                          setSheetState(() => showError = true);
                          return;
                        }
                        final addedQuantity =
                            (quantity * product.stockUnitQuantity).round();
                        if (addedQuantity <= 0) {
                          setSheetState(() => showError = true);
                          return;
                        }
                        final now = DateTime.now();
                        final batchId = const Uuid().v4();
                        try {
                          await widget.database.transaction(() async {
                            await widget.database
                                .into(widget.database.stockBatches)
                                .insert(
                                  StockBatchesCompanion.insert(
                                    id: Value(batchId),
                                    productId: product.id,
                                    receivedAt: now,
                                    expiryDate: Value(product.expiry),
                                    receivedQuantity: addedQuantity,
                                    purchaseCostSantimPerStockUnit:
                                        product.costSantim,
                                  ),
                                );
                            await widget.database
                                .into(widget.database.stockMovements)
                                .insert(
                                  StockMovementsCompanion.insert(
                                    productId: product.id,
                                    batchId: Value(batchId),
                                    movementType: 'restock',
                                    quantityDelta: addedQuantity,
                                    occurredAt: now,
                                    userId: _userId,
                                  ),
                                );
                          });
                          if (!mounted || !sheetContext.mounted) return;
                          Navigator.pop(sheetContext);
                          await _loadProducts();
                          if (mounted) {
                            setState(() {
                              _syncStatus = _SyncStatus.waiting;
                              for (final updatedProduct in _products) {
                                if (updatedProduct.id == product.id) {
                                  updatedProduct.pendingSync = true;
                                }
                              }
                            });
                          }
                        } catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Could not restock product: $error',
                              ),
                            ),
                          );
                        }
                      },
                      style: _primaryButtonStyle(),
                      child: const Text('Update Stock'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    quantityController.dispose();
  }

  Future<void> _confirmDelete(_InventoryProduct product) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: _error),
        title: const Text('Delete Product?'),
        content: Text(
          'Removing "${product.name}" hides it from your Sell and Inventory lists. Historical sales records and past receipts will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: _error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;
    try {
      final now = DateTime.now();
      await (widget.database.update(
        widget.database.products,
      )..where((row) => row.id.equals(product.id))).write(
        ProductsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await _loadProducts();
      if (!mounted) return;
      setState(() {
        _activeProduct = null;
        _view = _ProductsView.list;
        _syncStatus = _SyncStatus.waiting;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete product: $error')),
      );
    }
  }

  static int? _parseBirr(String? value) {
    final amount = double.tryParse(value?.trim() ?? '');
    if (amount == null || !amount.isFinite) return null;
    return (amount * 100).round();
  }

  static String _formatMoney(int santim) {
    final negative = santim < 0;
    final absolute = santim.abs();
    final birr = (absolute ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final cents = (absolute % 100).toString().padLeft(2, '0');
    return 'ETB ${negative ? '-' : ''}$birr.$cents';
  }

  static String _decimalBirr(int santim) =>
      '${santim ~/ 100}.${(santim % 100).toString().padLeft(2, '0')}';

  static String _formatQuantity(double quantity) =>
      quantity == quantity.roundToDouble()
      ? quantity.toStringAsFixed(0)
      : quantity.toString();

  static String _formatDate(DateTime date) {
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  static const _cardShadow = [
    BoxShadow(color: Color(0x140B3D2E), offset: Offset(0, 6), blurRadius: 16),
    BoxShadow(color: Color(0x0A0B3D2E), offset: Offset(0, 1), blurRadius: 4),
  ];
}

enum _SyncStatus { synced, waiting }

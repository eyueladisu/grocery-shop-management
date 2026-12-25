// ignore_for_file: file_names

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_input_label.dart';
import 'package:ohana/core/presentation/widgets/app_offline_notice.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';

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
    required this.threshold,
    required this.expiry,
    required this.itemsPerPack,
    this.pendingSync = false,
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
  double threshold;
  DateTime? expiry;
  int? itemsPerPack;
  bool pendingSync;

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
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _newCategoryController = TextEditingController();
  final _itemsPerPackController = TextEditingController();
  final _costController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();
  final _unitController = TextEditingController();
  final _thresholdController = TextEditingController();

  final List<_InventoryProduct> _products = _seedProducts();
  final List<String> _categories = [
    'Beverages',
    'Dairy',
    'Bakery',
    'Snacks',
    'Grains',
    'Household',
  ];

  String _activeStatus = 'All';
  String _activeCategory = 'All Categories';
  _SyncStatus _syncStatus = _SyncStatus.synced;
  _ProductsView _view = _ProductsView.list;
  _InventoryProduct? _activeProduct;
  _InventoryProduct? _editingProduct;
  _SellingUnitType _selectedUnitType = _SellingUnitType.piece;
  DateTime? _formExpiryDate;
  String _selectedCategory = 'Beverages';
  bool _formReturnToDetails = false;
  int _catalogCount = 48;

  static const _statusFilters = [
    'All',
    'Low Stock',
    'Expiring Soon',
    'Expired',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _nameController.dispose();
    _newCategoryController.dispose();
    _itemsPerPackController.dispose();
    _costController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _unitController.dispose();
    _thresholdController.dispose();
    super.dispose();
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
                      child: _products.isEmpty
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
    final (label, icon, iconColor) = switch (_syncStatus) {
      _SyncStatus.synced => ('Synced', Icons.check_circle, _mint),
      _SyncStatus.offline => ('Offline', Icons.cloud_off, _orange),
      _SyncStatus.waiting => ('Waiting to sync', Icons.sync, _orange),
    };
    return AppScreenHeader(
      title: 'Products',
      subtitle: '$_catalogCount ${_catalogCount == 1 ? 'Product' : 'Products'}',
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
                        const SizedBox(height: 4),
                        const Text(
                          'Supports selling both complete packs and individual items with automatic stock conversion.',
                          style: TextStyle(color: _mutedInk, fontSize: 12),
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

  void _cycleSyncStatus() {
    setState(() {
      if (_syncStatus == _SyncStatus.synced) {
        _syncStatus = _SyncStatus.offline;
      } else if (_syncStatus == _SyncStatus.offline) {
        _syncStatus = _SyncStatus.waiting;
      } else {
        _syncStatus = _SyncStatus.synced;
        for (final product in _products) {
          product.pendingSync = false;
        }
      }
    });
  }

  void _openForm({_InventoryProduct? product}) {
    _editingProduct = product;
    _formReturnToDetails = product != null;
    _selectedCategory = product?.category ?? 'Beverages';
    _selectedUnitType = product?.sellingUnitType ?? _SellingUnitType.piece;
    _formExpiryDate = product?.expiry;
    _nameController.text = product?.name ?? '';
    _newCategoryController.clear();
    _itemsPerPackController.text = '${product?.itemsPerPack ?? 12}';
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
    setState(() => _view = _ProductsView.form);
  }

  void _closeForm() {
    setState(() {
      _view = _formReturnToDetails ? _ProductsView.details : _ProductsView.list;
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

  void _saveProduct() {
    if (!_formKey.currentState!.validate()) return;

    var category = _selectedCategory;
    if (category == '__new__') {
      category = _newCategoryController.text.trim();
      if (!_categories.contains(category)) {
        _categories.add(category);
        _categories.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      }
      _selectedCategory = category;
    }

    final cost = _parseBirr(_costController.text)!;
    final price = _parseBirr(_priceController.text)!;
    final itemsPerPack = _selectedUnitType == _SellingUnitType.singleFromPack
        ? int.parse(_itemsPerPackController.text)
        : null;
    final stock = double.parse(_stockController.text);
    final threshold = double.tryParse(_thresholdController.text) ?? 5;
    final label = _selectedUnitType == _SellingUnitType.singleFromPack
        ? 'Single item from a pack ($itemsPerPack/pack)'
        : _selectedUnitType.label;

    setState(() {
      if (_editingProduct == null) {
        _products.add(
          _InventoryProduct(
            id: _newUuid(),
            name: _nameController.text.trim(),
            category: category,
            sellingUnitType: _selectedUnitType,
            sellingUnitLabel: label,
            costSantim: cost,
            priceSantim: price,
            stock: stock,
            unit: _unitController.text.trim(),
            threshold: threshold,
            expiry: _formExpiryDate,
            itemsPerPack: itemsPerPack,
            pendingSync: _syncStatus != _SyncStatus.synced,
          ),
        );
        _catalogCount++;
        _activeProduct = null;
        _view = _ProductsView.list;
      } else {
        final product = _editingProduct!;
        product
          ..name = _nameController.text.trim()
          ..category = category
          ..sellingUnitType = _selectedUnitType
          ..sellingUnitLabel = label
          ..costSantim = cost
          ..priceSantim = price
          ..stock = stock
          ..unit = _unitController.text.trim()
          ..threshold = threshold
          ..expiry = _formExpiryDate
          ..itemsPerPack = itemsPerPack;
        if (_syncStatus != _SyncStatus.synced) {
          product.pendingSync = true;
        }
        _activeProduct = product;
        _view = _ProductsView.details;
      }
      if (_syncStatus != _SyncStatus.synced) {
        _syncStatus = _SyncStatus.waiting;
      }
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
                      onPressed: () {
                        if (quantity <= 0) {
                          setSheetState(() => showError = true);
                          return;
                        }
                        setState(() {
                          product.stock += quantity;
                          if (_syncStatus != _SyncStatus.synced) {
                            product.pendingSync = true;
                            _syncStatus = _SyncStatus.waiting;
                          }
                        });
                        Navigator.pop(sheetContext);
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
    setState(() {
      _products.remove(product);
      _catalogCount = max(0, _catalogCount - 1);
      _activeProduct = null;
      _view = _ProductsView.list;
      if (_syncStatus != _SyncStatus.synced) {
        _syncStatus = _SyncStatus.waiting;
      }
    });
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

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static List<_InventoryProduct> _seedProducts() {
    DateTime expiry(int year, int month, int day) => DateTime(year, month, day);
    return [
      _InventoryProduct(
        id: _newUuid(),
        name: 'Ambo Water 1L',
        category: 'Beverages',
        sellingUnitType: _SellingUnitType.volume,
        sellingUnitLabel: 'Volume (1L bottle)',
        costSantim: 3200,
        priceSantim: 4500,
        stock: 24,
        unit: 'bottles',
        threshold: 8,
        expiry: expiry(2027, 3, 15),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Coca-Cola 500ml',
        category: 'Beverages',
        sellingUnitType: _SellingUnitType.volume,
        sellingUnitLabel: 'Volume (500ml bottle)',
        costSantim: 4000,
        priceSantim: 5500,
        stock: 18,
        unit: 'bottles',
        threshold: 6,
        expiry: expiry(2027, 2, 20),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Fanta 500ml',
        category: 'Beverages',
        sellingUnitType: _SellingUnitType.volume,
        sellingUnitLabel: 'Volume (500ml bottle)',
        costSantim: 4000,
        priceSantim: 5500,
        stock: 12,
        unit: 'bottles',
        threshold: 6,
        expiry: expiry(2027, 4, 12),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Fresh Milk 1L',
        category: 'Dairy',
        sellingUnitType: _SellingUnitType.volume,
        sellingUnitLabel: 'Volume (1L bottle)',
        costSantim: 9500,
        priceSantim: 12000,
        stock: 3,
        unit: 'bottles',
        threshold: 5,
        expiry: expiry(2026, 12, 25),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Macaroni 500g',
        category: 'Grains',
        sellingUnitType: _SellingUnitType.pack,
        sellingUnitLabel: 'Pack (500g)',
        costSantim: 6800,
        priceSantim: 8500,
        stock: 30,
        unit: 'packs',
        threshold: 10,
        expiry: expiry(2027, 8, 10),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Omo Detergent 500g',
        category: 'Household',
        sellingUnitType: _SellingUnitType.pack,
        sellingUnitLabel: 'Pack (500g)',
        costSantim: 11200,
        priceSantim: 14000,
        stock: 0,
        unit: 'packs',
        threshold: 5,
        expiry: null,
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Sliced White Bread',
        category: 'Bakery',
        sellingUnitType: _SellingUnitType.piece,
        sellingUnitLabel: 'Piece (Loaf)',
        costSantim: 5000,
        priceSantim: 6500,
        stock: 4,
        unit: 'loaves',
        threshold: 5,
        expiry: expiry(2026, 12, 20),
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Sugar',
        category: 'Grains',
        sellingUnitType: _SellingUnitType.weight,
        sellingUnitLabel: 'Weight (kg)',
        costSantim: 7800,
        priceSantim: 9500,
        stock: 15,
        unit: 'kg',
        threshold: 5,
        expiry: null,
        itemsPerPack: null,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Sunflower Crisps',
        category: 'Snacks',
        sellingUnitType: _SellingUnitType.singleFromPack,
        sellingUnitLabel: 'Single item from a pack (12/pack)',
        costSantim: 2400,
        priceSantim: 3500,
        stock: 20,
        unit: 'packs',
        threshold: 6,
        expiry: expiry(2027, 5, 5),
        itemsPerPack: 12,
      ),
      _InventoryProduct(
        id: _newUuid(),
        name: 'Yoghurt 250g',
        category: 'Dairy',
        sellingUnitType: _SellingUnitType.piece,
        sellingUnitLabel: 'Piece (250g cup)',
        costSantim: 5500,
        priceSantim: 7500,
        stock: 9,
        unit: 'cups',
        threshold: 4,
        expiry: expiry(2026, 12, 26),
        itemsPerPack: null,
      ),
    ];
  }

  static const _cardShadow = [
    BoxShadow(color: Color(0x140B3D2E), offset: Offset(0, 6), blurRadius: 16),
    BoxShadow(color: Color(0x0A0B3D2E), offset: Offset(0, 1), blurRadius: 4),
  ];
}

enum _SyncStatus { synced, offline, waiting }

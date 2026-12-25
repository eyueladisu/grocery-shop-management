// ignore_for_file: file_names

import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_offline_notice.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';
import 'package:ohana/core/presentation/widgets/app_input_label.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:uuid/uuid.dart';

const _forest = Color(0xFF0B3D2E);
const _emerald = Color(0xFF12A876);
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

enum _CreditFilter { all, owing, paidOff }

enum _SyncStatus { synced, offline, waiting }

enum _EntryType { sale, payment }

class _CreditEntry {
  const _CreditEntry({
    required this.id,
    required this.type,
    required this.date,
    required this.amountSantim,
    required this.recordedBy,
    this.items = '',
    this.pendingSync = false,
  });

  final String id;
  final _EntryType type;
  final DateTime date;
  final int amountSantim;
  final String recordedBy;
  final String items;
  final bool pendingSync;
}

class _CreditCustomer {
  _CreditCustomer({
    required this.id,
    required this.name,
    required this.phone,
    required this.balanceSantim,
    required this.history,
    this.lastPaymentDate,
  });

  final String id;
  final String name;
  final String phone;
  int balanceSantim;
  DateTime? lastPaymentDate;
  final List<_CreditEntry> history;
}

class _PaymentValidationException implements Exception {
  const _PaymentValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CreditScreen extends StatefulWidget {
  const CreditScreen({super.key, required this.database});

  final AppDatabase database;

  @override
  State<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends State<CreditScreen> {
  final _searchController = TextEditingController();
  final List<_CreditCustomer> _customers = [];

  _CreditFilter _activeFilter = _CreditFilter.all;
  _SyncStatus _syncStatus = _SyncStatus.synced;
  _CreditCustomer? _activeCustomer;
  String _shopName = 'Abebe Mini Market';
  String _shopId = '';
  String _userId = '';
  String? _loadError;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCreditData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _totalOutstandingSantim =>
      _customers.fold(0, (total, customer) => total + customer.balanceSantim);

  int get _owingCount =>
      _customers.where((customer) => customer.balanceSantim > 0).length;

  Future<void> _loadCreditData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final database = widget.database;
      final shop = await database.select(database.shops).getSingle();
      _shopId = shop.id;
      final users = await (database.select(
        database.users,
      )..where((user) => user.shopId.equals(shop.id))).get();
      final activeUsers = users.where((user) => user.active).toList()
        ..sort(
          (first, second) => first.displayName.compareTo(second.displayName),
        );
      if (activeUsers.isEmpty) {
        throw StateError('No active user is available for this shop.');
      }

      final customers =
          await (database.select(database.customers)..where(
                (customer) =>
                    customer.shopId.equals(shop.id) &
                    customer.deletedAt.isNull(),
              ))
              .get();
      final customerById = {
        for (final customer in customers) customer.id: customer,
      };
      final customerIds = customerById.keys.toList();
      final creditSales = customerIds.isEmpty
          ? <Sale>[]
          : await (database.select(database.sales)..where(
                  (sale) =>
                      sale.shopId.equals(shop.id) &
                      sale.paymentMethod.equals('credit') &
                      sale.customerId.isIn(customerIds),
                ))
                .get();
      final saleIds = creditSales.map((sale) => sale.id).toList();
      final saleItems = saleIds.isEmpty
          ? <SaleItem>[]
          : await (database.select(
              database.saleItems,
            )..where((item) => item.saleId.isIn(saleIds))).get();
      final saleItemsBySale = <String, List<SaleItem>>{};
      for (final item in saleItems) {
        saleItemsBySale.putIfAbsent(item.saleId, () => []).add(item);
      }
      final customerPayments = customerIds.isEmpty
          ? <Payment>[]
          : await (database.select(
              database.payments,
            )..where((payment) => payment.customerId.isIn(customerIds))).get();

      final userNames = {for (final user in users) user.id: user.displayName};
      final creditTotals = <String, int>{};
      final paymentTotals = <String, int>{};
      final lastPaymentDates = <String, DateTime>{};
      final histories = <String, List<_CreditEntry>>{};

      for (final sale in creditSales) {
        final customerId = sale.customerId!;
        final items = saleItemsBySale[sale.id] ?? [];
        final saleAmount = items.fold<int>(
          0,
          (total, item) =>
              total +
              _roundRatio(
                item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
                item.quantityPerSaleUnitAtSale,
              ),
        );
        creditTotals.update(
          customerId,
          (total) => total + saleAmount,
          ifAbsent: () => saleAmount,
        );
        histories
            .putIfAbsent(customerId, () => [])
            .add(
              _CreditEntry(
                id: sale.id,
                type: _EntryType.sale,
                date: sale.soldAt,
                amountSantim: saleAmount,
                recordedBy: userNames[sale.userId] ?? 'Unknown user',
                items: items.map(_formatSaleItem).join(', '),
              ),
            );
      }

      for (final payment in customerPayments) {
        paymentTotals.update(
          payment.customerId,
          (total) => total + payment.amountSantim,
          ifAbsent: () => payment.amountSantim,
        );
        final previousDate = lastPaymentDates[payment.customerId];
        if (previousDate == null || payment.paidAt.isAfter(previousDate)) {
          lastPaymentDates[payment.customerId] = payment.paidAt;
        }
        histories
            .putIfAbsent(payment.customerId, () => [])
            .add(
              _CreditEntry(
                id: payment.id,
                type: _EntryType.payment,
                date: payment.paidAt,
                amountSantim: payment.amountSantim,
                recordedBy: userNames[payment.userId] ?? 'Unknown user',
              ),
            );
      }

      final loadedCustomers =
          customers
              .map(
                (customer) => _CreditCustomer(
                  id: customer.id,
                  name: customer.name,
                  phone: customer.phone,
                  balanceSantim:
                      (creditTotals[customer.id] ?? 0) -
                      (paymentTotals[customer.id] ?? 0),
                  lastPaymentDate: lastPaymentDates[customer.id],
                  history: histories[customer.id] ?? [],
                ),
              )
              .toList()
            ..sort((first, second) => first.name.compareTo(second.name));
      for (final customer in loadedCustomers) {
        customer.history.sort(
          (first, second) => second.date.compareTo(first.date),
        );
      }

      if (!mounted) return;
      setState(() {
        _shopName = shop.name;
        _userId = activeUsers.first.id;
        _customers
          ..clear()
          ..addAll(loadedCustomers);
        _activeCustomer = loadedCustomers
            .where((customer) => customer.id == _activeCustomer?.id)
            .firstOrNull;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  List<_CreditCustomer> get _visibleCustomers {
    final query = _searchController.text.trim().toLowerCase();
    return _customers.where((customer) {
      final matchesSearch =
          query.isEmpty ||
          customer.name.toLowerCase().contains(query) ||
          customer.phone.toLowerCase().contains(query);
      final matchesFilter = switch (_activeFilter) {
        _CreditFilter.all => true,
        _CreditFilter.owing => customer.balanceSantim > 0,
        _CreditFilter.paidOff => customer.balanceSantim == 0,
      };
      return matchesSearch && matchesFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: _activeCustomer == null
              ? _buildCustomerList()
              : _buildCustomerDetails(_activeCustomer!),
        ),
      ),
    );
  }

  Widget _buildCustomerList() {
    final customers = _visibleCustomers;
    final noCustomers = _customers.isEmpty;
    final noOwingCustomers =
        _activeFilter == _CreditFilter.owing &&
        _owingCount == 0 &&
        _searchController.text.trim().isEmpty;

    return Column(
      children: [
        _buildHeader(),
        if (_syncStatus != _SyncStatus.synced) _buildOfflineBanner(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: _forest))
              : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Could not load credit data: $_loadError',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _error),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _loadCreditData,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    _buildSummaryCard(),
                    const SizedBox(height: 16),
                    _buildSearchField(),
                    const SizedBox(height: 12),
                    _buildFilterChips(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Text(
                          'Customers',
                          style: TextStyle(
                            color: _forest,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${customers.length} ${customers.length == 1 ? 'customer' : 'customers'}',
                            style: const TextStyle(
                              color: _mutedInk,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        _AddCustomerButton(onPressed: _openAddCustomerSheet),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (noCustomers)
                      _buildEmptyState(
                        icon: Icons.group_add_outlined,
                        title: 'No customers yet',
                        message: 'Add regular shop customers to track credit sales and repayments.',
                        action: 'Add Customer',
                        onPressed: _openAddCustomerSheet,
                      )
                    else if (noOwingCustomers)
                      _buildEmptyState(
                        icon: Icons.verified_outlined,
                        title: 'No outstanding debts',
                        message:
                            'Every customer account is settled and up to date.',
                      )
                    else if (customers.isEmpty)
                      _buildEmptyState(
                        icon: Icons.search_off,
                        title: 'No matching customer',
                        message: 'Check the name or phone number.',
                      )
                    else
                      _buildCustomerCards(customers),
                  ],
                ),
        ),
        AppBottomNavigationBar(
          selectedDestination: AppDestination.credit,
          onDestinationSelected: (destination) =>
              AppNavigation.goTo(context, destination),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final (label, icon, iconColor) = switch (_syncStatus) {
      _SyncStatus.synced => ('Synced', Icons.check_circle, _mint),
      _SyncStatus.offline => ('Offline', Icons.cloud_off, _orange),
      _SyncStatus.waiting => ('Waiting to sync', Icons.sync, _orange),
    };
    return AppScreenHeader(
      title: 'Credit',
      subtitle: _shopName,
      trailing: AppSyncStatusPill(
        label: label,
        icon: icon,
        iconColor: iconColor,
        onTap: _cycleSyncStatus,
        horizontalPadding: 12,
        verticalPadding: 7,
        iconGap: 6,
        fontSize: 11,
        borderOpacity: 0.24,
      ),
    );
  }

  Widget _buildOfflineBanner() {
    final isOffline = _syncStatus == _SyncStatus.offline;
    return AppOfflineNotice(
      icon: isOffline ? Icons.cloud_off : Icons.sync,
      message: isOffline
          ? 'Offline mode: recorded payments save on device and sync when connection returns.'
          : 'Local credit updates saved on device. Waiting for connection to sync.',
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: 16,
      fontSize: 11,
      fontWeight: FontWeight.normal,
      iconGap: 9,
      borderOpacity: 0.45,
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_forest, _emerald],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x220B3D2E),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Outstanding balance',
            style: TextStyle(color: _mint, fontSize: 12),
          ),
          const SizedBox(height: 5),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              _formatMoney(_totalOutstandingSantim),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white24),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '$_owingCount ${_owingCount == 1 ? 'customer currently owes' : 'customers currently owe'}',
                  style: const TextStyle(color: _mint, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Shared ledger',
                style: TextStyle(
                  color: _orange,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search by customer name or phone',
        prefixIcon: const Icon(Icons.search, color: _mutedInk, size: 20),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close, size: 18),
              ),
      ),
    );
  }

  Widget _buildFilterChips() {
    const filters = _CreditFilter.values;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in filters) ...[
            ChoiceChip(
              label: Text(switch (filter) {
                _CreditFilter.all => 'All',
                _CreditFilter.owing => 'Owing',
                _CreditFilter.paidOff => 'Paid off',
              }),
              selected: filter == _activeFilter,
              onSelected: (_) => setState(() => _activeFilter = filter),
              showCheckmark: false,
              labelStyle: TextStyle(
                color: filter == _activeFilter ? Colors.white : _mutedInk,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              backgroundColor: Colors.white,
              selectedColor: _forest,
              side: BorderSide(
                color: filter == _activeFilter ? _forest : _outline,
              ),
            ),
            if (filter != filters.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerCards(List<_CreditCustomer> customers) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0B3D2E),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            for (var index = 0; index < customers.length; index++) ...[
              _CustomerRow(
                customer: customers[index],
                onTap: () => setState(() => _activeCustomer = customers[index]),
              ),
              if (index != customers.length - 1)
                const Divider(height: 1, color: _outline),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
    String? action,
    VoidCallback? onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _outline),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _mint,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: _forest, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _forest,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _mutedInk, fontSize: 13),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.person_add_alt_1, size: 18),
              label: Text(action),
              style: FilledButton.styleFrom(
                backgroundColor: _forest,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerDetails(_CreditCustomer customer) {
    final status = customer.balanceSantim == 0 ? 'Paid off' : 'Active debt';

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: _forest,
          padding: EdgeInsets.fromLTRB(
            12,
            MediaQuery.paddingOf(context).top + 8,
            16,
            12,
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back to credit list',
                onPressed: () => setState(() => _activeCustomer = null),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      customer.phone,
                      style: const TextStyle(color: _mint, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('Customer phone: ${customer.phone}'),
                    ),
                  ),
                icon: const Icon(Icons.call_outlined, size: 16),
                label: const Text('Call'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _buildBalanceCard(customer, status),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Transaction History',
                      style: TextStyle(
                        color: _forest,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${customer.history.length} ${customer.history.length == 1 ? 'entry' : 'entries'}',
                    style: const TextStyle(color: _mutedInk, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (customer.history.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _outline),
                  ),
                  child: const Text(
                    'No transactions recorded yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _mutedInk, fontSize: 13),
                  ),
                )
              else
                for (final entry in customer.history) ...[
                  _TransactionCard(entry: entry),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(_CreditCustomer customer, String status) {
    final isPaid = customer.balanceSantim == 0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100B3D2E),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current outstanding balance',
                      style: TextStyle(color: _mutedInk, fontSize: 11),
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _formatMoney(customer.balanceSantim),
                        style: const TextStyle(
                          color: _forest,
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: isPaid ? null : () => _openPaymentSheet(customer),
              icon: const Icon(Icons.payments_outlined, color: _orange),
              label: const Text('Record Payment'),
              style: FilledButton.styleFrom(
                backgroundColor: _forest,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _surface,
                disabledForegroundColor: _mutedInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openPaymentSheet(_CreditCustomer customer) {
    var mode = _PaymentMode.full;
    var awaitingConfirmation = false;
    var isSuccessful = false;
    var isSaving = false;
    var errorMessage = '';
    var amountInput = '';
    var paidAmountSantim = 0;

    int? currentAmountSantim() {
      if (mode == _PaymentMode.full) return customer.balanceSantim;
      return _parseMoneyToSantim(amountInput);
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final amount = currentAmountSantim();
          final remainingSantim = amount == null
              ? customer.balanceSantim
              : (customer.balanceSantim - amount)
                    .clamp(0, customer.balanceSantim)
                    .toInt();

          void chooseMode(_PaymentMode selected) {
            setSheetState(() {
              mode = selected;
              errorMessage = '';
              awaitingConfirmation = false;
              amountInput = '';
            });
          }

          Future<void> confirmPayment() async {
            if (isSaving) return;
            final paymentAmount = currentAmountSantim();
            if (paymentAmount == null ||
                paymentAmount <= 0 ||
                paymentAmount > customer.balanceSantim) {
              setSheetState(() {
                errorMessage =
                    'Enter a valid amount up to the outstanding balance.';
                awaitingConfirmation = false;
              });
              return;
            }

            if (!awaitingConfirmation) {
              setSheetState(() => awaitingConfirmation = true);
              return;
            }

            setSheetState(() => isSaving = true);
            try {
              await _recordPayment(customer, paymentAmount);
              paidAmountSantim = paymentAmount;
              if (!sheetContext.mounted) return;
              setSheetState(() {
                isSaving = false;
                isSuccessful = true;
              });
            } on _PaymentValidationException catch (error) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                isSaving = false;
                errorMessage = error.message;
                awaitingConfirmation = false;
              });
            } catch (error) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                isSaving = false;
                errorMessage = 'Could not record payment: $error';
                awaitingConfirmation = false;
              });
            }
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: SingleChildScrollView(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  decoration: const BoxDecoration(
                    color: _cream,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: isSuccessful
                      ? _buildPaymentSuccess(
                          customer,
                          paidAmountSantim,
                          onDone: () => Navigator.pop(sheetContext),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: _outline,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Record Payment',
                                        style: TextStyle(
                                          color: _forest,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${customer.name} · Owes ${_formatMoney(customer.balanceSantim)}',
                                        style: const TextStyle(
                                          color: _mutedInk,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Close payment sheet',
                                  onPressed: () => Navigator.pop(sheetContext),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _PaymentModeButton(
                                    label: 'Pay full',
                                    selected: mode == _PaymentMode.full,
                                    onPressed: () =>
                                        chooseMode(_PaymentMode.full),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _PaymentModeButton(
                                    label: 'Partial payment',
                                    selected: mode == _PaymentMode.partial,
                                    onPressed: () =>
                                        chooseMode(_PaymentMode.partial),
                                  ),
                                ),
                              ],
                            ),
                            if (mode == _PaymentMode.partial) ...[
                              const SizedBox(height: 14),
                              const Text(
                                'Payment Amount (ETB)',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                key: ValueKey(mode),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onChanged: (value) => setSheetState(() {
                                  amountInput = value;
                                  errorMessage = '';
                                  awaitingConfirmation = false;
                                }),
                                decoration: const InputDecoration(
                                  hintText: '0.00',
                                ),
                              ),
                              if (errorMessage.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  errorMessage,
                                  style: const TextStyle(
                                    color: _error,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                            if (mode == _PaymentMode.full &&
                                errorMessage.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                errorMessage,
                                style: const TextStyle(
                                  color: _error,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _surface,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Remaining balance',
                                      style: TextStyle(
                                        color: _mutedInk,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatMoney(remainingSantim),
                                    style: const TextStyle(
                                      color: _forest,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (awaitingConfirmation) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _orangeContainer,
                                  border: Border.all(
                                    color: _orange.withValues(alpha: 0.45),
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  'Confirm recording ${_formatMoney(amount!)} payment from ${customer.name}?',
                                  style: const TextStyle(
                                    color: _orangeInk,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: isSaving ? null : confirmPayment,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _forest,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  isSaving
                                      ? 'Saving Payment...'
                                      : awaitingConfirmation
                                      ? 'Tap Again to Confirm'
                                      : 'Confirm Payment',
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPaymentSuccess(
    _CreditCustomer customer,
    int paidAmountSantim, {
    required VoidCallback onDone,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: _mint,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle, color: _forest, size: 38),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Payment recorded successfully',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _forest,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _outline),
          ),
          child: Column(
            children: [
              _SuccessRow(
                label: 'Amount received',
                value: _formatMoney(paidAmountSantim),
              ),
              const SizedBox(height: 12),
              _SuccessRow(
                label: 'Remaining balance',
                value: _formatMoney(customer.balanceSantim),
              ),
              const Divider(height: 22, color: _outline),
              _SuccessRow(
                label: 'Sync status',
                value: _syncStatus == _SyncStatus.synced
                    ? 'Synced'
                    : 'Saved locally · Waiting to sync',
                isSync: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: onDone,
            style: FilledButton.styleFrom(
              backgroundColor: _forest,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text('Done'),
          ),
        ),
      ],
    );
  }

  Future<void> _recordPayment(
    _CreditCustomer customer,
    int amountSantim,
  ) async {
    final wasOffline = _syncStatus != _SyncStatus.synced;
    final now = DateTime.now();
    final paymentId = const Uuid().v4();
    final (remainingBalance, recordedBy) = await widget.database.transaction(
      () async {
        final database = widget.database;
        final storedCustomer =
            await (database.select(database.customers)..where(
                  (row) =>
                      row.id.equals(customer.id) &
                      row.shopId.equals(_shopId) &
                      row.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (storedCustomer == null) {
          throw const _PaymentValidationException(
            'This customer account is no longer available.',
          );
        }

        final creditSales =
            await (database.select(database.sales)..where(
                  (sale) =>
                      sale.shopId.equals(_shopId) &
                      sale.customerId.equals(customer.id) &
                      sale.paymentMethod.equals('credit'),
                ))
                .get();
        final saleIds = creditSales.map((sale) => sale.id).toList();
        final saleItems = saleIds.isEmpty
            ? <SaleItem>[]
            : await (database.select(
                database.saleItems,
              )..where((item) => item.saleId.isIn(saleIds))).get();
        final creditTotal = saleItems.fold<int>(
          0,
          (total, item) =>
              total +
              _roundRatio(
                item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
                item.quantityPerSaleUnitAtSale,
              ),
        );
        final existingPayments = await (database.select(
          database.payments,
        )..where((payment) => payment.customerId.equals(customer.id))).get();
        final paidTotal = existingPayments.fold<int>(
          0,
          (total, payment) => total + payment.amountSantim,
        );
        final currentBalance = creditTotal - paidTotal;
        if (amountSantim <= 0) {
          throw const _PaymentValidationException(
            'Enter a payment greater than zero.',
          );
        }
        if (amountSantim > currentBalance) {
          throw const _PaymentValidationException(
            'Payment exceeds the current outstanding balance.',
          );
        }

        final user =
            await (database.select(database.users)..where(
                  (row) =>
                      row.id.equals(_userId) &
                      row.shopId.equals(_shopId) &
                      row.active.equals(true),
                ))
                .getSingleOrNull();
        if (user == null) {
          throw const _PaymentValidationException(
            'No active user is available to record this payment.',
          );
        }
        await database
            .into(database.payments)
            .insert(
              PaymentsCompanion.insert(
                id: Value(paymentId),
                customerId: customer.id,
                amountSantim: amountSantim,
                paidAt: now,
                userId: user.id,
                paymentMethod: const Value('cash'),
              ),
            );
        return (currentBalance - amountSantim, user.displayName);
      },
    );

    if (!mounted) return;
    setState(() {
      customer.balanceSantim = remainingBalance;
      customer.lastPaymentDate = now;
      customer.history.insert(
        0,
        _CreditEntry(
          id: paymentId,
          type: _EntryType.payment,
          date: now,
          amountSantim: amountSantim,
          recordedBy: recordedBy,
          pendingSync: wasOffline,
        ),
      );
      if (wasOffline) _syncStatus = _SyncStatus.waiting;
    });
  }

  void _openAddCustomerSheet() {
    final formKey = GlobalKey<FormState>();
    var customerName = '';
    var customerPhone = '+251 ';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: const BoxDecoration(
                color: _cream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Form(
                key: formKey,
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
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Add Customer',
                            style: TextStyle(
                              color: _forest,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close add customer',
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const AppInputLabel(
                      'Full Name',
                      fontWeight: FontWeight.w500,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      initialValue: customerName,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (value) => customerName = value,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Tigist Haile',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter the customer name.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    const AppInputLabel(
                      'Phone Number',
                      fontWeight: FontWeight.w500,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      initialValue: customerPhone,
                      keyboardType: TextInputType.phone,
                      onChanged: (value) => customerPhone = value,
                      decoration: const InputDecoration(
                        hintText: '+251 91 000 0000',
                      ),
                      validator: (value) =>
                          value == null || value.trim().length < 7
                          ? 'Enter the customer phone number.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final saved = await _addCustomer(
                            customerName.trim(),
                            customerPhone.trim(),
                          );
                          if (saved && sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text('Save Customer'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _addCustomer(String name, String phone) async {
    try {
      final customer = await widget.database
          .into(widget.database.customers)
          .insertReturning(
            CustomersCompanion.insert(
              shopId: _shopId,
              name: name,
              phone: phone,
            ),
          );
      if (!mounted) return false;
      setState(() {
        _customers.insert(
          0,
          _CreditCustomer(
            id: customer.id,
            name: customer.name,
            phone: customer.phone,
            balanceSantim: 0,
            history: [],
          ),
        );
        if (_syncStatus != _SyncStatus.synced) {
          _syncStatus = _SyncStatus.waiting;
        }
      });
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Could not save customer: $error')),
          );
      }
      return false;
    }
  }

  void _cycleSyncStatus() {
    setState(() {
      _syncStatus = switch (_syncStatus) {
        _SyncStatus.synced => _SyncStatus.offline,
        _SyncStatus.offline => _SyncStatus.waiting,
        _SyncStatus.waiting => _SyncStatus.synced,
      };
      if (_syncStatus == _SyncStatus.synced) {
        for (final customer in _customers) {
          for (var i = 0; i < customer.history.length; i++) {
            final entry = customer.history[i];
            if (entry.pendingSync) {
              customer.history[i] = _CreditEntry(
                id: entry.id,
                type: entry.type,
                date: entry.date,
                amountSantim: entry.amountSantim,
                recordedBy: entry.recordedBy,
                items: entry.items,
              );
            }
          }
        }
      }
    });
  }
}

enum _PaymentMode { full, partial }

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.customer, required this.onTap});

  final _CreditCustomer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isOwing = customer.balanceSantim > 0;
    final status = !isOwing ? 'Paid off' : null;

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (status != null) _StatusBadge(status: status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      customer.phone,
                      style: const TextStyle(color: _mutedInk, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Last payment: ${customer.lastPaymentDate == null ? 'None yet' : _formatDate(customer.lastPaymentDate!)}',
                      style: const TextStyle(color: _mutedInk, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatMoney(customer.balanceSantim),
                    style: TextStyle(
                      color: isOwing ? _forest : _mutedInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: _mutedInk, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({required this.entry});

  final _CreditEntry entry;

  @override
  Widget build(BuildContext context) {
    final isPayment = entry.type == _EntryType.payment;
    final amountColor = isPayment ? _emerald : _ink;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0B3D2E),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _StatusBadge(status: isPayment ? 'Payment' : 'Credit Sale'),
              if (entry.pendingSync) ...[
                const SizedBox(width: 6),
                const Flexible(child: _StatusBadge(status: 'Waiting to sync')),
              ],
              const Spacer(),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${isPayment ? '− ' : '+ '}${_formatMoney(entry.amountSantim)}',
                    style: TextStyle(
                      color: amountColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (entry.items.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              entry.items,
              style: const TextStyle(color: _ink, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1, color: _outline),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  _formatDateTime(entry.date),
                  style: const TextStyle(color: _mutedInk, fontSize: 10),
                ),
              ),
              Text(
                'By ${entry.recordedBy}',
                style: const TextStyle(
                  color: _mutedInk,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'Paid off' || 'Payment' => (_mint, _mintInk),
      'Overdue' ||
      'Old debt' ||
      'Waiting to sync' => (_orangeContainer, _orangeInk),
      _ => (_surface, _mutedInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AddCustomerButton extends StatelessWidget {
  const _AddCustomerButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.person_add_alt_1, size: 16),
      label: const Text('Add Customer'),
      style: FilledButton.styleFrom(
        backgroundColor: _forest,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _PaymentModeButton extends StatelessWidget {
  const _PaymentModeButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? _forest : Colors.white,
          foregroundColor: selected ? Colors.white : _ink,
          side: BorderSide(color: selected ? _forest : _outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    );
  }
}

class _SuccessRow extends StatelessWidget {
  const _SuccessRow({
    required this.label,
    required this.value,
    this.isSync = false,
  });

  final String label;
  final String value;
  final bool isSync;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: _mutedInk, fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: isSync ? _mintInk : _forest,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

String _formatMoney(int santim) {
  final birr = santim ~/ 100;
  final groupedBirr = birr.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'ETB $groupedBirr.${(santim % 100).toString().padLeft(2, '0')}';
}

int? _parseMoneyToSantim(String input) {
  final value = input.trim().replaceAll(',', '');
  if (value.isEmpty) return null;
  final parts = value.split('.');
  if (parts.length > 2 ||
      parts[0].isEmpty ||
      !RegExp(r'^\d+$').hasMatch(parts[0]) ||
      (parts.length == 2 &&
          (parts[1].isEmpty ||
              parts[1].length > 2 ||
              !RegExp(r'^\d+$').hasMatch(parts[1])))) {
    return null;
  }
  final wholeBirr = int.tryParse(parts[0]);
  if (wholeBirr == null) return null;
  final fractionalSantim = parts.length == 1
      ? 0
      : int.parse(parts[1].padRight(2, '0'));
  return wholeBirr * 100 + fractionalSantim;
}

String _formatDate(DateTime date) {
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
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
}

String _formatDateTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  return '${_formatDate(date)} · $hour:$minute $period';
}

int _roundRatio(int numerator, int denominator) {
  if (denominator <= 0) {
    throw StateError('A sale unit conversion must be greater than zero.');
  }
  return (numerator + denominator ~/ 2) ~/ denominator;
}

String _formatSaleItem(SaleItem item) {
  if (item.quantityPerSaleUnitAtSale <= 0) {
    throw StateError('A sale item has an invalid unit conversion.');
  }
  final quantity = item.quantityInBaseUnits / item.quantityPerSaleUnitAtSale;
  final formattedQuantity = quantity
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return '${item.productNameSnapshot} × $formattedQuantity ${item.unitLabelSnapshot}';
}

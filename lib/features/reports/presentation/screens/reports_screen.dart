// ignore_for_file: file_names

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/reports/presentation/report_export.dart';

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

enum _ReportPeriod { today, week, month, custom }

enum _SalesDateFilter { all, today, week, month }

enum _SalesPaymentFilter { all, cash, credit }

class _ChartPoint {
  const _ChartPoint({
    required this.label,
    required this.salesSantim,
    required this.profitSantim,
  });

  final String label;
  final int salesSantim;
  final int profitSantim;
}

class _ReportData {
  const _ReportData({
    required this.salesSantim,
    required this.profitSantim,
    required this.transactionCount,
    required this.creditSantim,
    required this.cashSantim,
    required this.repaymentsSantim,
    required this.chartMaximumSantim,
    required this.chartPoints,
    required this.topProducts,
    required this.slowProducts,
    required this.expiredLosses,
  });

  final int salesSantim;
  final int profitSantim;
  final int transactionCount;
  final int creditSantim;
  final int cashSantim;
  final int repaymentsSantim;
  final int chartMaximumSantim;
  final List<_ChartPoint> chartPoints;
  final List<_ProductPerformance> topProducts;
  final List<_ProductPerformance> slowProducts;
  final List<_ExpiredLoss> expiredLosses;
}

class _ReportSnapshot {
  const _ReportSnapshot({
    required this.sales,
    required this.payments,
    required this.products,
    required this.expiredLosses,
  });

  final List<_ReportSale> sales;
  final List<Payment> payments;
  final List<Product> products;
  final List<_ExpiredLoss> expiredLosses;
}

class _ProductPerformance {
  const _ProductPerformance({
    required this.name,
    required this.quantity,
    required this.quantityValue,
    this.salesSantim,
  });

  final String name;
  final String quantity;
  final double quantityValue;
  final int? salesSantim;
}

class _ExpiredLoss {
  const _ExpiredLoss({
    required this.name,
    required this.quantity,
    required this.costSantim,
  });

  final String name;
  final String quantity;
  final int costSantim;
}

class _SaleLine {
  const _SaleLine({
    required this.name,
    required this.amountSantim,
    required this.quantity,
    required this.unitLabel,
    required this.productId,
    required this.productName,
  });

  final String name;
  final int amountSantim;
  final double quantity;
  final String unitLabel;
  final String? productId;
  final String productName;
}

class _ReportSale {
  const _ReportSale({
    required this.id,
    required this.time,
    required this.date,
    required this.summary,
    required this.totalSantim,
    required this.profitSantim,
    required this.payment,
    required this.user,
    required this.lines,
  });

  final String id;
  final String time;
  final DateTime date;
  final String summary;
  final int totalSantim;
  final int profitSantim;
  final String payment;
  final String user;
  final List<_SaleLine> lines;
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.database,
    this.showAllSales = false,
  });

  final AppDatabase database;
  final bool showAllSales;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _periods = _ReportPeriod.values;
  _ReportPeriod _activePeriod = _ReportPeriod.week;
  late final StreamSubscription<_ReportSnapshot> _reportSubscription;
  _ReportSnapshot? _reportSnapshot;
  Object? _reportError;
  final _salesSearchController = TextEditingController();
  _SalesDateFilter _salesDateFilter = _SalesDateFilter.all;
  _SalesPaymentFilter _salesPaymentFilter = _SalesPaymentFilter.all;
  late bool _showAllSales;
  String? _customRangeLabel;
  DateTimeRange? _customRange;
  _ChartPoint? _focusedPoint;

  @override
  void initState() {
    super.initState();
    _showAllSales = widget.showAllSales;
    final reportStream = widget.database
        .customSelect(
          'SELECT 1',
          readsFrom: {
            widget.database.sales,
            widget.database.saleItems,
            widget.database.payments,
            widget.database.products,
            widget.database.productUnits,
            widget.database.stockBatches,
            widget.database.stockMovements,
            widget.database.users,
          },
        )
        .watch()
        .asyncMap((_) => _loadReportSnapshot());
    _reportSubscription = reportStream.listen(
      (report) {
        if (!mounted) return;
        setState(() {
          _reportSnapshot = report;
          _reportError = null;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;
        setState(() => _reportError = error);
      },
    );
  }

  Future<_ReportSnapshot> _loadReportSnapshot() async {
    final database = widget.database;
    final sales = await database.select(database.sales).get();
    final saleItems = await database.select(database.saleItems).get();
    final users = await database.select(database.users).get();
    final products = await database.select(database.products).get();
    final payments = await database.select(database.payments).get();
    final batches = await database.select(database.stockBatches).get();
    final movements = await database.select(database.stockMovements).get();
    final productUnits = await database.select(database.productUnits).get();
    final stockUnitSizes = {
      for (final unit in productUnits)
        if (unit.unitRole == 'stock') unit.productId: unit.quantityInStockUnits,
    };

    final itemsBySale = <String, List<SaleItem>>{};
    for (final item in saleItems) {
      itemsBySale.putIfAbsent(item.saleId, () => []).add(item);
    }
    final userNames = {for (final user in users) user.id: user.displayName};
    final productNames = {
      for (final product in products) product.id: product.name,
    };
    final reportSales = <_ReportSale>[];
    for (final sale in sales) {
      final lines = (itemsBySale[sale.id] ?? []).map((item) {
        final quantity =
            item.quantityInBaseUnits / item.quantityPerSaleUnitAtSale;
        final amount = _roundRatio(
          item.quantityInBaseUnits * item.sellingPriceSantimAtSale,
          item.quantityPerSaleUnitAtSale,
        );
        final productName = item.productNameSnapshot;
        return _SaleLine(
          name:
              '$productName × ${_formatQuantity(quantity)} ${item.unitLabelSnapshot}',
          amountSantim: amount,
          quantity: quantity,
          unitLabel: item.unitLabelSnapshot,
          productId: item.productId,
          productName: productName,
        );
      }).toList();
      final date = sale.soldAt.toLocal();
      reportSales.add(
        _ReportSale(
          id: sale.id,
          time: _formatSaleDateTime(date),
          date: date,
          summary: lines.map((line) => line.name).join(', '),
          totalSantim: lines.fold(
            0,
            (total, line) => total + line.amountSantim,
          ),
          profitSantim: (itemsBySale[sale.id] ?? []).fold<int>(
            0,
            (total, item) =>
                total +
                _roundRatio(
                  item.quantityInBaseUnits *
                      (item.sellingPriceSantimAtSale -
                          item.costPriceSantimAtSale),
                  item.quantityPerSaleUnitAtSale,
                ),
          ),
          payment: sale.paymentMethod.toLowerCase() == 'cash'
              ? 'Cash'
              : 'Credit',
          user: userNames[sale.userId] ?? 'Unknown',
          lines: lines,
        ),
      );
    }

    final movementsByBatch = <String, int>{};
    for (final movement in movements) {
      final batchId = movement.batchId;
      if (batchId != null) {
        movementsByBatch.update(
          batchId,
          (quantity) => quantity + movement.quantityDelta,
          ifAbsent: () => movement.quantityDelta,
        );
      }
    }
    final today = _dateOnly(DateTime.now());
    final expiredLosses = <_ExpiredLoss>[];
    for (final batch in batches) {
      final expiry = batch.expiryDate?.toLocal();
      if (expiry == null || !_dateOnly(expiry).isBefore(today)) continue;
      final remaining = movementsByBatch[batch.id] ?? batch.receivedQuantity;
      if (remaining <= 0) continue;
      final product = products.where((item) => item.id == batch.productId);
      final stockUnitSize = stockUnitSizes[batch.productId];
      if (stockUnitSize == null || stockUnitSize <= 0) {
        throw StateError(
          'Product ${batch.productId} has no valid stock unit for its expired batch.',
        );
      }
      final productName = product.isEmpty
          ? productNames[batch.productId] ?? 'Unknown product'
          : product.first.name;
      final baseUnit = product.isEmpty ? '' : ' ${product.first.baseStockUnit}';
      expiredLosses.add(
        _ExpiredLoss(
          name: productName,
          quantity: '${_formatQuantity(remaining.toDouble())}$baseUnit',
          costSantim: _roundRatio(
            remaining * batch.purchaseCostSantimPerStockUnit,
            stockUnitSize,
          ),
        ),
      );
    }
    expiredLosses.sort(
      (first, second) => second.costSantim.compareTo(first.costSantim),
    );

    return _ReportSnapshot(
      sales: reportSales
        ..sort((first, second) => second.date.compareTo(first.date)),
      payments: payments,
      products: products,
      expiredLosses: expiredLosses,
    );
  }

  _ReportData _buildReportData(_ReportSnapshot snapshot) {
    final range = _periodBounds(_activePeriod);
    final periodSales = snapshot.sales
        .where(
          (sale) =>
              !sale.date.isBefore(range.start) && sale.date.isBefore(range.end),
        )
        .toList();
    final salesSantim = periodSales.fold<int>(
      0,
      (total, sale) => total + sale.totalSantim,
    );
    final profitSantim = periodSales.fold<int>(
      0,
      (total, sale) => total + sale.profitSantim,
    );
    final cashSantim = periodSales
        .where((sale) => sale.payment == 'Cash')
        .fold<int>(0, (total, sale) => total + sale.totalSantim);
    final creditSantim = periodSales
        .where((sale) => sale.payment == 'Credit')
        .fold<int>(0, (total, sale) => total + sale.totalSantim);
    final repaymentsSantim = snapshot.payments
        .where((payment) {
          final paidAt = payment.paidAt.toLocal();
          return !paidAt.isBefore(range.start) && paidAt.isBefore(range.end);
        })
        .fold<int>(0, (total, payment) => total + payment.amountSantim);

    final performance =
        <String, ({String name, String unit, double quantity, int sales})>{};
    for (final sale in periodSales) {
      for (final line in sale.lines) {
        final key = line.productId ?? line.productName;
        final previous = performance[key];
        performance[key] = (
          name: line.productName,
          unit: line.unitLabel,
          quantity: (previous?.quantity ?? 0) + line.quantity,
          sales: (previous?.sales ?? 0) + line.amountSantim,
        );
      }
    }
    final topProducts =
        performance.values.where((product) => product.quantity > 0).toList()
          ..sort((first, second) => second.quantity.compareTo(first.quantity));
    final slowProducts = <_ProductPerformance>[
      for (final product in snapshot.products.where(
        (product) => product.active,
      ))
        _ProductPerformance(
          name: product.name,
          quantity:
              '${_formatQuantity(performance[product.id]?.quantity ?? 0)} ${_baseUnitLabel(product.baseStockUnit)} sold',
          quantityValue: performance[product.id]?.quantity ?? 0,
        ),
    ];
    for (final product in performance.entries) {
      if (snapshot.products.any((stored) => stored.id == product.key)) continue;
      slowProducts.add(
        _ProductPerformance(
          name: product.value.name,
          quantity:
              '${_formatQuantity(product.value.quantity)} ${product.value.unit} sold',
          quantityValue: product.value.quantity,
        ),
      );
    }
    slowProducts.sort((first, second) {
      final comparison = first.quantityValue.compareTo(second.quantityValue);
      return comparison != 0 ? comparison : first.name.compareTo(second.name);
    });

    final bucketCount = switch (_activePeriod) {
      _ReportPeriod.today => 6,
      _ReportPeriod.week => 7,
      _ReportPeriod.month => 5,
      _ReportPeriod.custom => math.min(
        7,
        math.max(1, range.end.difference(range.start).inDays),
      ),
    };
    final chartSales = List<int>.filled(bucketCount, 0);
    final chartProfits = List<int>.filled(bucketCount, 0);
    final chartLabels = List<String>.generate(bucketCount, (index) {
      if (_activePeriod == _ReportPeriod.today) {
        return '${(index * 4).toString().padLeft(2, '0')}:00';
      }
      if (_activePeriod == _ReportPeriod.month) return 'W${index + 1}';
      final day = range.start.add(Duration(days: index));
      return '${day.day}/${day.month}';
    });
    for (final sale in periodSales) {
      final index = switch (_activePeriod) {
        _ReportPeriod.today => (sale.date.hour ~/ 4).clamp(0, bucketCount - 1),
        _ReportPeriod.month => ((sale.date.day - 1) ~/ 7).clamp(
          0,
          bucketCount - 1,
        ),
        _ =>
          ((sale.date.difference(range.start).inDays * bucketCount) ~/
                  math.max(1, range.end.difference(range.start).inDays))
              .clamp(0, bucketCount - 1),
      };
      chartSales[index] += sale.totalSantim;
      chartProfits[index] += sale.profitSantim;
    }
    final chartPoints = [
      for (var index = 0; index < bucketCount; index++)
        _ChartPoint(
          label: chartLabels[index],
          salesSantim: chartSales[index],
          profitSantim: chartProfits[index],
        ),
    ];
    final chartMaximum = chartPoints.fold<int>(
      1,
      (maximum, point) => maximum < point.salesSantim
          ? point.salesSantim
          : maximum < point.profitSantim
          ? point.profitSantim
          : maximum,
    );

    return _ReportData(
      salesSantim: salesSantim,
      profitSantim: profitSantim,
      transactionCount: periodSales.length,
      creditSantim: creditSantim,
      cashSantim: cashSantim,
      repaymentsSantim: repaymentsSantim,
      chartMaximumSantim: chartMaximum,
      chartPoints: chartPoints,
      topProducts: topProducts
          .take(5)
          .map(
            (product) => _ProductPerformance(
              name: product.name,
              quantity:
                  '${_formatQuantity(product.quantity)} ${product.unit} sold',
              quantityValue: product.quantity,
              salesSantim: product.sales,
            ),
          )
          .toList(),
      slowProducts: slowProducts.take(5).toList(),
      expiredLosses: snapshot.expiredLosses,
    );
  }

  DateTimeRange _periodBounds(_ReportPeriod period) {
    final today = _dateOnly(DateTime.now());
    return switch (period) {
      _ReportPeriod.today => DateTimeRange(
        start: today,
        end: today.add(const Duration(days: 1)),
      ),
      _ReportPeriod.week => DateTimeRange(
        start: _startOfWeek(today),
        end: today.add(const Duration(days: 1)),
      ),
      _ReportPeriod.month => DateTimeRange(
        start: DateTime(today.year, today.month),
        end: today.add(const Duration(days: 1)),
      ),
      _ReportPeriod.custom =>
        _customRange == null
            ? DateTimeRange(
                start: _startOfWeek(today),
                end: today.add(const Duration(days: 1)),
              )
            : DateTimeRange(
                start: _dateOnly(_customRange!.start),
                end: _dateOnly(_customRange!.end).add(const Duration(days: 1)),
              ),
    };
  }

  String _periodRangeLabel(_ReportPeriod period) {
    final range = _periodBounds(period);
    final lastDay = range.end.subtract(const Duration(days: 1));
    return '${_formatDate(range.start)} – ${_formatDate(lastDay)}';
  }

  List<_ReportSale> _filteredSales(List<_ReportSale> sales) {
    final query = _salesSearchController.text.trim().toLowerCase();
    return sales.where((sale) {
      final matchesQuery =
          query.isEmpty ||
          sale.summary.toLowerCase().contains(query) ||
          sale.user.toLowerCase().contains(query) ||
          sale.payment.toLowerCase().contains(query) ||
          sale.lines.any((line) => line.name.toLowerCase().contains(query));
      final matchesPayment = switch (_salesPaymentFilter) {
        _SalesPaymentFilter.all => true,
        _SalesPaymentFilter.cash => sale.payment == 'Cash',
        _SalesPaymentFilter.credit => sale.payment == 'Credit',
      };
      final saleDate = _dateOnly(sale.date);
      final today = _dateOnly(DateTime.now());
      final weekStart = _startOfWeek(today);
      final matchesDate = switch (_salesDateFilter) {
        _SalesDateFilter.all => true,
        _SalesDateFilter.today => saleDate == today,
        _SalesDateFilter.week =>
          !saleDate.isBefore(weekStart) &&
              saleDate.isBefore(today.add(const Duration(days: 1))),
        _SalesDateFilter.month =>
          saleDate.year == today.year &&
              saleDate.month == today.month &&
              !saleDate.isAfter(today),
      };
      return matchesQuery && matchesPayment && matchesDate;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  void dispose() {
    unawaited(_reportSubscription.cancel());
    _salesSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            children: [
              _showAllSales ? _buildAllSalesHeader() : _buildHeader(),
              if (!_showAllSales) _buildPeriodSelector(),
              Expanded(
                child: _reportError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Could not load report data: $_reportError',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _mutedInk),
                          ),
                        ),
                      )
                    : _reportSnapshot == null
                    ? const Center(
                        child: CircularProgressIndicator(color: _forest),
                      )
                    : _showAllSales
                    ? _buildAllSalesContent(_reportSnapshot!.sales)
                    : _buildReportData(_reportSnapshot!).transactionCount == 0
                    ? _buildEmptyState()
                    : _buildReportContent(
                        _buildReportData(_reportSnapshot!),
                        _reportSnapshot!.sales,
                      ),
              ),
              AppBottomNavigationBar(
                selectedDestination: AppDestination.reports,
                onDestinationSelected: (destination) =>
                    AppNavigation.goTo(context, destination),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return AppScreenHeader(
      title: 'Reports',
      subtitle: 'Ohana Mini Market · Shared activity',
      subtitleFontSize: 11,
      trailing: AppSyncStatusPill(
        database: widget.database,
        horizontalPadding: 10,
        verticalPadding: 7,
        iconGap: 5,
        fontSize: 10,
        borderOpacity: 0.24,
      ),
    );
  }

  Widget _buildAllSalesHeader() {
    return Container(
      width: double.infinity,
      color: _forest,
      padding: EdgeInsets.fromLTRB(
        12,
        MediaQuery.paddingOf(context).top + 8,
        20,
        12,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to reports',
            onPressed: () => setState(() => _showAllSales = false),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All Sales',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Search and filter sales history',
                  style: TextStyle(color: _mint, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllSalesContent(List<_ReportSale> allSales) {
    final sales = _filteredSales(allSales);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        TextField(
          controller: _salesSearchController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search products, staff, or payment type',
            prefixIcon: const Icon(Icons.search, color: _mutedInk),
            suffixIcon: _salesSearchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _salesSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Date',
          style: TextStyle(
            color: _forest,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in _SalesDateFilter.values) ...[
                _PeriodChip(
                  label: switch (filter) {
                    _SalesDateFilter.all => 'All time',
                    _SalesDateFilter.today => 'Today',
                    _SalesDateFilter.week => 'This week',
                    _SalesDateFilter.month => 'This month',
                  },
                  selected: filter == _salesDateFilter,
                  onPressed: () => setState(() => _salesDateFilter = filter),
                ),
                if (filter != _SalesDateFilter.values.last)
                  const SizedBox(width: 7),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Payment method',
          style: TextStyle(
            color: _forest,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final filter in _SalesPaymentFilter.values) ...[
              _PeriodChip(
                label: switch (filter) {
                  _SalesPaymentFilter.all => 'All',
                  _SalesPaymentFilter.cash => 'Cash',
                  _SalesPaymentFilter.credit => 'Credit',
                },
                selected: filter == _salesPaymentFilter,
                onPressed: () => setState(() => _salesPaymentFilter = filter),
              ),
              if (filter != _SalesPaymentFilter.values.last)
                const SizedBox(width: 7),
            ],
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Sales History',
                style: TextStyle(
                  color: _forest,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '${sales.length} ${sales.length == 1 ? 'sale' : 'sales'}',
              style: const TextStyle(color: _mutedInk, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (sales.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _outline),
            ),
            child: const Column(
              children: [
                Icon(Icons.search_off, color: _mutedInk, size: 30),
                SizedBox(height: 8),
                Text(
                  'No sales match these filters.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else
          _buildSalesList(sales),
      ],
    );
  }

  Widget _buildSalesList(List<_ReportSale> sales) {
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
            for (var index = 0; index < sales.length; index++) ...[
              _SaleHistoryRow(
                sale: sales[index],
                onTap: () => _showSaleDetails(sales[index]),
              ),
              if (index != sales.length - 1)
                const Divider(height: 1, color: _outline),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodSelector() {
    final rangeText = _activePeriod == _ReportPeriod.custom
        ? _customRangeLabel ?? 'Select a custom date range'
        : _periodRangeLabel(_activePeriod);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final period in _periods) ...[
                  _PeriodChip(
                    label: _periodLabel(period),
                    selected: _activePeriod == period,
                    onPressed: () {
                      if (period == _ReportPeriod.custom) {
                        _openCustomDatePicker();
                      } else {
                        setState(() {
                          _activePeriod = period;
                          _focusedPoint = null;
                        });
                      }
                    },
                  ),
                  if (period != _periods.last) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  rangeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _mutedInk, fontSize: 10),
                ),
              ),
              TextButton.icon(
                onPressed: _reportSnapshot == null
                    ? null
                    : _showDownloadOptions,
                icon: const Icon(Icons.download, size: 18),
                label: const Text('Download'),
                style: TextButton.styleFrom(foregroundColor: _forest),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDownloadOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cream,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf, color: _forest),
              title: const Text('Download as PDF', style: TextStyle(color: Colors.black)),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_downloadReport(asPdf: true));
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart, color: _forest),
              title: const Text('Download as Excel', style: TextStyle(color: Colors.black)),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_downloadReport(asPdf: false));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadReport({required bool asPdf}) async {
    final messenger = ScaffoldMessenger.of(context);
    final snapshot = _reportSnapshot!;
    final data = _buildReportData(snapshot);
    final range = _periodBounds(_activePeriod);
    final periodName = switch (_activePeriod) {
      _ReportPeriod.today => 'Daily',
      _ReportPeriod.week => 'Weekly',
      _ReportPeriod.month => 'Monthly',
      _ReportPeriod.custom => 'Custom',
    };
    // The PDF font cannot draw these symbols, so use simple ones.
    String clean(String text) => text
        .replaceAll('×', 'x')
        .replaceAll('–', '-')
        .replaceAll('·', '-');
    final sales = snapshot.sales.where(
      (sale) =>
          !sale.date.isBefore(range.start) && sale.date.isBefore(range.end),
    );
    final day = range.start;

    try {
      final path = await saveReport(
        asPdf: asPdf,
        fileName: 'Ohana_${periodName}_${day.year}-${day.month}-${day.day}',
        title: clean(
          'Ohana $periodName Report: ${_periodRangeLabel(_activePeriod)}',
        ),
        sections: [
          ReportSection(
            title: 'Summary',
            headers: ['Item', 'Value'],
            rows: [
              ['Total sales', _formatMoney(data.salesSantim)],
              ['Profit', _formatMoney(data.profitSantim)],
              ['Number of sales', '${data.transactionCount}'],
              ['Cash sales', _formatMoney(data.cashSantim)],
              ['Credit sales', _formatMoney(data.creditSantim)],
              ['Credit repayments', _formatMoney(data.repaymentsSantim)],
            ],
          ),
          ReportSection(
            title: 'Sales',
            headers: ['Date', 'Items', 'Payment', 'User', 'Total', 'Profit'],
            rows: [
              for (final sale in sales)
                [
                  clean(sale.time),
                  clean(sale.summary),
                  sale.payment,
                  sale.user,
                  _formatMoney(sale.totalSantim),
                  _formatMoney(sale.profitSantim),
                ],
            ],
          ),
          ReportSection(
            title: 'Top-selling products',
            headers: ['Product', 'Quantity', 'Sales'],
            rows: [
              for (final product in data.topProducts)
                [
                  product.name,
                  product.quantity,
                  _formatMoney(product.salesSantim ?? 0),
                ],
            ],
          ),
          ReportSection(
            title: 'Expired stock losses (all current)',
            headers: ['Product', 'Quantity', 'Cost'],
            rows: [
              for (final loss in data.expiredLosses)
                [loss.name, loss.quantity, _formatMoney(loss.costSantim)],
            ],
          ),
        ],
      );
      if (path != null) {
        messenger.showSnackBar(const SnackBar(content: Text('Report saved.')));
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not save the report: $error')),
      );
    }
  }

  Widget _buildReportContent(_ReportData data, List<_ReportSale> sales) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        _buildSummaryGrid(data),
        const SizedBox(height: 14),
        _buildSalesChart(data),
        const SizedBox(height: 14),
        _buildPaymentBreakdown(data),
        const SizedBox(height: 14),
        _buildProductPerformance(data),
        const SizedBox(height: 14),
        _buildExpiredLosses(data.expiredLosses),
        const SizedBox(height: 14),
        _buildSalesHistory(sales),
      ],
    );
  }

  Widget _buildSummaryGrid(_ReportData data) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.48,
      children: [
        _SummaryCard(
          label: 'Total Sales',
          value: _formatMoney(data.salesSantim),
          comparison: 'Selected period',
          positive: true,
        ),
        _SummaryCard(
          label: 'Profit',
          value: _formatMoney(data.profitSantim),
          comparison: 'Saved sale costs',
          positive: true,
        ),
        _SummaryCard(
          label: 'Number of Sales',
          value: '${data.transactionCount} transactions',
          comparison: 'Recorded sales',
          positive: true,
          valueColor: _ink,
        ),
        _SummaryCard(
          label: 'Credit Given',
          value: _formatMoney(data.creditSantim),
          comparison: 'Credit transactions',
          positive: true,
          valueColor: _ink,
        ),
      ],
    );
  }

  Widget _buildSalesChart(_ReportData data) {
    final selectedPoint = _focusedPoint;
    return _ReportCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Sales & Profit',
                  style: TextStyle(
                    color: _forest,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const _ChartLegend(color: _forest, label: 'Sales'),
              const SizedBox(width: 8),
              const _ChartLegend(color: _emerald, label: 'Profit'),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 134,
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatCompactMoney(data.chartMaximumSantim),
                        style: const TextStyle(color: _mutedInk, fontSize: 9),
                      ),
                      Text(
                        _formatCompactMoney(data.chartMaximumSantim ~/ 2),
                        style: const TextStyle(color: _mutedInk, fontSize: 9),
                      ),
                      const Text(
                        '0',
                        style: TextStyle(color: _mutedInk, fontSize: 9),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final point in data.chartPoints)
                              Expanded(
                                child: _ChartBarGroup(
                                  point: point,
                                  maximumSantim: data.chartMaximumSantim,
                                  selected: point == selectedPoint,
                                  onTap: () =>
                                      setState(() => _focusedPoint = point),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final point in data.chartPoints)
                            Expanded(
                              child: Text(
                                point.label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _mutedInk,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              selectedPoint == null
                  ? 'Tap any bar to inspect exact ETB figures.'
                  : '${selectedPoint.label} — Sales: ${_formatMoney(selectedPoint.salesSantim)} · Profit: ${_formatMoney(selectedPoint.profitSantim)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _forest, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentBreakdown(_ReportData data) {
    final cashPercent = data.salesSantim == 0
        ? 0.0
        : data.cashSantim / data.salesSantim;
    final creditPercent = data.salesSantim == 0
        ? 0.0
        : data.creditSantim / data.salesSantim;
    return _ReportCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Payment Breakdown',
            style: TextStyle(
              color: _forest,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  if (data.cashSantim > 0)
                    Expanded(
                      flex: (cashPercent * 1000).round().clamp(1, 1000),
                      child: Container(color: _forest),
                    ),
                  if (data.creditSantim > 0)
                    Expanded(
                      flex: (creditPercent * 1000).round().clamp(1, 1000),
                      child: Container(color: _orange),
                    ),
                ],
              ),
            ),
          ),
          _PaymentBreakdownRow(
            label: 'Cash sales',
            color: _forest,
            value:
                '${_formatMoney(data.cashSantim)} (${(cashPercent * 100).toStringAsFixed(1)}%)',
          ),
          const Divider(height: 1, color: _outline),
          _PaymentBreakdownRow(
            label: 'Credit sales',
            color: _orange,
            value:
                '${_formatMoney(data.creditSantim)} (${(creditPercent * 100).toStringAsFixed(1)}%)',
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Credit repayments received',
                        style: TextStyle(
                          color: _mintInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Tracked separately · not new sales',
                        style: TextStyle(color: _mutedInk, fontSize: 9),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatMoney(data.repaymentsSantim),
                  style: const TextStyle(
                    color: _forest,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductPerformance(_ReportData data) {
    return Column(
      children: [
        _ReportCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Top-Selling Products',
                style: TextStyle(
                  color: _forest,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              for (var index = 0; index < data.topProducts.length; index++)
                _ProductPerformanceRow(
                  product: data.topProducts[index],
                  rank: index + 1,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ReportCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Slow-Moving Products',
                style: TextStyle(
                  color: _forest,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (data.slowProducts.isEmpty)
                const Text(
                  'No product sales recorded for this period.',
                  style: TextStyle(color: _mutedInk, fontSize: 11),
                ),
              for (final product in data.slowProducts)
                _ProductPerformanceRow(product: product),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpiredLosses(List<_ExpiredLoss> expiredLosses) {
    return _ReportCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Expired Stock Losses',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _TinyBadge(
                label:
                    '${expiredLosses.length} ${expiredLosses.length == 1 ? 'item' : 'items'}',
                background: _orangeContainer,
                foreground: _orangeInk,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _orangeContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total expired cost value',
                        style: TextStyle(
                          color: _orangeInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Measured at purchase cost, not selling price',
                        style: TextStyle(color: _orangeInk, fontSize: 9),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatMoney(
                    expiredLosses.fold<int>(
                      0,
                      (total, loss) => total + loss.costSantim,
                    ),
                  ),
                  style: const TextStyle(
                    color: _orangeInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          if (expiredLosses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No expired stock remaining.',
                style: TextStyle(color: _mutedInk, fontSize: 11),
              ),
            ),
          for (final loss in expiredLosses) _ExpiredLossRow(loss: loss),
        ],
      ),
    );
  }

  Widget _buildSalesHistory(List<_ReportSale> allSales) {
    final sales = allSales
        .where((sale) {
          final range = _periodBounds(_activePeriod);
          return !sale.date.isBefore(range.start) &&
              sale.date.isBefore(range.end);
        })
        .take(4)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Sales History',
                style: TextStyle(
                  color: _forest,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _showAllSales = true;
                _salesDateFilter = _SalesDateFilter.all;
                _salesPaymentFilter = _SalesPaymentFilter.all;
                _salesSearchController.clear();
              }),
              style: TextButton.styleFrom(
                foregroundColor: _forest,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('View all'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (sales.isEmpty)
          const Text(
            'No sales in this period.',
            style: TextStyle(color: _mutedInk, fontSize: 11),
          )
        else
          _buildSalesList(sales),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _outline),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C0B3D2E),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: _surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long,
                  color: _mutedInk,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No sales recorded for this period.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _forest,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Try selecting Today, Week, Month, or a different custom date range.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _mutedInk, fontSize: 13),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => setState(() {
                  _activePeriod = _ReportPeriod.week;
                  _customRangeLabel = null;
                  _customRange = null;
                }),
                style: FilledButton.styleFrom(
                  backgroundColor: _forest,
                  foregroundColor: Colors.white,
                ),
                child: const Text('View This Week'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openCustomDatePicker() async {
    final now = _dateOnly(DateTime.now());
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 6)),
        end: now,
      ),
      helpText: 'Select custom dates',
      saveText: 'Apply Date Range',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme
              .copyWith(primary: _forest, secondary: _emerald, surface: _cream),
        ),
        child: child!,
      ),
    );
    if (selectedRange == null || !mounted) return;

    setState(() {
      _activePeriod = _ReportPeriod.custom;
      _focusedPoint = null;
      _customRange = selectedRange;
      _customRangeLabel =
          '${_formatDate(selectedRange.start)} – ${_formatDate(selectedRange.end)} · Custom range';
    });
  }

  void _showSaleDetails(_ReportSale sale) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Text(
                        'Sale Details',
                        style: TextStyle(
                          color: _forest,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close sale details',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(
                  '${sale.time} · Recorded by ${sale.user}',
                  style: const TextStyle(color: _mutedInk, fontSize: 11),
                ),
                const SizedBox(height: 14),
                _ReportCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (final line in sale.lines)
                        _SaleDetailLine(line: line),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _DetailValueRow(
                        label: 'Total Sale',
                        value: _formatMoney(sale.totalSantim),
                        valueColor: _forest,
                      ),
                      const SizedBox(height: 10),
                      _DetailValueRow(
                        label: 'Estimated Profit',
                        value: _formatMoney(sale.profitSantim),
                        valueColor: _emerald,
                      ),
                      const SizedBox(height: 10),
                      _DetailValueRow(
                        label: 'Payment Method',
                        value: sale.payment,
                        valueColor: _ink,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: FilledButton.styleFrom(
                      backgroundColor: _forest,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _periodLabel(_ReportPeriod period) => switch (period) {
    _ReportPeriod.today => 'Today',
    _ReportPeriod.week => 'Week',
    _ReportPeriod.month => 'Month',
    _ReportPeriod.custom => 'Custom dates',
  };
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0B3D2E),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.comparison,
    required this.positive,
    this.valueColor = _forest,
  });

  final String label;
  final String value;
  final String comparison;
  final bool positive;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final background = positive ? _mint : _orangeContainer;
    final foreground = positive ? _mintInk : _orangeInk;
    return Container(
      padding: const EdgeInsets.all(12),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _mutedInk, fontSize: 10),
          ),
          const SizedBox(height: 5),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          _TinyBadge(
            label: comparison,
            background: background,
            foreground: foreground,
          ),
        ],
      ),
    );
  }
}

class _TinyBadge extends StatelessWidget {
  const _TinyBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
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

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onPressed(),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? Colors.white : _mutedInk,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.white,
      selectedColor: _forest,
      side: BorderSide(color: selected ? _forest : _outline),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 3),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(color: _mutedInk, fontSize: 9)),
    ],
  );
}

class _ChartBarGroup extends StatelessWidget {
  const _ChartBarGroup({
    required this.point,
    required this.maximumSantim,
    required this.selected,
    required this.onTap,
  });

  final _ChartPoint point;
  final int maximumSantim;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final height = 100.0;
    final salesHeight = math.max(
      5.0,
      height * point.salesSantim / maximumSantim,
    );
    final profitHeight = math.max(
      4.0,
      height * point.profitSantim / maximumSantim,
    );
    return Semantics(
      button: true,
      label:
          '${point.label}: Sales ${_formatMoney(point.salesSantim)}, Profit ${_formatMoney(point.profitSantim)}',
      child: Material(
        color: selected ? _surface : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 7,
                  height: salesHeight,
                  decoration: const BoxDecoration(
                    color: _forest,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Container(
                  width: 7,
                  height: profitHeight,
                  decoration: const BoxDecoration(
                    color: _emerald,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentBreakdownRow extends StatelessWidget {
  const _PaymentBreakdownRow({
    required this.label,
    required this.color,
    required this.value,
  });

  final String label;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _ink, fontSize: 12),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductPerformanceRow extends StatelessWidget {
  const _ProductPerformanceRow({required this.product, this.rank});

  final _ProductPerformance product;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${rank == null ? '' : '$rank. '}${product.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _ink, fontSize: 12),
                ),
                Text(
                  product.quantity,
                  style: const TextStyle(color: _mutedInk, fontSize: 10),
                ),
              ],
            ),
          ),
          if (product.salesSantim != null) ...[
            const SizedBox(width: 8),
            Text(
              _formatMoney(product.salesSantim!),
              style: const TextStyle(
                color: _forest,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else ...[
            const SizedBox(width: 8),
            _TinyBadge(
              label: product.quantity,
              background: _surface,
              foreground: _mutedInk,
            ),
          ],
        ],
      ),
    );
  }
}

class _ExpiredLossRow extends StatelessWidget {
  const _ExpiredLossRow({required this.loss});

  final _ExpiredLoss loss;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loss.name,
                style: const TextStyle(color: _ink, fontSize: 12),
              ),
              Text(
                '${loss.quantity} lost',
                style: const TextStyle(color: _mutedInk, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${_formatMoney(loss.costSantim)} cost',
          style: const TextStyle(
            color: _orangeInk,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _SaleHistoryRow extends StatelessWidget {
  const _SaleHistoryRow({required this.sale, required this.onTap});

  final _ReportSale sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCash = sale.payment == 'Cash';
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          sale.time,
                          style: const TextStyle(
                            color: _mutedInk,
                            fontSize: 10,
                          ),
                        ),
                        _TinyBadge(
                          label: sale.payment,
                          background: isCash ? _mint : _orangeContainer,
                          foreground: isCash ? _mintInk : _orangeInk,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sale.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _ink, fontSize: 12),
                    ),
                    Text(
                      'Recorded by ${sale.user}',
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
                    _formatMoney(sale.totalSantim),
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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

class _SaleDetailLine extends StatelessWidget {
  const _SaleDetailLine({required this.line});

  final _SaleLine line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            line.name,
            style: const TextStyle(color: _ink, fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _formatMoney(line.amountSantim),
          style: const TextStyle(color: _ink, fontSize: 12),
        ),
      ],
    ),
  );
}

class _DetailValueRow extends StatelessWidget {
  const _DetailValueRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(color: _mutedInk, fontSize: 12),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        value,
        style: TextStyle(
          color: valueColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

String _formatMoney(int santim) {
  final birr = santim ~/ 100;
  final grouped = birr.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'ETB $grouped.${(santim % 100).toString().padLeft(2, '0')}';
}

String _formatCompactMoney(int santim) {
  final birr = santim ~/ 100;
  if (birr >= 1000) {
    final thousands = birr / 1000;
    final value = thousands == thousands.roundToDouble()
        ? thousands.toInt().toString()
        : thousands.toStringAsFixed(1);
    return 'ETB ${value}k';
  }
  return 'ETB $birr';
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

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _startOfWeek(DateTime date) =>
    _dateOnly(date).subtract(Duration(days: date.weekday - DateTime.monday));

int _roundRatio(int numerator, int denominator) {
  if (denominator <= 0) {
    throw ArgumentError.value(denominator, 'denominator', 'Must be positive.');
  }
  final halfDenominator = denominator ~/ 2;
  return numerator < 0
      ? -((-numerator + halfDenominator) ~/ denominator)
      : (numerator + halfDenominator) ~/ denominator;
}

String _formatQuantity(double quantity) {
  final formatted = quantity.toStringAsFixed(2);
  return formatted.replaceFirst(RegExp(r'\.?0+$'), '');
}

String _baseUnitLabel(String unit) => unit;

String _formatSaleDateTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period · ${date.day} ${_formatDate(date).split(' ')[1]}';
}

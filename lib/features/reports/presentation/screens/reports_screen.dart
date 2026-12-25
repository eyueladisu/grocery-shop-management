// ignore_for_file: file_names

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';
import 'package:ohana/core/presentation/widgets/app_offline_notice.dart';
import 'package:ohana/core/presentation/widgets/app_screen_header.dart';
import 'package:ohana/core/presentation/widgets/app_sync_status_pill.dart';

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

enum _ReportSyncStatus { synced, offline, waiting }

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
    required this.rangeLabel,
    required this.salesSantim,
    required this.salesComparison,
    required this.salesUp,
    required this.profitSantim,
    required this.profitComparison,
    required this.profitUp,
    required this.transactionCount,
    required this.transactionComparison,
    required this.transactionsUp,
    required this.creditSantim,
    required this.creditComparison,
    required this.creditUp,
    required this.cashSantim,
    required this.repaymentsSantim,
    required this.chartMaximumSantim,
    required this.chartLabels,
    required this.chartPoints,
  });

  final String rangeLabel;
  final int salesSantim;
  final String salesComparison;
  final bool salesUp;
  final int profitSantim;
  final String profitComparison;
  final bool profitUp;
  final int transactionCount;
  final String transactionComparison;
  final bool transactionsUp;
  final int creditSantim;
  final String creditComparison;
  final bool creditUp;
  final int cashSantim;
  final int repaymentsSantim;
  final int chartMaximumSantim;
  final List<String> chartLabels;
  final List<_ChartPoint> chartPoints;

  int get creditSalesSantim => salesSantim - cashSantim;

  factory _ReportData.forPeriod(_ReportPeriod period) {
    switch (period) {
      case _ReportPeriod.today:
        return _ReportData(
          rangeLabel: 'Today: 23 Dec 2026 · Compared to 22 Dec 2026',
          salesSantim: 342000,
          salesComparison: '↑ 9% vs prev',
          salesUp: true,
          profitSantim: 61500,
          profitComparison: '↑ 7% vs prev',
          profitUp: true,
          transactionCount: 24,
          transactionComparison: '↑ 4% vs prev',
          transactionsUp: true,
          creditSantim: 68000,
          creditComparison: '↓ 10% vs prev',
          creditUp: false,
          cashSantim: 274000,
          repaymentsSantim: 45000,
          chartMaximumSantim: 100000,
          chartLabels: const ['8a', '10a', '12p', '2p', '4p', '6p', '8p'],
          chartPoints: const [
            _ChartPoint(label: '8a', salesSantim: 32000, profitSantim: 5800),
            _ChartPoint(label: '10a', salesSantim: 64000, profitSantim: 11500),
            _ChartPoint(label: '12p', salesSantim: 78000, profitSantim: 14200),
            _ChartPoint(label: '2p', salesSantim: 49000, profitSantim: 8800),
            _ChartPoint(label: '4p', salesSantim: 56000, profitSantim: 10200),
            _ChartPoint(label: '6p', salesSantim: 41000, profitSantim: 7200),
            _ChartPoint(label: '8p', salesSantim: 22000, profitSantim: 3800),
          ],
        );
      case _ReportPeriod.week:
      case _ReportPeriod.custom:
        return const _ReportData(
          rangeLabel: '17 Dec – 23 Dec 2026 · Compared to 10 Dec – 16 Dec',
          salesSantim: 1245000,
          salesComparison: '↑ 12% vs prev',
          salesUp: true,
          profitSantim: 218000,
          profitComparison: '↑ 8% vs prev',
          profitUp: true,
          transactionCount: 86,
          transactionComparison: '↑ 6% vs prev',
          transactionsUp: true,
          creditSantim: 275000,
          creditComparison: '↓ 5% vs prev',
          creditUp: false,
          cashSantim: 970000,
          repaymentsSantim: 185000,
          chartMaximumSantim: 300000,
          chartLabels: ['Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed'],
          chartPoints: [
            _ChartPoint(label: 'Thu', salesSantim: 145000, profitSantim: 25500),
            _ChartPoint(label: 'Fri', salesSantim: 189000, profitSantim: 33000),
            _ChartPoint(label: 'Sat', salesSantim: 245000, profitSantim: 43500),
            _ChartPoint(label: 'Sun', salesSantim: 162000, profitSantim: 28000),
            _ChartPoint(label: 'Mon', salesSantim: 151000, profitSantim: 26500),
            _ChartPoint(label: 'Tue', salesSantim: 178000, profitSantim: 31000),
            _ChartPoint(label: 'Wed', salesSantim: 175000, profitSantim: 30500),
          ],
        );
      case _ReportPeriod.month:
        return const _ReportData(
          rangeLabel: '01 Dec – 23 Dec 2026 · Compared to 01 Nov – 23 Nov',
          salesSantim: 4680000,
          salesComparison: '↑ 14% vs prev',
          salesUp: true,
          profitSantim: 842000,
          profitComparison: '↑ 11% vs prev',
          profitUp: true,
          transactionCount: 318,
          transactionComparison: '↑ 9% vs prev',
          transactionsUp: true,
          creditSantim: 940000,
          creditComparison: '↑ 3% vs prev',
          creditUp: true,
          cashSantim: 3740000,
          repaymentsSantim: 720000,
          chartMaximumSantim: 1500000,
          chartLabels: ['W1', 'W2', 'W3', 'W4'],
          chartPoints: [
            _ChartPoint(
              label: 'W1',
              salesSantim: 1120000,
              profitSantim: 198000,
            ),
            _ChartPoint(
              label: 'W2',
              salesSantim: 1210000,
              profitSantim: 215000,
            ),
            _ChartPoint(
              label: 'W3',
              salesSantim: 1105000,
              profitSantim: 211000,
            ),
            _ChartPoint(
              label: 'W4',
              salesSantim: 1245000,
              profitSantim: 218000,
            ),
          ],
        );
    }
  }
}

class _ProductPerformance {
  const _ProductPerformance({
    required this.name,
    required this.quantity,
    this.salesSantim,
  });

  final String name;
  final String quantity;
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
  const _SaleLine({required this.name, required this.amountSantim});

  final String name;
  final int amountSantim;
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
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _periods = _ReportPeriod.values;
  static const _topProducts = [
    _ProductPerformance(
      name: 'Ambo Water 1L',
      quantity: '92 bottles',
      salesSantim: 414000,
    ),
    _ProductPerformance(
      name: 'Coca-Cola 500ml',
      quantity: '74 bottles',
      salesSantim: 407000,
    ),
    _ProductPerformance(name: 'Sugar', quantity: '32 kg', salesSantim: 304000),
    _ProductPerformance(
      name: 'Macaroni 500g',
      quantity: '28 packs',
      salesSantim: 238000,
    ),
    _ProductPerformance(
      name: 'Fresh Milk 1L',
      quantity: '18 bottles',
      salesSantim: 216000,
    ),
  ];
  static const _slowProducts = [
    _ProductPerformance(name: 'Omo Detergent 500g', quantity: '1 pack sold'),
    _ProductPerformance(name: 'Sunflower Crisps', quantity: '2 packs sold'),
    _ProductPerformance(name: 'Yoghurt 250g', quantity: '0 cups sold'),
  ];
  static const _expiredLosses = [
    _ExpiredLoss(
      name: 'Sliced White Bread',
      quantity: '4 loaves',
      costSantim: 20000,
    ),
    _ExpiredLoss(
      name: 'Fresh Milk 1L',
      quantity: '2 bottles',
      costSantim: 19000,
    ),
  ];
  static final _salesHistory = [
    _ReportSale(
      id: 's1',
      time: '10:35 AM · 23 Dec',
      date: DateTime(2026, 12, 23, 10, 35),
      summary: 'Ambo Water × 2, Sugar × 1 kg',
      totalSantim: 18500,
      profitSantim: 4300,
      payment: 'Cash',
      user: 'Hana',
      lines: [
        _SaleLine(name: 'Ambo Water 1L × 2', amountSantim: 9000),
        _SaleLine(name: 'Sugar × 1 kg', amountSantim: 9500),
      ],
    ),
    _ReportSale(
      id: 's2',
      time: '11:20 AM · 23 Dec',
      date: DateTime(2026, 12, 23, 11, 20),
      summary: 'Coca-Cola × 3, Macaroni × 1',
      totalSantim: 25000,
      profitSantim: 6200,
      payment: 'Credit',
      user: 'Dawit',
      lines: [
        _SaleLine(name: 'Coca-Cola 500ml × 3', amountSantim: 16500),
        _SaleLine(name: 'Macaroni 500g × 1', amountSantim: 8500),
      ],
    ),
    _ReportSale(
      id: 's3',
      time: '01:05 PM · 22 Dec',
      date: DateTime(2026, 12, 22, 13, 5),
      summary: 'Fresh Milk 1L × 2, Sunflower Crisps × 3',
      totalSantim: 34500,
      profitSantim: 8300,
      payment: 'Cash',
      user: 'Selam',
      lines: [
        _SaleLine(name: 'Fresh Milk 1L × 2', amountSantim: 24000),
        _SaleLine(name: 'Sunflower Crisps × 3', amountSantim: 10500),
      ],
    ),
    _ReportSale(
      id: 's4',
      time: '04:45 PM · 22 Dec',
      date: DateTime(2026, 12, 22, 16, 45),
      summary: 'Sugar × 3 kg, Macaroni 500g × 2',
      totalSantim: 45500,
      profitSantim: 8500,
      payment: 'Credit',
      user: 'Dawit',
      lines: [
        _SaleLine(name: 'Sugar × 3 kg', amountSantim: 28500),
        _SaleLine(name: 'Macaroni 500g × 2', amountSantim: 17000),
      ],
    ),
  ];

  _ReportPeriod _activePeriod = _ReportPeriod.week;
  _ReportSyncStatus _syncStatus = _ReportSyncStatus.synced;
  final _salesSearchController = TextEditingController();
  _SalesDateFilter _salesDateFilter = _SalesDateFilter.all;
  _SalesPaymentFilter _salesPaymentFilter = _SalesPaymentFilter.all;
  bool _showAllSales = false;
  String? _customRangeLabel;
  bool _customRangeEmpty = false;
  _ChartPoint? _focusedPoint;

  _ReportData get _data => _ReportData.forPeriod(_activePeriod);

  List<_ReportSale> get _filteredSales {
    final query = _salesSearchController.text.trim().toLowerCase();
    return _salesHistory.where((sale) {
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
      final saleDate = DateUtils.dateOnly(sale.date);
      final matchesDate = switch (_salesDateFilter) {
        _SalesDateFilter.all => true,
        _SalesDateFilter.today => saleDate == DateTime(2026, 12, 23),
        _SalesDateFilter.week =>
          !saleDate.isBefore(DateTime(2026, 12, 17)) &&
              !saleDate.isAfter(DateTime(2026, 12, 23)),
        _SalesDateFilter.month =>
          saleDate.year == 2026 && saleDate.month == 12 && saleDate.day <= 23,
      };
      return matchesQuery && matchesPayment && matchesDate;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  void dispose() {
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
              if (_syncStatus != _ReportSyncStatus.synced)
                _buildOfflineBanner(),
              if (!_showAllSales) _buildPeriodSelector(),
              Expanded(
                child: _showAllSales
                    ? _buildAllSalesContent()
                    : _customRangeEmpty
                    ? _buildEmptyState()
                    : _buildReportContent(),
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
    final (label, icon, iconColor) = switch (_syncStatus) {
      _ReportSyncStatus.synced => ('Synced', Icons.check_circle, _mint),
      _ReportSyncStatus.offline => ('Offline', Icons.cloud_off, _orange),
      _ReportSyncStatus.waiting => ('Waiting to sync', Icons.sync, _orange),
    };

    return AppScreenHeader(
      title: 'Reports',
      subtitle: 'Abebe Mini Market · Shared activity',
      subtitleFontSize: 11,
      trailing: AppSyncStatusPill(
        label: label,
        icon: icon,
        iconColor: iconColor,
        onTap: _cycleSyncStatus,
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

  Widget _buildAllSalesContent() {
    final sales = _filteredSales;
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

  Widget _buildOfflineBanner() {
    final offline = _syncStatus == _ReportSyncStatus.offline;
    return AppOfflineNotice(
      icon: offline ? Icons.cloud_off : Icons.sync,
      message: offline
          ? 'Offline mode: reports reflect this device only and may not yet include sales recorded on another device.'
          : 'Local transactions waiting to sync. Totals may update once synced with the other shop device.',
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      borderRadius: 16,
      fontSize: 10,
      fontWeight: FontWeight.normal,
      borderOpacity: 0.45,
    );
  }

  Widget _buildPeriodSelector() {
    final rangeText = _activePeriod == _ReportPeriod.custom
        ? _customRangeLabel ?? 'Select a custom date range'
        : _data.rangeLabel;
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
                          _customRangeEmpty = false;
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
          Text(
            rangeText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _mutedInk, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    final data = _data;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        _buildSummaryGrid(data),
        const SizedBox(height: 14),
        _buildSalesChart(data),
        const SizedBox(height: 14),
        _buildPaymentBreakdown(data),
        const SizedBox(height: 14),
        _buildProductPerformance(),
        const SizedBox(height: 14),
        _buildExpiredLosses(),
        const SizedBox(height: 14),
        _buildSalesHistory(),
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
          comparison: data.salesComparison,
          positive: data.salesUp,
        ),
        _SummaryCard(
          label: 'Profit',
          value: _formatMoney(data.profitSantim),
          comparison: data.profitComparison,
          positive: data.profitUp,
        ),
        _SummaryCard(
          label: 'Number of Sales',
          value: '${data.transactionCount} transactions',
          comparison: data.transactionComparison,
          positive: data.transactionsUp,
          valueColor: _ink,
        ),
        _SummaryCard(
          label: 'Credit Given',
          value: _formatMoney(data.creditSantim),
          comparison: data.creditComparison,
          positive: data.creditUp,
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
    final creditSantim = data.creditSalesSantim;
    final cashPercent = data.salesSantim == 0
        ? 0.0
        : data.cashSantim / data.salesSantim;
    final creditPercent = data.salesSantim == 0
        ? 0.0
        : creditSantim / data.salesSantim;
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
                  Expanded(
                    flex: (cashPercent * 1000).round(),
                    child: Container(color: _forest),
                  ),
                  Expanded(
                    flex: (creditPercent * 1000).round(),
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
                '${_formatMoney(creditSantim)} (${(creditPercent * 100).toStringAsFixed(1)}%)',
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

  Widget _buildProductPerformance() {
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
              for (var index = 0; index < _topProducts.length; index++)
                _ProductPerformanceRow(
                  product: _topProducts[index],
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
              for (final product in _slowProducts)
                _ProductPerformanceRow(product: product),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpiredLosses() {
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
              const _TinyBadge(
                label: '6 items',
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
                    _expiredLosses.fold<int>(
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
          for (final loss in _expiredLosses) _ExpiredLossRow(loss: loss),
        ],
      ),
    );
  }

  Widget _buildSalesHistory() {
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
        _buildSalesList(_salesHistory),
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
                  _customRangeEmpty = false;
                  _customRangeLabel = null;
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
    final now = DateTime(2026, 12, 23);
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 10),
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
      _customRangeLabel =
          '${_formatDate(selectedRange.start)} – ${_formatDate(selectedRange.end)} · Custom range';
      _customRangeEmpty = selectedRange.start.isAfter(now);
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

  void _cycleSyncStatus() {
    setState(() {
      _syncStatus = switch (_syncStatus) {
        _ReportSyncStatus.synced => _ReportSyncStatus.offline,
        _ReportSyncStatus.offline => _ReportSyncStatus.waiting,
        _ReportSyncStatus.waiting => _ReportSyncStatus.synced,
      };
    });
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

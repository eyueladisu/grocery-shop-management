// ignore_for_file: file_names

import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';

const _forest = Color(0xFF0B3D2E);
const _orange = Color(0xFFFF9F1C);
const _cream = Color(0xFFFBF9F3);
const _ink = Color(0xFF1B1C19);
const _mutedInk = Color(0xFF414944);
const _outline = Color(0xFFDCE4DF);
const _mint = Color(0xFFCAFCE5);
const _orangeContainer = Color(0xFFFFDCBC);

enum _SyncStatus { synced, offline, waiting }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  _SyncStatus _syncStatus = _SyncStatus.synced;
  bool _showSyncBanner = true;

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
    return Scaffold(
      backgroundColor: _cream,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_syncStatus != _SyncStatus.synced &&
                          _showSyncBanner) ...[
                        _buildSyncBanner(),
                        const SizedBox(height: 16),
                      ],
                      _buildPerformanceCard(),
                      const SizedBox(height: 16),
                      _buildNewSaleButton(),
                      const SizedBox(height: 16),
                      _buildQuickActions(),
                      const SizedBox(height: 16),
                      _buildInventoryAlerts(),
                      const SizedBox(height: 16),
                      _buildCreditCard(),
                      const SizedBox(height: 16),
                      _buildRecentSales(),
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

  Widget _buildHeader() {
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
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good morning, Dawit',
                  style: TextStyle(
                    color: _mint,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Abebe Mini Market',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tuesday, 22 December 2026',
                  style: TextStyle(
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

  Widget _buildPerformanceCard() {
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
          Row(
            children: [
              Expanded(
                child: _metricColumn(
                  label: 'Total Sales',
                  value: 'ETB 8,450.00',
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
                  value: 'ETB 1,275.00',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.15)),
          const SizedBox(height: 16),
          const Row(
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
                '24',
                style: TextStyle(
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

  Widget _buildInventoryAlerts() {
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
                subtitle: '5 products',
                count: '5',
              ),
              const Divider(height: 1, color: _outline),
              _alertRow(
                icon: Icons.event_busy_outlined,
                title: 'Expiring Soon',
                subtitle: '3 products',
                count: '3',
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

  Widget _buildCreditCard() {
    return _card(
      color: const Color(0xFFF2F1EB),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(child: _SectionHeading('Outstanding Credit')),
              SizedBox(width: 8),
              Text(
                '8 customers',
                style: TextStyle(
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
              const Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ETB 12,750.00',
                    style: TextStyle(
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

  Widget _buildRecentSales() {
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
          child: Column(
            children: [
              _saleRow(
                customer: 'Walk-in Customer',
                details: '10:42 AM · Dawit',
                amount: 'ETB 850.00',
                paymentType: 'Cash',
                pending: _syncStatus != _SyncStatus.synced,
              ),
              const Divider(height: 1, color: _outline),
              _saleRow(
                customer: 'Abebe',
                details: '10:18 AM · Selam',
                amount: 'ETB 1,250.00',
                paymentType: 'Credit',
              ),
              const Divider(height: 1, color: _outline),
              _saleRow(
                customer: 'Walk-in Customer',
                details: '9:56 AM · Dawit',
                amount: 'ETB 420.00',
                paymentType: 'Cash',
              ),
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

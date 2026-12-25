import 'package:material_ui/material_ui.dart';

enum AppDestination {
  home(label: 'Home', icon: Icons.home_filled),
  sell(label: 'Sell', icon: Icons.shopping_cart_outlined),
  products(label: 'Products', icon: Icons.inventory_2_outlined),
  credit(label: 'Credit', icon: Icons.account_balance_wallet_outlined),
  reports(label: 'Reports', icon: Icons.bar_chart);

  const AppDestination({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({
    required this.selectedDestination,
    required this.onDestinationSelected,
    super.key,
  });

  final AppDestination selectedDestination;
  final ValueChanged<AppDestination> onDestinationSelected;

  static const _forest = Color(0xFF0B3D2E);
  static const _cream = Color(0xFFFBF9F3);
  static const _mutedInk = Color(0xFF414944);
  static const _mint = Color(0xFFCAFCE5);
  static const _outline = Color(0xFFDCE4DF);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _cream,
        border: Border(top: BorderSide(color: _outline)),
        boxShadow: [
          BoxShadow(
            color: Color(0x140B3D2E),
            offset: Offset(0, -4),
            blurRadius: 18,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              for (final destination in AppDestination.values)
                Expanded(
                  child: _NavigationItem(
                    destination: destination,
                    selected: destination == selectedDestination,
                    onTap: () => onDestinationSelected(destination),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppBottomNavigationBar._forest
        : AppBottomNavigationBar._mutedInk;

    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppBottomNavigationBar._mint,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Icon(destination.icon, size: 20, color: color),
                )
              else
                Icon(destination.icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                destination.label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

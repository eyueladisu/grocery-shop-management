import 'package:material_ui/material_ui.dart';

class AppSyncStatusPill extends StatelessWidget {
  const AppSyncStatusPill({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.horizontalPadding = 8,
    this.verticalPadding = 6,
    this.iconGap = 4,
    this.fontSize = 12,
    this.iconSize = 15,
    this.borderOpacity = 0.2,
    super.key,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;
  final double horizontalPadding;
  final double verticalPadding;
  final double iconGap;
  final double fontSize;
  final double iconSize;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Synchronization status: $label',
      child: Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Colors.white.withValues(alpha: borderOpacity),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: iconSize, color: iconColor),
                SizedBox(width: iconGap),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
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

import 'package:material_ui/material_ui.dart';

const _offlineNoticeOrange = Color(0xFFFF9F1C);
const _offlineNoticeBackground = Color(0xFFFFDCBC);
const _offlineNoticeForeground = Color(0xFF2C1700);

class AppOfflineNotice extends StatelessWidget {
  const AppOfflineNotice({
    required this.message,
    this.icon = Icons.cloud_off,
    this.margin = EdgeInsets.zero,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.borderRadius = 24,
    this.fontSize = 12,
    this.fontWeight = FontWeight.w600,
    this.lineHeight,
    this.iconSize = 18,
    this.iconGap = 8,
    this.borderOpacity = 0.4,
    this.boxShadow,
    super.key,
  });

  final String message;
  final IconData icon;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double fontSize;
  final FontWeight fontWeight;
  final double? lineHeight;
  final double iconSize;
  final double iconGap;
  final double borderOpacity;
  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: _offlineNoticeBackground,
        border: Border.all(
          color: _offlineNoticeOrange.withValues(alpha: borderOpacity),
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: boxShadow,
      ),
      child: Row(
        children: [
          Icon(icon, color: _offlineNoticeForeground, size: iconSize),
          SizedBox(width: iconGap),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: _offlineNoticeForeground,
                fontSize: fontSize,
                fontWeight: fontWeight,
                height: lineHeight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

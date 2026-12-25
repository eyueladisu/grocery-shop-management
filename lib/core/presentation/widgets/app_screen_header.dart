import 'package:material_ui/material_ui.dart';

const _appHeaderForest = Color(0xFF0B3D2E);
const _appHeaderMint = Color(0xFFCAFCE5);

class AppScreenHeader extends StatelessWidget {
  const AppScreenHeader({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.bottomPadding = 20,
    this.subtitleGap = 3,
    this.subtitleFontSize = 12,
    this.subtitleFontWeight = FontWeight.normal,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final double bottomPadding;
  final double subtitleGap;
  final double subtitleFontSize;
  final FontWeight subtitleFontWeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _appHeaderForest,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 16,
        20,
        bottomPadding,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: subtitleGap),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _appHeaderMint,
                    fontSize: subtitleFontSize,
                    fontWeight: subtitleFontWeight,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

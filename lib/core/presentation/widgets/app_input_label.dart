import 'package:material_ui/material_ui.dart';

const _inputLabelInk = Color(0xFF1B1C19);

class AppInputLabel extends StatelessWidget {
  const AppInputLabel(
    this.text, {
    this.fontWeight = FontWeight.w600,
    super.key,
  });

  final String text;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: _inputLabelInk,
        fontSize: 13,
        fontWeight: fontWeight,
      ),
    );
  }
}

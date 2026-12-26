import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ohana/features/auth/data/auth_repository.dart';
import 'package:ohana/features/auth/presentation/screens/login_page.dart';

void main() {
  testWidgets('failed sign-in can return to offline selling', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                const Text('Offline selling is available'),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LoginPage(
                        onSignIn: (_, _) async {
                          throw const AuthException(
                            'Phone number or password is incorrect. Offline sales are still available.',
                          );
                        },
                      ),
                    ),
                  ),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '911223344');
    await tester.enterText(find.byType(TextFormField).last, 'wrong-password');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Phone number or password is incorrect. Offline sales are still available.',
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Continue offline'));
    await tester.tap(find.text('Continue offline'));
    await tester.pumpAndSettle();
    expect(find.text('Offline selling is available'), findsOneWidget);
  });
}

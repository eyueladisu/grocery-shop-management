import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/navigation/app_navigation.dart';
import 'package:ohana/data/local/app_database.dart';
import 'package:ohana/features/auth/data/auth_repository.dart';
import 'package:ohana/features/auth/presentation/screens/login_page.dart';
import 'package:ohana/features/credit/presentation/screens/credit_screen.dart';
import 'package:ohana/features/home/presentation/screens/home_page.dart';
import 'package:ohana/features/home/presentation/screens/developer_info_screen.dart';
import 'package:ohana/features/products/presentation/screens/products_screen.dart';
import 'package:ohana/features/reports/presentation/screens/reports_screen.dart';
import 'package:ohana/features/sales/presentation/screens/sell_screen.dart';
import 'package:flutter/services.dart';

const _emerald = Color(0xFF12A876);
const _cream = Color(0xFFFBF9F3);

final appDatabase = AppDatabase();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = appDatabase;
  await database.seedDemoDataIfEmpty();
  runApp(MyApp(database: database));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.database, this.authRepository});

  final AppDatabase? database;
  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) {
    final localDatabase = database ?? appDatabase;
    return MaterialApp(
      title: 'Ohana',
      debugShowCheckedModeBanner: false,
      initialRoute: AppNavigation.homeRoute,
      routes: {
        AppNavigation.homeRoute: (_) => HomePage(database: localDatabase),
        AppNavigation.loginRoute: (_) {
          final repository =
              authRepository ?? AuthRepository(database: localDatabase);
          return LoginPage(
            onSignIn: (phone, password) async {
              await repository.signIn(phone: phone, password: password);
            },
          );
        },
        AppNavigation.developerInfoRoute: (_) => const DeveloperInfoScreen(),
        AppNavigation.sellRoute: (_) => SellScreen(database: localDatabase),
        AppNavigation.productsRoute: (context) {
          final arguments = ModalRoute.of(context)?.settings.arguments;
          final options = arguments is Map<String, Object?>
              ? arguments
              : const <String, Object?>{};
          final initialStatus = options['status'];
          return ProductsScreen(
            database: localDatabase,
            initialStatus: initialStatus is String ? initialStatus : 'All',
            openAddForm: options['addForm'] == true,
          );
        },
        AppNavigation.creditRoute: (_) => CreditScreen(database: localDatabase),
        AppNavigation.reportsRoute: (context) => ReportsScreen(
          database: localDatabase,
          showAllSales:
              ModalRoute.of(context)?.settings.arguments == 'allSales',
        ),
      },
      builder: (context, child) {
        // Change this number to resize the whole app.
        // Smaller number = smaller design. 1.0 = no shrinking.
        const appScale = 0.85;
        final media = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: FittedBox(
            child: SizedBox(
              width: media.size.width / appScale,
              height: media.size.height / appScale,
              child: MediaQuery(
                data: media.copyWith(
                  size: media.size / appScale,
                  padding: media.padding / appScale,
                  viewPadding: media.viewPadding / appScale,
                  viewInsets: media.viewInsets / appScale,
                  textScaler: const TextScaler.linear(0.95),
                ),
                child: child!,
              ),
            ),
          ),
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Poppins',
        colorScheme: ColorScheme.fromSeed(seedColor: _emerald),
        scaffoldBackgroundColor: _cream,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        iconTheme: const IconThemeData(size: 20),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 26),
          displayMedium: TextStyle(fontSize: 24),
          displaySmall: TextStyle(fontSize: 22),
          headlineLarge: TextStyle(fontSize: 20),
          headlineMedium: TextStyle(fontSize: 18),
          headlineSmall: TextStyle(fontSize: 16),
          titleLarge: TextStyle(fontSize: 16),
          titleMedium: TextStyle(fontSize: 14),
          titleSmall: TextStyle(fontSize: 13),
          bodyLarge: TextStyle(fontSize: 14),
          bodyMedium: TextStyle(fontSize: 13),
          bodySmall: TextStyle(fontSize: 12),
          labelLarge: TextStyle(fontSize: 12),
          labelMedium: TextStyle(fontSize: 11.5),
          labelSmall: TextStyle(fontSize: 11),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 60,
          iconTheme: const WidgetStatePropertyAll(IconThemeData(size: 20)),
          labelTextStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 10.5),
          ),
        ),
        chipTheme: const ChipThemeData(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          labelStyle: TextStyle(fontSize: 11.5),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          hintStyle: const TextStyle(fontSize: 12.5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE7E6DF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _emerald, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(style: _compactButtonStyle),
        elevatedButtonTheme: ElevatedButtonThemeData(style: _compactButtonStyle),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: _compactButtonStyle,
        ),
        listTileTheme: const ListTileThemeData(
          dense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          titleTextStyle: TextStyle(fontSize: 13.5),
          subtitleTextStyle: TextStyle(fontSize: 11.5),
        ),
      ),
    );
  }
}

final ButtonStyle _compactButtonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: 14, vertical: 8),
  ),
  textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12.5)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
);

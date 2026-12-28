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
           builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(0.87),
          ),
          child: child!,
        ),
      ),
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Poppins',
        colorScheme: ColorScheme.fromSeed(seedColor: _emerald),
        scaffoldBackgroundColor: _cream,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE7E6DF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _emerald, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:ohana/core/presentation/widgets/app_bottom_navigation_bar.dart';

class AppNavigation {
  const AppNavigation._();

  static const homeRoute = '/';
  static const loginRoute = '/login';
  static const sellRoute = '/sell';
  static const productsRoute = '/products';
  static const creditRoute = '/credit';
  static const reportsRoute = '/reports';
  static const developerInfoRoute = '/developer';

  static void goTo(BuildContext context, AppDestination destination) {
    final targetRoute = switch (destination) {
      AppDestination.home => homeRoute,
      AppDestination.sell => sellRoute,
      AppDestination.products => productsRoute,
      AppDestination.credit => creditRoute,
      AppDestination.reports => reportsRoute,
    };

    if (ModalRoute.of(context)?.settings.name == targetRoute) return;

    if (targetRoute == homeRoute) {
      Navigator.of(context)
          .popUntil((route) => route.settings.name == homeRoute);
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil(
      targetRoute,
      (route) => route.settings.name == homeRoute,
    );
  }
}

import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Build-time application target flavor selected by the entrypoint file:
/// - `lib/main.dart` -> [AppFlavor.all]
/// - `lib/main_user.dart` -> [AppFlavor.customer]
/// - `lib/main_vendor.dart` -> [AppFlavor.vendor]
/// - `lib/main_admin.dart` -> [AppFlavor.admin]
enum AppFlavor { all, customer, vendor, admin }

abstract final class AppFlavorConfig {
  static AppFlavor current = AppFlavor.all;

  static String get appTitle => switch (current) {
    AppFlavor.customer => AppConstants.appName,
    AppFlavor.vendor => AppConstants.vendorPortalName,
    AppFlavor.admin => AppConstants.adminPortalName,
    AppFlavor.all => AppConstants.appName,
  };

  static UserRole get defaultRole => switch (current) {
    AppFlavor.customer => UserRole.customer,
    AppFlavor.vendor => UserRole.hotelVendor,
    AppFlavor.admin => UserRole.superAdmin,
    AppFlavor.all => UserRole.customer,
  };

  static bool get lockRoleToFlavor => current != AppFlavor.all;
}

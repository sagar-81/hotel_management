/// Application-wide non-secret constants.
///
/// Change [appName] here once to rebrand the entire application UI across
/// Customer, Hotel Vendor, Waiter, Kitchen Staff, and Admin portals.
abstract final class AppConstants {
  static const String appName = 'DineEase';
  static const String vendorPortalName = '$appName Vendor';
  static const String adminPortalName = '$appName Admin';
  static const String partnerFallbackName = '$appName Partner';
  static const String appTagline = 'Multi-Hotel & Restaurant Management';

  // Network timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 15);

  // Responsive breakpoints (logical pixels)
  static const double mobileMaxWidth = 600;
  static const double tabletMaxWidth = 1024;
  static const double maxContentWidth = 1200;
  static const double authFormMaxWidth = 440;

  // Non-sensitive storage keys
  static const String accessTokenKey = 'hotelflow_access_token';
  static const String refreshTokenKey = 'hotelflow_refresh_token';
  static const String userSessionKey = 'hotelflow_user_session';
}

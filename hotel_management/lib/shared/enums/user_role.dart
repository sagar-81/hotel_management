/// Roles supported by the HotelFlow application.
///
/// Note: Frontend role checks are strictly for UI routing/presentation.
/// Backend authorization must always enforce role permissions server-side.
enum UserRole {
  customer('customer', 'Customer'),
  hotelVendor('hotel_vendor', 'Hotel Vendor'),
  superAdmin('super_admin', 'Super Admin');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  static UserRole fromValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    return switch (normalized) {
      'ADMIN' || 'SUPER_ADMIN' => UserRole.superAdmin,
      'HOTEL_VENDOR' => UserRole.hotelVendor,
      _ => UserRole.values.firstWhere(
        (role) => role.value == raw,
        orElse: () => UserRole.customer,
      ),
    };
  }
}

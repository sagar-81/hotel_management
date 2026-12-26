import 'package:equatable/equatable.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Authenticated user domain entity.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.phone,
    this.hotelId,
    this.hotelName,
    this.isPrimaryOwner = true,
    this.permissions,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
  final String? phone;
  final String? hotelId;
  final String? hotelName;
  final bool isPrimaryOwner;
  final Map<String, Map<String, bool>>? permissions;

  bool hasPermission(String moduleKey, String action) {
    if (role != UserRole.hotelVendor || isPrimaryOwner || permissions == null) {
      return true;
    }
    return permissions![moduleKey]?[action] == true;
  }

  bool canView(String moduleKey) => hasPermission(moduleKey, 'view');
  bool canAdd(String moduleKey) => hasPermission(moduleKey, 'add');
  bool canEdit(String moduleKey) => hasPermission(moduleKey, 'edit');
  bool canDelete(String moduleKey) => hasPermission(moduleKey, 'delete');

  @override
  List<Object?> get props => [
    id,
    fullName,
    email,
    role,
    phone,
    hotelId,
    hotelName,
    isPrimaryOwner,
    permissions,
  ];
}

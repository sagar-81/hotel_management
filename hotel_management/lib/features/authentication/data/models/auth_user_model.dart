import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Data-layer model for [AuthUser] supporting JSON serialization for
/// REST API integration and local session metadata storage.
class AuthUserModel extends AuthUser {
  const AuthUserModel({
    required super.id,
    required super.fullName,
    required super.email,
    required super.role,
    super.phone,
    super.hotelId,
    super.hotelName,
    super.isPrimaryOwner = true,
    super.permissions,
  });

  factory AuthUserModel.fromEntity(AuthUser user) {
    return AuthUserModel(
      id: user.id,
      fullName: user.fullName,
      email: user.email,
      role: user.role,
      phone: user.phone,
      hotelId: user.hotelId,
      hotelName: user.hotelName,
      isPrimaryOwner: user.isPrimaryOwner,
      permissions: user.permissions,
    );
  }

  static Map<String, Map<String, bool>>? _parsePermissions(dynamic raw) {
    if (raw is! Map) return null;
    final result = <String, Map<String, bool>>{};
    for (final entry in raw.entries) {
      final modKey = entry.key.toString();
      if (entry.value is Map) {
        final actions = <String, bool>{};
        for (final act in (entry.value as Map).entries) {
          actions[act.key.toString()] = act.value == true;
        }
        result[modKey] = actions;
      }
    }
    return result;
  }

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    return AuthUserModel(
      id: json['id'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
      role: UserRole.fromValue(json['role'] as String?),
      phone: json['phone'] as String?,
      hotelId: json['hotelId'] as String?,
      hotelName: json['hotelName'] as String?,
      isPrimaryOwner: json['isPrimaryOwner'] != false,
      permissions: _parsePermissions(json['permissions']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'email': email,
      'role': role.value,
      if (phone != null) 'phone': phone,
      if (hotelId != null) 'hotelId': hotelId,
      if (hotelName != null) 'hotelName': hotelName,
      'isPrimaryOwner': isPrimaryOwner,
      if (permissions != null) 'permissions': permissions,
    };
  }
}

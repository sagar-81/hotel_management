import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Data-layer model for [AuthUser] supporting JSON serialization for
/// future Node.js REST API integration and local session metadata storage.
class AuthUserModel extends AuthUser {
  const AuthUserModel({
    required super.id,
    required super.fullName,
    required super.email,
    required super.role,
    super.phone,
    super.hotelId,
    super.hotelName,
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
    );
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
    };
  }
}

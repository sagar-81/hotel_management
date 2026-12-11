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
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
  final String? phone;
  final String? hotelId;
  final String? hotelName;

  @override
  List<Object?> get props => [
    id,
    fullName,
    email,
    role,
    phone,
    hotelId,
    hotelName,
  ];
}

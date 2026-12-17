import 'package:equatable/equatable.dart';

class KitchenStaffMember extends Equatable {
  const KitchenStaffMember({
    required this.id,
    required this.name,
    required this.phone,
    this.roleLabel = 'Kitchen Staff',
    this.isActive = true,
    this.loginEmail,
    this.hasLoginAccess = false,
  });

  final String id;
  final String name;
  final String phone;
  final String roleLabel;
  final bool isActive;
  final String? loginEmail;
  final bool hasLoginAccess;

  factory KitchenStaffMember.fromJson(Map<String, dynamic> json) {
    final email = json['loginEmail']?.toString().trim();
    return KitchenStaffMember(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      roleLabel: json['roleLabel']?.toString() ?? 'Kitchen Staff',
      isActive: json['isActive'] != false,
      loginEmail: (email != null && email.isNotEmpty) ? email : null,
      hasLoginAccess:
          json['hasLoginAccess'] == true || (email != null && email.isNotEmpty),
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    phone,
    roleLabel,
    isActive,
    loginEmail,
    hasLoginAccess,
  ];
}

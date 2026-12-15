import 'package:equatable/equatable.dart';

class KitchenStaffMember extends Equatable {
  const KitchenStaffMember({
    required this.id,
    required this.name,
    required this.phone,
    this.roleLabel = 'Kitchen Staff',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String phone;
  final String roleLabel;
  final bool isActive;

  factory KitchenStaffMember.fromJson(Map<String, dynamic> json) {
    return KitchenStaffMember(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      roleLabel: json['roleLabel']?.toString() ?? 'Kitchen Staff',
      isActive: json['isActive'] != false,
    );
  }

  @override
  List<Object?> get props => [id, name, phone, roleLabel, isActive];
}

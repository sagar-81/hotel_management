import 'package:hotel_management/core/utils/media_url.dart';

class WaiterMember {
  const WaiterMember({
    required this.id,
    required this.name,
    required this.phone,
    this.photoUrl,
    this.isActive = true,
    this.loginEmail,
    this.hasLoginAccess = false,
  });

  final String id;
  final String name;
  final String phone;
  final String? photoUrl;
  final bool isActive;
  final String? loginEmail;
  final bool hasLoginAccess;

  String get resolvedPhotoUrl => resolveMediaUrl(photoUrl);

  factory WaiterMember.fromJson(Map<String, dynamic> json) {
    final rawPhoto = json['photoUrl']?.toString().trim();
    final email = json['loginEmail']?.toString().trim();
    return WaiterMember(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Waiter',
      phone: json['phone']?.toString() ?? '',
      photoUrl: (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
      isActive: json['isActive'] != false,
      loginEmail: (email != null && email.isNotEmpty) ? email : null,
      hasLoginAccess:
          json['hasLoginAccess'] == true || (email != null && email.isNotEmpty),
    );
  }
}

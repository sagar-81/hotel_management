import 'package:equatable/equatable.dart';

class PlatformContactInfo extends Equatable {
  const PlatformContactInfo({
    this.supportEmail,
    this.supportPhone,
    this.supportHours,
    this.whatsappNumber,
  });

  final String? supportEmail;
  final String? supportPhone;
  final String? supportHours;
  final String? whatsappNumber;

  factory PlatformContactInfo.fromJson(Map<String, dynamic> json) {
    return PlatformContactInfo(
      supportEmail: json['supportEmail'] as String?,
      supportPhone: json['supportPhone'] as String?,
      supportHours: json['supportHours'] as String?,
      whatsappNumber: json['whatsappNumber'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    supportEmail,
    supportPhone,
    supportHours,
    whatsappNumber,
  ];
}

class HotelContactInfo extends Equatable {
  const HotelContactInfo({
    required this.hotelId,
    required this.hotelName,
    required this.slug,
    this.contactEmail,
    this.contactPhone,
    this.address,
    this.city,
    this.country,
  });

  final String hotelId;
  final String hotelName;
  final String slug;
  final String? contactEmail;
  final String? contactPhone;
  final String? address;
  final String? city;
  final String? country;

  factory HotelContactInfo.fromJson(Map<String, dynamic> json) {
    return HotelContactInfo(
      hotelId: (json['hotelId'] as String?) ?? '',
      hotelName: (json['hotelName'] as String?) ?? '',
      slug: (json['slug'] as String?) ?? '',
      contactEmail: json['contactEmail'] as String?,
      contactPhone: json['contactPhone'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      country: json['country'] as String?,
    );
  }

  @override
  List<Object?> get props => [hotelId, hotelName, contactEmail, contactPhone];
}

class HotelPoliciesInfo extends Equatable {
  const HotelPoliciesInfo({
    required this.hotelId,
    this.termsAndConditions,
    this.privacyPolicy,
  });

  final String hotelId;
  final String? termsAndConditions;
  final String? privacyPolicy;

  factory HotelPoliciesInfo.fromJson(Map<String, dynamic> json) {
    return HotelPoliciesInfo(
      hotelId: (json['hotelId'] as String?) ?? '',
      termsAndConditions: json['termsAndConditions'] as String?,
      privacyPolicy: json['privacyPolicy'] as String?,
    );
  }

  @override
  List<Object?> get props => [hotelId, termsAndConditions, privacyPolicy];
}

class HotelFaqItem extends Equatable {
  const HotelFaqItem({
    required this.id,
    required this.question,
    required this.answer,
    this.isActive = true,
  });

  final String id;
  final String question;
  final String answer;
  final bool isActive;

  factory HotelFaqItem.fromJson(Map<String, dynamic> json) {
    return HotelFaqItem(
      id: (json['id'] as String?) ?? '',
      question: (json['question'] as String?) ?? '',
      answer: (json['answer'] as String?) ?? '',
      isActive: (json['isActive'] as bool?) ?? true,
    );
  }

  @override
  List<Object?> get props => [id, question, answer, isActive];
}

class CustomerFeedbackItem extends Equatable {
  const CustomerFeedbackItem({
    required this.id,
    required this.category,
    required this.message,
    this.rating,
    this.vendorReply,
    required this.createdAt,
  });

  final String id;
  final String category;
  final String message;
  final int? rating;
  final String? vendorReply;
  final String createdAt;

  factory CustomerFeedbackItem.fromJson(Map<String, dynamic> json) {
    return CustomerFeedbackItem(
      id: (json['id'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'OTHER',
      message: (json['message'] as String?) ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      vendorReply: json['vendorReply'] as String?,
      createdAt: (json['createdAt'] as String?) ?? '',
    );
  }

  @override
  List<Object?> get props => [id, category, rating, message, vendorReply];
}

class ChatTicketItem extends Equatable {
  const ChatTicketItem({
    required this.id,
    required this.hotelId,
    required this.subject,
    required this.channelType,
    required this.status,
    required this.lastMessageAt,
    this.hotelName,
  });

  final String id;
  final String hotelId;
  final String subject;
  final String channelType;
  final String status;
  final String lastMessageAt;
  final String? hotelName;

  factory ChatTicketItem.fromJson(Map<String, dynamic> json) {
    final hotel = json['hotel'] as Map<String, dynamic>?;
    return ChatTicketItem(
      id: (json['id'] as String?) ?? '',
      hotelId: (json['hotelId'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      channelType: (json['channelType'] as String?) ?? 'CUSTOMER_HOTEL',
      status: (json['status'] as String?) ?? 'OPEN',
      lastMessageAt: (json['lastMessageAt'] as String?) ?? '',
      hotelName: hotel?['name'] as String?,
    );
  }

  @override
  List<Object?> get props => [id, hotelId, subject, status, lastMessageAt];
}

class ChatMessageItem extends Equatable {
  const ChatMessageItem({
    required this.id,
    required this.ticketId,
    required this.senderRole,
    required this.messageType,
    this.message,
    this.mediaUrl,
    this.stickerCode,
    required this.deliveryStatus,
    this.deliveredAt,
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String ticketId;
  final String senderRole;
  final String messageType;
  final String? message;
  final String? mediaUrl;
  final String? stickerCode;
  final String deliveryStatus;
  final String? deliveredAt;
  final String? readAt;
  final String createdAt;

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    return ChatMessageItem(
      id: (json['id'] as String?) ?? '',
      ticketId: (json['ticketId'] as String?) ?? '',
      senderRole: (json['senderRole'] as String?) ?? 'CUSTOMER',
      messageType: (json['messageType'] as String?) ?? 'TEXT',
      message: json['message'] as String?,
      mediaUrl: json['mediaUrl'] as String?,
      stickerCode: json['stickerCode'] as String?,
      deliveryStatus: (json['deliveryStatus'] as String?) ?? 'SENT',
      deliveredAt: json['deliveredAt'] as String?,
      readAt: json['readAt'] as String?,
      createdAt: (json['createdAt'] as String?) ?? '',
    );
  }

  @override
  List<Object?> get props => [
    id,
    ticketId,
    senderRole,
    messageType,
    message,
    deliveryStatus,
    readAt,
  ];
}

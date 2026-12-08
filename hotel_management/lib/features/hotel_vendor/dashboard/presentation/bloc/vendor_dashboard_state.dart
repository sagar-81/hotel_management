import 'package:equatable/equatable.dart';

class VendorDashboardSummary extends Equatable {
  const VendorDashboardSummary({
    required this.totalOrders,
    required this.todaysSalesFormatted,
    required this.pendingOrders,
    required this.completedOrders,
  });

  final int totalOrders;
  final String todaysSalesFormatted;
  final int pendingOrders;
  final int completedOrders;

  @override
  List<Object?> get props => [
    totalOrders,
    todaysSalesFormatted,
    pendingOrders,
    completedOrders,
  ];
}

enum VendorDashboardStatus { initial, loading, loaded, error }

class VendorDashboardState extends Equatable {
  const VendorDashboardState({
    this.status = VendorDashboardStatus.initial,
    this.summary,
    this.errorMessage,
  });

  final VendorDashboardStatus status;
  final VendorDashboardSummary? summary;
  final String? errorMessage;

  VendorDashboardState copyWith({
    VendorDashboardStatus? status,
    VendorDashboardSummary? summary,
    String? errorMessage,
  }) {
    return VendorDashboardState(
      status: status ?? this.status,
      summary: summary ?? this.summary,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, summary, errorMessage];
}

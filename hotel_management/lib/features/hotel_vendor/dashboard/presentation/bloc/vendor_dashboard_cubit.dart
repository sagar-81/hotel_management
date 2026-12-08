import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_state.dart';

/// Manages Hotel Vendor dashboard overview metrics.
///
/// Uses mock summary data until the Node.js + PostgreSQL backend is connected.
class VendorDashboardCubit extends Cubit<VendorDashboardState> {
  VendorDashboardCubit() : super(const VendorDashboardState());

  Future<void> loadDashboard() async {
    emit(state.copyWith(status: VendorDashboardStatus.loading));

    await Future<void>.delayed(const Duration(milliseconds: 150));

    emit(
      state.copyWith(
        status: VendorDashboardStatus.loaded,
        summary: const VendorDashboardSummary(
          totalOrders: 148,
          todaysSalesFormatted: '\$3,420.50',
          pendingOrders: 12,
          completedOrders: 136,
        ),
      ),
    );
  }
}

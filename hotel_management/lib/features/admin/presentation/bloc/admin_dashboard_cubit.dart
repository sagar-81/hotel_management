import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';

class AdminDashboardState extends Equatable {
  const AdminDashboardState({
    this.isLoading = false,
    this.errorMessage,
    this.selectedRange = 'last_30_days',
    this.summary,
    this.hotels = const [],
    this.plans = const [],
    this.auditLogs = const [],
  });

  final bool isLoading;
  final String? errorMessage;
  final String selectedRange;
  final AdminDashboardSummary? summary;
  final List<AdminHotelItem> hotels;
  final List<SubscriptionPlanItem> plans;
  final List<AuditLogItem> auditLogs;

  AdminDashboardState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? selectedRange,
    AdminDashboardSummary? summary,
    List<AdminHotelItem>? hotels,
    List<SubscriptionPlanItem>? plans,
    List<AuditLogItem>? auditLogs,
  }) {
    return AdminDashboardState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      selectedRange: selectedRange ?? this.selectedRange,
      summary: summary ?? this.summary,
      hotels: hotels ?? this.hotels,
      plans: plans ?? this.plans,
      auditLogs: auditLogs ?? this.auditLogs,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    errorMessage,
    selectedRange,
    summary,
    hotels,
    plans,
    auditLogs,
  ];
}

class AdminDashboardCubit extends Cubit<AdminDashboardState> {
  AdminDashboardCubit(this._remoteDataSource)
    : super(const AdminDashboardState());

  final AdminRemoteDataSource _remoteDataSource;

  Future<void> loadDashboard({String? range}) async {
    final targetRange = range ?? state.selectedRange;
    emit(
      state.copyWith(
        isLoading: true,
        clearError: true,
        selectedRange: targetRange,
      ),
    );
    try {
      final summary = await _remoteDataSource.fetchDashboard(range: targetRange);
      emit(state.copyWith(isLoading: false, summary: summary));
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }

  Future<void> loadHotels({String? search}) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final hotels = await _remoteDataSource.fetchHotels(search: search);
      emit(state.copyWith(isLoading: false, hotels: hotels));
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }

  Future<bool> registerHotel(Map<String, dynamic> payload) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.createHotel(payload);
      await loadHotels();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<bool> updateHotel(String hotelId, Map<String, dynamic> payload) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.updateHotelSettings(hotelId, payload);
      await loadHotels();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<void> updateHotelStatus(String hotelId, String status) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.updateHotelStatus(hotelId, status);
      await loadHotels();
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }

  Future<bool> deleteHotel(String hotelId) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.deleteHotel(hotelId);
      await loadHotels();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchUsers({
    String? role,
    String? search,
  }) {
    return _remoteDataSource.fetchUsers(role: role, search: search);
  }

  Future<bool> deleteUser(String userId) async {
    try {
      await _remoteDataSource.deleteUser(userId);
      return true;
    } catch (error) {
      emit(state.copyWith(errorMessage: formatErrorMessage(error)));
      return false;
    }
  }

  Future<void> loadPlans() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final plans = await _remoteDataSource.fetchSubscriptionPlans();
      emit(state.copyWith(isLoading: false, plans: plans));
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }

  Future<bool> createPlan(Map<String, dynamic> payload) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.createSubscriptionPlan(payload);
      await loadPlans();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<bool> updatePlan(String planId, Map<String, dynamic> payload) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.updateSubscriptionPlan(planId, payload);
      await loadPlans();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<bool> deletePlan(String planId) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await _remoteDataSource.deleteSubscriptionPlan(planId);
      await loadPlans();
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
      return false;
    }
  }

  Future<void> loadAuditLogs() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final logs = await _remoteDataSource.fetchAuditLogs();
      emit(state.copyWith(isLoading: false, auditLogs: logs));
    } catch (error) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: formatErrorMessage(error),
        ),
      );
    }
  }
}

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/data/models/kitchen_staff_member.dart';

class VendorKitchenStaffState extends Equatable {
  const VendorKitchenStaffState({
    this.isLoading = true,
    this.submitting = false,
    this.error,
    this.staff = const [],
    this.snackMessage,
    this.snackIsError = false,
    this.snackId = 0,
  });

  final bool isLoading;
  final bool submitting;
  final String? error;
  final List<KitchenStaffMember> staff;
  final String? snackMessage;
  final bool snackIsError;
  final int snackId;

  VendorKitchenStaffState copyWith({
    bool? isLoading,
    bool? submitting,
    String? error,
    bool clearError = false,
    List<KitchenStaffMember>? staff,
    String? snackMessage,
    bool? snackIsError,
    int? snackId,
  }) {
    return VendorKitchenStaffState(
      isLoading: isLoading ?? this.isLoading,
      submitting: submitting ?? this.submitting,
      error: clearError ? null : (error ?? this.error),
      staff: staff ?? this.staff,
      snackMessage: snackMessage,
      snackIsError: snackIsError ?? false,
      snackId: snackId ?? this.snackId,
    );
  }

  @override
  List<Object?> get props => [isLoading, submitting, error, staff, snackId];
}

class VendorKitchenStaffCubit extends Cubit<VendorKitchenStaffState> {
  VendorKitchenStaffCubit({required ApiClient api})
    : _api = api,
      super(const VendorKitchenStaffState());

  final ApiClient _api;

  void _notify(String message, {bool isError = false}) {
    emit(
      state.copyWith(
        snackMessage: message,
        snackIsError: isError,
        snackId: state.snackId + 1,
      ),
    );
  }

  Future<void> loadStaff() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorKitchenStaff,
      );
      final rawList = res.data?['data'] as List<dynamic>? ?? const [];
      final list = rawList
          .map((e) => KitchenStaffMember.fromJson(e as Map<String, dynamic>))
          .toList();
      emit(state.copyWith(isLoading: false, staff: list));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: formatErrorMessage(e)));
    }
  }

  Future<bool> addStaff({
    required String name,
    required String phone,
    String roleLabel = 'Kitchen Staff',
    String? loginEmail,
    String? loginPassword,
  }) async {
    emit(state.copyWith(submitting: true));
    try {
      final res = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.vendorKitchenStaff,
        data: {
          'name': name,
          'phone': phone,
          'roleLabel': roleLabel,
          if (loginEmail != null && loginEmail.isNotEmpty)
            'loginEmail': loginEmail,
          if (loginPassword != null && loginPassword.isNotEmpty)
            'loginPassword': loginPassword,
        },
      );
      final created = KitchenStaffMember.fromJson(
        res.data?['data'] as Map<String, dynamic>? ?? {},
      );
      emit(
        state.copyWith(
          submitting: false,
          staff: [...state.staff, created],
        ),
      );
      _notify('${created.name} added to Kitchen Staff');
      return true;
    } catch (e) {
      emit(state.copyWith(submitting: false));
      _notify(formatErrorMessage(e), isError: true);
      return false;
    }
  }

  Future<bool> updateStaff({
    required String id,
    required String name,
    required String phone,
    String roleLabel = 'Kitchen Staff',
    String? loginEmail,
    String? loginPassword,
  }) async {
    emit(state.copyWith(submitting: true));
    try {
      final res = await _api.put<Map<String, dynamic>>(
        '${ApiEndpoints.vendorKitchenStaff}/$id',
        data: {
          'name': name,
          'phone': phone,
          'roleLabel': roleLabel,
          if (loginEmail != null && loginEmail.isNotEmpty)
            'loginEmail': loginEmail,
          if (loginPassword != null && loginPassword.isNotEmpty)
            'loginPassword': loginPassword,
        },
      );
      final updated = KitchenStaffMember.fromJson(
        res.data?['data'] as Map<String, dynamic>? ?? {},
      );
      final next = state.staff.map((s) => s.id == id ? updated : s).toList();
      emit(state.copyWith(submitting: false, staff: next));
      _notify('${updated.name} updated');
      return true;
    } catch (e) {
      emit(state.copyWith(submitting: false));
      _notify(formatErrorMessage(e), isError: true);
      return false;
    }
  }

  Future<void> deleteStaff(KitchenStaffMember member) async {
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorKitchenStaff}/${member.id}',
      );
      final next = state.staff.where((s) => s.id != member.id).toList();
      emit(state.copyWith(staff: next));
      _notify('${member.name} removed');
    } catch (e) {
      _notify(formatErrorMessage(e), isError: true);
    }
  }
}

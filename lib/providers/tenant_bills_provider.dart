import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/providers/auth_provider.dart';

class TenantBillsState {
  final List<Bill> bills;
  final bool isLoading;
  final String? error;

  const TenantBillsState({
    this.bills = const [],
    this.isLoading = false,
    this.error,
  });

  TenantBillsState copyWith({
    List<Bill>? bills,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return TenantBillsState(
      bills: bills ?? this.bills,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final tenantBillsProvider =
    StateNotifierProvider<TenantBillsNotifier, TenantBillsState>((ref) {
  return TenantBillsNotifier(ref.watch(apiServiceProvider));
});

class TenantBillsNotifier extends StateNotifier<TenantBillsState> {
  final dynamic _api;

  TenantBillsNotifier(this._api) : super(const TenantBillsState());

  Future<void> loadBills() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.get<dynamic>('/api/tenants/me/bills');
      final data = response.data as List<dynamic>;
      final bills =
          data.map((e) => Bill.fromJson(e as Map<String, dynamic>)).toList();
      state = state.copyWith(isLoading: false, bills: bills);
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
    }
  }

  String _extractError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data.containsKey('detail')) {
      return data['detail'].toString();
    }
    return 'An error occurred. Please try again.';
  }
}

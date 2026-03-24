import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/providers/auth_provider.dart';

class BillsState {
  final List<Bill> bills;
  final bool isLoading;
  final String? error;
  final String? generateSummary;
  final String activeFilter; // 'ALL', 'UNPAID', 'PENDING_PAYMENT', 'PAID'

  const BillsState({
    this.bills = const [],
    this.isLoading = false,
    this.error,
    this.generateSummary,
    this.activeFilter = 'ALL',
  });

  BillsState copyWith({
    List<Bill>? bills,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? generateSummary,
    bool clearSummary = false,
    String? activeFilter,
  }) {
    return BillsState(
      bills: bills ?? this.bills,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      generateSummary:
          clearSummary ? null : (generateSummary ?? this.generateSummary),
      activeFilter: activeFilter ?? this.activeFilter,
    );
  }
}

final billsProvider =
    StateNotifierProvider<BillsNotifier, BillsState>((ref) {
  return BillsNotifier(ref.watch(apiServiceProvider));
});

class BillsNotifier extends StateNotifier<BillsState> {
  final dynamic _api;

  BillsNotifier(this._api) : super(const BillsState());

  Future<void> loadBills(String billingMonth, {String filter = 'ALL'}) async {
    state = state.copyWith(isLoading: true, clearError: true, activeFilter: filter);
    try {
      final queryParams = <String, String>{'billing_month': billingMonth};
      if (filter != 'ALL') {
        queryParams['status'] = filter;
      }
      final response = await _api.get<dynamic>(
        '/api/bills',
        queryParameters: queryParams,
      );
      final data = response.data as List<dynamic>;
      final bills =
          data.map((e) => Bill.fromJson(e as Map<String, dynamic>)).toList();
      state = state.copyWith(isLoading: false, bills: bills, activeFilter: filter);
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
    }
  }

  Future<String?> confirmPayment(String billId, String billingMonth) async {
    try {
      await _api.post<dynamic>('/api/bills/$billId/confirm-payment');
      // Reload bills with current filter
      await loadBills(billingMonth, filter: state.activeFilter);
      return null;
    } on DioException catch (e) {
      return _extractError(e);
    }
  }

  Future<String?> generateBills(String billingMonth) async {
    state = state.copyWith(isLoading: true, clearError: true, clearSummary: true);
    try {
      final response = await _api.post<dynamic>(
        '/api/bills/generate',
        data: {'billing_month': billingMonth},
      );
      final data = response.data as Map<String, dynamic>;
      final generated = data['generated'] as int;
      final skippedNoReadings = data['skipped_no_readings'] as int;
      final skippedAlreadyExists = data['skipped_already_exists'] as int;
      final billsData = data['bills'] as List<dynamic>;
      final bills = billsData
          .map((e) => Bill.fromJson(e as Map<String, dynamic>))
          .toList();

      final summary =
          'Generated: $generated | Skipped (no readings): $skippedNoReadings | Already exists: $skippedAlreadyExists';

      state = state.copyWith(
        isLoading: false,
        bills: bills,
        generateSummary: summary,
      );
      return null;
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
      return _extractError(e);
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

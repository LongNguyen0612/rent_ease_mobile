import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rent_room/models/auth_state.dart';
import 'package:rent_room/services/api_service.dart';

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

final authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(apiServiceProvider));
});

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiService _api;

  AuthNotifier(this._api) : super(const AuthState());

  Future<void> checkPhone(String phoneNumber) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/auth/check-phone',
        data: {'phone_number': phoneNumber},
      );
      final data = response.data;
      if (data == null) {
        state = state.copyWith(isLoading: false, error: 'Invalid response from server');
        return;
      }
      final exists = data['exists'] as bool? ?? false;
      final registered = data['registered'] as bool? ?? false;
      if (exists && registered) {
        state = state.copyWith(
          isLoading: false,
          phase: AuthPhase.login,
          phoneNumber: phoneNumber,
        );
      } else if (exists && !registered) {
        state = state.copyWith(
          isLoading: false,
          phase: AuthPhase.registerPassword,
          phoneNumber: phoneNumber,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Phone number not found. Contact your landlord.',
        );
      }
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
    }
  }

  Future<bool> login(String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/auth/login',
        data: {
          'phone_number': state.phoneNumber,
          'password': password,
        },
      );
      final data = response.data;
      if (data == null) {
        state = state.copyWith(isLoading: false, error: 'Invalid response from server');
        return false;
      }
      final token = data['access_token'] as String;
      await _api.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = data['refresh_token'] as String?;
      if (refreshToken != null) {
        await prefs.setString('refresh_token', refreshToken);
      }
      final role = data['role'] as String? ?? 'tenant';
      await prefs.setString('user_role', role);
      final userName = data['user_name'] as String? ?? '';
      await prefs.setString('user_name', userName);
      state = state.copyWith(isLoading: false);
      return true;
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
      return false;
    }
  }

  Future<bool> register(String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/auth/register',
        data: {
          'phone_number': state.phoneNumber,
          'password': password,
        },
      );
      final data = response.data;
      if (data == null) {
        state = state.copyWith(isLoading: false, error: 'Invalid response from server');
        return false;
      }
      final token = data['access_token'] as String;
      await _api.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = data['refresh_token'] as String?;
      if (refreshToken != null) {
        await prefs.setString('refresh_token', refreshToken);
      }
      final role = data['role'] as String? ?? 'tenant';
      await prefs.setString('user_role', role);
      final userName = data['user_name'] as String? ?? '';
      await prefs.setString('user_name', userName);
      state = state.copyWith(isLoading: false);
      return true;
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
      return false;
    }
  }

  Future<void> logout() async {
    await _api.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('refresh_token');
    await prefs.remove('user_role');
    await prefs.remove('user_name');
    state = const AuthState();
  }

  void backToPhone() {
    state = const AuthState();
  }

  String _extractError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data.containsKey('detail')) {
      return data['detail'].toString();
    }
    return 'An error occurred. Please try again.';
  }
}

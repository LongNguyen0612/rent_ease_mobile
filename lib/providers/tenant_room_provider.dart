import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/room.dart';
import 'package:rent_room/providers/auth_provider.dart';

class TenantRoomState {
  final Room? room;
  final bool isLoading;
  final String? error;

  const TenantRoomState({
    this.room,
    this.isLoading = false,
    this.error,
  });

  TenantRoomState copyWith({
    Room? room,
    bool? isLoading,
    String? error,
    bool clearRoom = false,
    bool clearError = false,
  }) {
    return TenantRoomState(
      room: clearRoom ? null : (room ?? this.room),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final tenantRoomProvider =
    StateNotifierProvider<TenantRoomNotifier, TenantRoomState>((ref) {
  return TenantRoomNotifier(ref.watch(apiServiceProvider));
});

class TenantRoomNotifier extends StateNotifier<TenantRoomState> {
  final dynamic _api;

  TenantRoomNotifier(this._api) : super(const TenantRoomState());

  Future<void> loadRoom() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.get<dynamic>('/api/tenants/me/room');
      final data = response.data;
      if (data == null || (data is String && data.isEmpty)) {
        state = state.copyWith(isLoading: false, clearRoom: true);
      } else {
        final room = Room.fromJson(data as Map<String, dynamic>);
        state = state.copyWith(isLoading: false, room: room);
      }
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

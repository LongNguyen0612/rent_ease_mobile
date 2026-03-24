import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/room.dart';
import 'package:rent_room/providers/auth_provider.dart';

class RoomsState {
  final List<Room> rooms;
  final bool isLoading;
  final String? error;

  const RoomsState({
    this.rooms = const [],
    this.isLoading = false,
    this.error,
  });

  RoomsState copyWith({
    List<Room>? rooms,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return RoomsState(
      rooms: rooms ?? this.rooms,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final roomsProvider =
    StateNotifierProvider<RoomsNotifier, RoomsState>((ref) {
  return RoomsNotifier(ref.watch(apiServiceProvider));
});

class RoomsNotifier extends StateNotifier<RoomsState> {
  final dynamic _api;

  RoomsNotifier(this._api) : super(const RoomsState());

  Future<void> loadRooms() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await _api.get<dynamic>('/api/rooms');
      final data = response.data as List<dynamic>;
      final rooms = data
          .map((e) => Room.fromJson(e as Map<String, dynamic>))
          .toList();
      state = state.copyWith(isLoading: false, rooms: rooms);
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: _extractError(e));
    }
  }

  Future<void> createRoom({
    required String roomNumber,
    required double roomPrice,
    String? checkinDate,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      final data = <String, dynamic>{
        'room_number': roomNumber,
        'room_price': roomPrice,
      };
      if (checkinDate != null) data['checkin_date'] = checkinDate;
      await _api.post<dynamic>('/api/rooms', data: data);
      await loadRooms();
    } on DioException catch (e) {
      state = state.copyWith(error: _extractError(e));
    }
  }

  Future<String?> assignTenant({
    required String roomId,
    required String tenantPhone,
    String tenantName = '',
  }) async {
    try {
      await _api.post<dynamic>(
        '/api/rooms/$roomId/assign',
        data: {
          'tenant_phone_number': tenantPhone,
          'tenant_name': tenantName,
        },
      );
      await loadRooms();
      return null;
    } on DioException catch (e) {
      return _extractError(e);
    }
  }

  Future<String?> unassignTenant({
    required String roomId,
    required String tenantPhone,
  }) async {
    try {
      await _api.post<dynamic>(
        '/api/rooms/$roomId/unassign',
        data: {'tenant_phone_number': tenantPhone},
      );
      await loadRooms();
      return null;
    } on DioException catch (e) {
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

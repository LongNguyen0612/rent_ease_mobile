enum AuthPhase { phone, login, registerPassword }

class AuthState {
  final AuthPhase phase;
  final bool isLoading;
  final String? error;
  final String phoneNumber;

  const AuthState({
    this.phase = AuthPhase.phone,
    this.isLoading = false,
    this.error,
    this.phoneNumber = '',
  });

  AuthState copyWith({
    AuthPhase? phase,
    bool? isLoading,
    String? error,
    String? phoneNumber,
    bool clearError = false,
  }) {
    return AuthState(
      phase: phase ?? this.phase,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }
}

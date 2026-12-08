import 'dart:async';

import 'package:arena_core/arena_core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AppUser? user;
  final bool isSubmitting;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    bool clearUser = false,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, user, isSubmitting, errorMessage];
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState()) {
    _authSub = _authRepository.authStateChanges().listen(
      (user) {
        if (isClosed) return;
        if (user == null) {
          emit(
            state.copyWith(
              status: AuthStatus.unauthenticated,
              clearUser: true,
              isSubmitting: false,
            ),
          );
        } else {
          emit(
            state.copyWith(
              status: AuthStatus.authenticated,
              user: user,
              isSubmitting: false,
              clearError: true,
            ),
          );
        }
      },
      onError: (Object err) {
        if (isClosed) return;
        emit(
          state.copyWith(
            status: AuthStatus.unauthenticated,
            clearUser: true,
            isSubmitting: false,
            errorMessage: err.toString(),
          ),
        );
      },
    );
  }

  final AuthRepository _authRepository;
  StreamSubscription<AppUser?>? _authSub;

  void clearError() {
    if (state.errorMessage != null) {
      emit(state.copyWith(clearError: true));
    }
  }

  Future<AppUser?> ensureCurrentUser() async {
    if (state.user != null) return state.user;
    try {
      final user = await _authRepository.getCurrentAppUser();
      if (!isClosed && user != null) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
          ),
        );
      }
      return user;
    } catch (_) {
      return state.user;
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final user = await _authRepository.login(
        email: email,
        password: password,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
            isSubmitting: false,
            clearError: true,
          ),
        );
      }
      return true;
    } on AuthFailureException catch (e) {
      if (!isClosed) {
        emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
      }
      return false;
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: 'Sign-in failed: $e',
          ),
        );
      }
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true));
    try {
      final user = await _authRepository.register(
        name: name,
        email: email,
        password: password,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            status: AuthStatus.authenticated,
            user: user,
            isSubmitting: false,
            clearError: true,
          ),
        );
      }
      return true;
    } on AuthFailureException catch (e) {
      if (!isClosed) {
        emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
      }
      return false;
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: 'Registration failed: $e',
          ),
        );
      }
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _authRepository.logout();
      if (!isClosed) {
        emit(
          const AuthState(
            status: AuthStatus.unauthenticated,
          ),
        );
      }
    } on AuthFailureException catch (e) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: e.message));
      }
    }
  }

  @override
  Future<void> close() async {
    await _authSub?.cancel();
    return super.close();
  }
}

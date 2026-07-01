import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/painting.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'music_provider.dart';
import 'playlist_provider.dart';
import 'export_provider.dart';
import 'player_provider.dart';
import 'tournament_provider.dart';

final authServiceProvider = Provider((ref) => AuthService());

class AuthState {
  final User? user;
  final bool isLoading;
  final String? error;

  final bool hasSeenOnboarding;

  AuthState({this.user, this.isLoading = false, this.error, this.hasSeenOnboarding = false});

  AuthState copyWith({User? user, bool? isLoading, String? error, bool? hasSeenOnboarding}) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      hasSeenOnboarding: hasSeenOnboarding ?? this.hasSeenOnboarding,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;
  final Ref _ref;
  
  AuthNotifier(this._authService, this._ref) : super(AuthState()) {
    checkAuthStatus();
  }

  Future<void> checkUserOnboardingStatus(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeen = prefs.getBool('hasSeenOnboarding_$userId') ?? false;
    state = state.copyWith(hasSeenOnboarding: hasSeen);
  }

  Future<void> completeOnboarding() async {
    final user = state.user;
    if (user != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasSeenOnboarding_${user.id}', true);
      state = state.copyWith(hasSeenOnboarding: true);
    }
  }

  Future<void> checkAuthStatus() async {
    final isLoggedIn = await _authService.isLoggedIn();
    if (!isLoggedIn) return;
    await fetchProfile();
    // If the profile fetch failed (e.g. token expired and refresh also failed),
    // user will be null — clear stored tokens so the app starts clean at login.
    if (state.user == null) {
      await _authService.clearTokens();
    }
  }

  Future<bool> login(String email, String password) async {
    print('Attempting login for: $email');
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.login(email, password);
      print('Login success result from service: $success');
      if (success) {
        await fetchProfile();
        if (state.user != null) {
          print('Login and Profile fetch successful');
          _ref.invalidate(musicLibraryProvider);
          _ref.invalidate(leaderboardProvider);
          return true;
        } else {
          print('Login succeeded but user profile is null');
        }
      }
      if (state.error == null) {
        state = state.copyWith(isLoading: false, error: 'Login failed: Could not retrieve user profile');
      }
    } catch (e) {
      print('AuthNotifier login exception: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<void> startSocialLogin(String provider, {VoidCallback? onSuccess}) async {
    print('Starting social login for: $provider');
    state = state.copyWith(isLoading: true, error: null);
    
    await _authService.startSocialLogin(
      provider,
      onSuccess: () async {
        print('Social login polling success, fetching profile...');
        await fetchProfile();
        if (state.user != null) {
          _ref.invalidate(musicLibraryProvider);
          _ref.invalidate(leaderboardProvider);
          if (onSuccess != null) onSuccess();
        } else {
          state = state.copyWith(isLoading: false, error: 'Login succeeded but user profile is null');
        }
      },
      onError: (err) {
        print('Social login error: $err');
        state = state.copyWith(isLoading: false, error: err.toString());
      },
    );
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
    String? firstName,
    String? lastName,
  }) async {
    print('Attempting registration for: $username ($email)');
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.register(
        username: username,
        email: email,
        password: password,
        firstName: firstName,
        lastName: lastName,
      );
      print('Registration success: $success');
      state = state.copyWith(isLoading: false);
      return success;
    } catch (e) {
      print('AuthNotifier registration exception: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<bool> verifyRegistrationOtp(String email, String otp) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.verifyRegistrationOtp(email, otp);
      if (success) {
        await fetchProfile();
        _ref.invalidate(musicLibraryProvider);
        _ref.invalidate(leaderboardProvider);
      } else {
        state = state.copyWith(error: "OTP verification failed");
      }
      state = state.copyWith(isLoading: false);
      return success;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<bool> forgotPassword(String email) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _authService.forgotPassword(email);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<bool> verifyForgotPasswordOtp(String email, String otp) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.verifyForgotPasswordOtp(email, otp);
      state = state.copyWith(isLoading: false);
      return success;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<bool> resetPassword(String email, String otp, String newPassword) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.resetPassword(email, otp, newPassword);
      state = state.copyWith(isLoading: false);
      return success;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<void> fetchProfile() async {
    try {
      print('AuthNotifier: Fetching profile...');
      final user = await _authService.getProfile();
      print('AuthNotifier: Profile fetched: ${user?.email}');
      
      if (user != null) {
          // Initialize state with user but keep loading/error from previous state if needed, 
          // though usually fetchProfile implies we want to show the user now.
          // We must momentarily update the user in state so we can potentially use it, 
          // but we also need to set the onboarding status BEFORE we consider the fetch 'complete' 
          // to avoid flickering redirects.
          
          // Let's get the status first
          final prefs = await SharedPreferences.getInstance();
          final hasSeen = prefs.getBool('hasSeenOnboarding_${user.id}') ?? false;
          print('AuthNotifier: User ${user.id} hasSeenOnboarding: $hasSeen');
          
          state = state.copyWith(
            user: user, 
            isLoading: false,
            hasSeenOnboarding: hasSeen
          );
      } else {
        print('AuthNotifier: User is null after fetchProfile');
        state = state.copyWith(isLoading: false, error: "User not found");
      }
    } catch (e) {
      print('AuthNotifier: fetchProfile error: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> updateProfile(dynamic data) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final success = await _authService.updateProfile(data);
      if (success) {
        // Clear image cache explicitly to force refresh
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        
        await fetchProfile(); // Refresh user data locally
        return true;
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
    return false;
  }

  Future<void> logout() async {
    try {
      // 1. Stop any currently playing music
      await _ref.read(playerProvider.notifier).stop();

      // 2. Call backend logout
      await _authService.logout();
      
      // 3. Invalidate all user-specific data providers
      _ref.invalidate(musicLibraryProvider);
      _ref.invalidate(favoritesProvider);
      _ref.invalidate(leaderboardProvider);
      _ref.invalidate(playlistsProvider);
      _ref.invalidate(exportStatsProvider);
      _ref.invalidate(exportHistoryProvider);
      _ref.invalidate(platformJobsProvider);
      _ref.invalidate(tournamentProvider);
      
    } catch (e) {
      print("Logout error: $e");
    } finally {
      // 4. Reset auth state
      state = AuthState();
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authServiceProvider), ref);
});

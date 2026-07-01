import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../screens/login_screen.dart';
import '../screens/create_account_screen.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/tournament_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/import_music_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/welcome_screen.dart';
import '../screens/exports_screen.dart';
import '../screens/search_screen.dart';
import '../screens/main_container.dart';
import '../screens/feedback_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/playlists_screen.dart';
import '../screens/create_playlist_screen.dart';
import '../screens/playlist_detail_screen.dart';
import '../screens/leaderboard_screen.dart';
import '../screens/collaborate_screen.dart';
import '../screens/player_screen.dart';
import '../screens/dual_comparison_screen.dart';

import '../screens/settings_privacy_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/otp_verification_screen.dart';
import '../screens/reset_password_screen.dart';
import '../screens/help_center_screen.dart';
import '../screens/privacy_policy_screen.dart';
import '../screens/terms_of_service_screen.dart';
import '../screens/notifications_screen.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  RouterNotifier(this._ref) {
    _ref.listen(authProvider, (previous, next) {
      if (previous?.user != next.user || previous?.hasSeenOnboarding != next.hasSeenOnboarding) {
        notifyListeners();
      }
    });
  }
}

final routerNotifierProvider = Provider((ref) => RouterNotifier(ref));

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.read(routerNotifierProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoggedIn = authState.user != null;
      final hasSeenOnboarding = authState.hasSeenOnboarding;
      
      final isPublicRoute = state.matchedLocation == '/login' || 
                          state.matchedLocation == '/register' ||
                          state.matchedLocation == '/welcome' ||
                          state.matchedLocation == '/forgot-password' ||
                          state.matchedLocation.startsWith('/otp-verification') ||
                          state.matchedLocation == '/reset-password';

      debugPrint('Router: location=${state.matchedLocation}, isLoggedIn=$isLoggedIn, hasSeenOnboarding=$hasSeenOnboarding');

      // 1. If not logged in
      if (!isLoggedIn) {
        // Allow access to public routes
        if (isPublicRoute) {
          debugPrint('Router: Allowing public route: ${state.matchedLocation}');
          return null;
        }
        // Redirect everything else (including root /) to /welcome
        debugPrint('Router: Redirecting from ${state.matchedLocation} to /welcome (Not logged in)');
        return '/welcome';
      }

      // 2. If logged in
      if (isLoggedIn) {
        // If user hasn't seen onboarding yet
        if (!hasSeenOnboarding) {
          // If not already at /onboarding, go there
          if (state.matchedLocation != '/onboarding') {
            return '/onboarding';
          }
          return null; // Stay at /onboarding
        }

        // If user HAS seen onboarding
        // Prevent access to public routes and onboarding
        if (isPublicRoute || state.matchedLocation == '/onboarding' || state.matchedLocation == '/') {
          return '/home';
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SizedBox(), // Root redirects
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const CreateAccountScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/otp-verification',
        builder: (context, state) {
          final extra = state.extra as Map<String, String>? ?? {};
          return OtpVerificationScreen(
            email: extra['email'] ?? '',
            purpose: extra['purpose'] ?? 'registration',
          );
        },
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) {
          final extra = state.extra as Map<String, String>? ?? {};
          return ResetPasswordScreen(
            email: extra['email'] ?? '',
            otp: extra['otp'] ?? '',
          );
        },
      ),
      ShellRoute(
        builder: (context, state, child) => MainContainer(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/library',
            builder: (context, state) => const LibraryScreen(),
          ),
          GoRoute(
            path: '/search',
            builder: (context, state) => const SearchScreen(),
          ),
          GoRoute(
            path: '/tournaments',
            builder: (context, state) => const TournamentScreen(),
          ),
          GoRoute(
            path: '/exports',
            builder: (context, state) => const ExportsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/feedback',
            builder: (context, state) => const FeedbackScreen(),
          ),
          GoRoute(
            path: '/edit-profile',
            builder: (context, state) => const EditProfileScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsPrivacyScreen(),
          ),
          GoRoute(
            path: '/help-center',
            builder: (context, state) => const HelpCenterScreen(),
          ),
          GoRoute(
            path: '/privacy-policy',
            builder: (context, state) => const PrivacyPolicyScreen(),
          ),
          GoRoute(
            path: '/terms-of-service',
            builder: (context, state) => const TermsOfServiceScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),

          GoRoute(
            path: '/playlists',
            builder: (context, state) => const PlaylistsScreen(),
          ),
          GoRoute(
            path: '/create-playlist',
            builder: (context, state) => const CreatePlaylistScreen(),
          ),
          GoRoute(
            path: '/playlist/:id',
            builder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return PlaylistDetailScreen(playlistId: id);
            },
          ),
          GoRoute(
            path: '/leaderboard',
            builder: (context, state) => const LeaderboardScreen(),
          ),
          GoRoute(
            path: '/collaborate',
            builder: (context, state) => const CollaborateScreen(),
          ),

        ],
      ),
      GoRoute(
        path: '/import',
        builder: (context, state) => const ImportMusicScreen(),
      ),
      GoRoute(
        path: '/player',
        builder: (context, state) => const PlayerScreen(),
      ),
      GoRoute(
        path: '/dual-comparison',
        builder: (context, state) {
          final songId = state.uri.queryParameters['songId'];
          return const DualComparisonScreen();
        },
      ),
    ],
  );
});

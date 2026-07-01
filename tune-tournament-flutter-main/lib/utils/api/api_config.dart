import 'dart:io';
import 'package:flutter/foundation.dart';

class ApiConfig {
  static String get baseUrl {
    return 'https://tune-tournament-django-owr0.onrender.com';
  }
  
  static const Map<String, String> headers = {
    'ngrok-skip-browser-warning': 'true',
  };

  static Map<String, String>? getHeaders(String url) {
    if (url.contains('ngrok') || url.contains(baseUrl)) {
      return headers;
    }
    return null;
  }

  // Auth
  static const String loginUrl = '/api/auth/login/';
  static const String registerUrl = '/api/auth/register/';
  static const String verifyRegistrationOtpUrl = '/api/auth/register/verify-otp/';
  static const String forgotPasswordUrl = '/api/auth/forgot-password/';
  static const String verifyForgotPasswordOtpUrl = '/api/auth/forgot-password/verify-otp/';
  static const String resetPasswordUrl = '/api/auth/reset-password/';
  static const String profileUrl = '/api/auth/profile/';
  static const String logoutUrl = '/api/auth/logout/';
  static const String refreshTokenUrl = '/api/auth/login/refresh/';
  static const String socialLoginUrl = '/api/auth/social-login/';
  static const String socialAuthSuccessUrl = '/api/auth/social-login/success/';
  static const String socialAuthPollUrl = '/api/auth/social-login/poll/';
  static const String deleteAccountUrl = '/api/auth/account/delete/';

  // Music
  static const String musicLibraryUrl = '/api/music/library/';
  static const String musicImportUrl = '/api/music/import/';
  static const String musicImportStatusUrl = '/api/music/import/status/';
  static String musicPlaybackUrl(String action) => '/api/music/playback/$action/';

  // Tournaments
  static const String tournamentMatchupUrl = '/api/tournaments/matchup/';
  static const String tournamentRecordUrl = '/api/tournaments/record/';

  // Exports
  static const String exportStatsUrl = '/api/exports/stats/';
  static const String exportSongsUrl = '/api/exports/songs/';
  static const String exportPlatformUrl = '/api/exports/platform/';
  static const String exportHistoryUrl = '/api/exports/history/';
  static const String exportPlatformJobsUrl = '/api/exports/platform/jobs/';
  static String exportAlternativesUrl(int id) => '/api/exports/songs/$id/alternatives/';
  
  // Integrations
  static const String integrationPlaylistsUrl = '/api/integrations/playlists/';
  static const String integrationSongsUrl = '/api/integrations/songs/';
  static const String integrationSearchUrl = '/api/integrations/search/';
  static const String spotifyAuthUrl = '/api/integrations/spotify/auth/';
  static const String appleMusicTokenUrl = '/api/integrations/apple/token/';
  static const String appleAuthPageUrl = '/api/integrations/apple/auth/';
  static const String integrationListUrl = '/api/integrations/list/';
  static const String integrationDisconnectUrl = '/api/integrations/disconnect/';
}

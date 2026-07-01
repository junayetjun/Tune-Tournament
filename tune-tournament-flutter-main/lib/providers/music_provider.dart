import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/song.dart';
import '../services/music_service.dart';
import '../providers/player_provider.dart';

final musicServiceProvider = Provider((ref) => MusicService());

/// Global import progress. Non-null while an import is active.
/// Shape: {status: 'importing'|'done'|'error'|'idle', imported: int, total: int, message: String}
final importProgressProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

final musicLibraryProvider = FutureProvider.family<List<Song>, String?>((ref, query) async {
  final musicService = ref.watch(musicServiceProvider);
  final songs = await musicService.getLibrary(query: query);
  ref.keepAlive(); // Keep library in memory
  return songs;
});

final favoritesProvider = FutureProvider<List<Song>>((ref) async {
  final musicService = ref.watch(musicServiceProvider);
  final songs = await musicService.getFavorites();
  ref.keepAlive();
  return songs;
});

final leaderboardProvider = FutureProvider.family<List<Song>, String>((ref, params) async {
  final parts = params.split('|');
  final scope = parts[0];
  final sortBy = parts.length > 1 ? parts[1] : 'play_count';
  final musicService = ref.watch(musicServiceProvider);
  final songs = await musicService.getLeaderboard(scope: scope, sortBy: sortBy);
  ref.keepAlive();
  return songs;
});

class MusicNotifier extends StateNotifier<AsyncValue<void>> {
  final MusicService _musicService;
  final Ref _ref;

  MusicNotifier(this._musicService, this._ref) : super(const AsyncValue.data(null));

  Future<int?> importMusic({required String platform, String? playlistId, List<String>? externalIds}) async {
    state = const AsyncValue.loading();
    try {
      final count = await _musicService.importMusic(
        platform: platform,
        playlistId: playlistId,
        externalIds: externalIds,
      );
      if (count != null && count > 0) {
        _invalidateLibrary();
        _ref.invalidate(musicLibraryProvider(null));
        _ref.invalidate(leaderboardProvider('user|elo'));
        _ref.invalidate(leaderboardProvider);
      }
      state = const AsyncValue.data(null);
      return count;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getPlaylists(String platform) async {
    return _musicService.getPlaylists(platform);
  }

  Future<List<Map<String, dynamic>>> getPlatformSongs(String platform, {String? playlistId}) async {
    return _musicService.getPlatformSongs(platform, playlistId: playlistId);
  }

  Future<List<Map<String, dynamic>>> searchTracks(String platform, String query) async {
    return _musicService.searchTracks(platform, query);
  }

  Future<bool> deleteSong(int songId) async {
    state = const AsyncValue.loading();
    try {
      final playerState = _ref.read(playerProvider);
      if (playerState.currentSong?.id == songId) {
        await _ref.read(playerProvider.notifier).stop();
      }
      
      final success = await _musicService.deleteSong(songId);
      if (success) _invalidateLibrary();
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> deleteSongs(List<int> songIds) async {
    state = const AsyncValue.loading();
    try {
      final playerState = _ref.read(playerProvider);
      if (playerState.currentSong != null && songIds.contains(playerState.currentSong!.id)) {
        await _ref.read(playerProvider.notifier).stop();
      }
      
      final success = await _musicService.deleteSongs(songIds);
      if (success) _invalidateLibrary();
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> createPlaylist(String name, List<int> songIds) async {
    return _musicService.createPlaylist(name, songIds);
  }

  void _invalidateLibrary() {
    _ref.invalidate(musicLibraryProvider);
    _ref.invalidate(leaderboardProvider);
    _ref.invalidate(favoritesProvider); // Also refresh favorites
  }

  Future<bool> toggleFavorite(int songId) async {
    final success = await _musicService.toggleFavorite(songId);
    if (success) {
      _ref.invalidate(favoritesProvider);
    }
    return success;
  }

  Future<bool> submitReview(int songId, int rating, String? feedback) async {
    final success = await _musicService.submitSongReview(
      songId,
      rating: rating,
      feedback: feedback,
    );
    if (success) {
      _invalidateLibrary(); // Refresh leaderboard and library
    }
    return success;
  }

  Future<bool> submitComparison(int song1Id, int song2Id, int winnerId) async {
    final success = await _musicService.submitComparison(song1Id, song2Id, winnerId);
    if (success) {
      _invalidateLibrary(); // Refresh leaderboard
    }
    return success;
  }

  Future<void> recordPlayback(int songId) async {
    try {
      await _musicService.playbackControl('play', songId: songId);
      // We don't necessarily need to invalidate the whole library for a single play
      // But we might want to refresh the leaderboard if we're currently on a "Most Played" view
      _ref.invalidate(leaderboardProvider);
    } catch (e) {
      print('Error recording playback: $e');
    }
  }

  Future<String?> getAuthUrl(String platform, {int? userId}) async {
    return _musicService.getAuthUrl(platform, userId: userId);
  }

  Future<Map<String, dynamic>?> getImportStatus() async {
    return _musicService.getImportStatus();
  }

  Future<bool> sendAppleToken(String token) async {
    return _musicService.sendAppleToken(token);
  }

  Future<bool> disconnectPlatform(String platform) async {
    state = const AsyncValue.loading();
    try {
      final success = await _musicService.disconnectPlatform(platform);
      if (success) {
        _ref.invalidate(integrationsProvider);
        _invalidateLibrary();
      }
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final integrationsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final musicService = ref.watch(musicServiceProvider);
  return musicService.getIntegrations();
});

final musicActionProvider = StateNotifierProvider<MusicNotifier, AsyncValue<void>>((ref) {
  return MusicNotifier(ref.watch(musicServiceProvider), ref);
});
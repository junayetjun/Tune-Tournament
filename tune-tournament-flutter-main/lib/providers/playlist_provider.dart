import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/playlist.dart';
import '../services/playlist_service.dart';
import '../utils/api/dio_client.dart';

// Service Provider
final playlistServiceProvider = Provider<PlaylistService>((ref) {
  return PlaylistService(DioClient());
});

// Playlists State Provider
final playlistsProvider = FutureProvider<List<Playlist>>((ref) async {
  final service = ref.watch(playlistServiceProvider);
  return await service.getPlaylists();
});

// Playlist Detail Provider (Family)
final playlistDetailProvider = FutureProvider.family<Playlist?, int>((ref, id) async {
  final service = ref.watch(playlistServiceProvider);
  return await service.getPlaylist(id);
});

// Playlist Action Notifier
class PlaylistActionNotifier extends StateNotifier<AsyncValue<void>> {
  final PlaylistService _service;
  final Ref _ref;

  PlaylistActionNotifier(this._service, this._ref) : super(const AsyncValue.data(null));

  Future<bool> createPlaylist(String name, {String? description, List<int>? songIds}) async {
    state = const AsyncValue.loading();
    try {
      final result = await _service.createPlaylist(name, description: description, songIds: songIds);
      if (result != null) {
        // Refresh list
        _ref.invalidate(playlistsProvider);
        state = const AsyncValue.data(null);
        return true;
      } else {
        state = const AsyncValue.error('Failed to create playlist', StackTrace.empty);
        return false;
      }
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> addSongToPlaylist(int playlistId, int songId) async {
    final success = await _service.addSongToPlaylist(playlistId, songId);
    if (success) {
      _ref.invalidate(playlistDetailProvider(playlistId));
      _ref.invalidate(playlistsProvider); // Update counts
    }
    return success;
  }

  Future<bool> removeSongFromPlaylist(int playlistId, int songId) async {
    final success = await _service.removeSongFromPlaylist(playlistId, songId);
    if (success) {
      _ref.invalidate(playlistDetailProvider(playlistId));
      _ref.invalidate(playlistsProvider); 
    }
    return success;
  }

  Future<bool> deletePlaylist(int id) async {
    final success = await _service.deletePlaylist(id);
    if (success) {
      _ref.invalidate(playlistsProvider);
    }
    return success;
  }
}

final playlistActionProvider = StateNotifierProvider<PlaylistActionNotifier, AsyncValue<void>>((ref) {
  final service = ref.watch(playlistServiceProvider);
  return PlaylistActionNotifier(service, ref);
});

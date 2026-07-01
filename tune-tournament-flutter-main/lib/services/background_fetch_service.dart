import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';
import 'youtube_service.dart';

/// Service that automatically resolves YouTube IDs in the background
/// for songs in the user's library and favorites.
class BackgroundFetchService {
  final Ref _ref;
  bool _isProcessing = false;
  final Set<int> _processedIds = {};

  BackgroundFetchService(this._ref);

  void init() {
    debugPrint('[BackgroundFetch] Initializing...');
    
    // Watch the music library (unfiltered)
    _ref.listen<AsyncValue<List<Song>>>(musicLibraryProvider(null), (prev, next) {
      next.whenData((songs) {
        debugPrint('[BackgroundFetch] Library updated, starting prefetch for ${songs.length} songs');
        _startPrefetch(songs);
      });
    });
    
    // Also watch favorites for prioritized pre-fetching
    _ref.listen<AsyncValue<List<Song>>>(favoritesProvider, (prev, next) {
      next.whenData((songs) {
        debugPrint('[BackgroundFetch] Favorites updated, starting prefetch for ${songs.length} songs');
        _startPrefetch(songs);
      });
    });
  }

  Future<void> _startPrefetch(List<Song> songs) async {
    if (_isProcessing) {
      debugPrint('[BackgroundFetch] Already processing, skipping...');
      return;
    }
    _isProcessing = true;

    try {
      // Synchronize processed IDs: remove any stored IDs that are no longer in the active songs list
      final activeIds = songs.map((s) => s.id).toSet();
      _processedIds.retainAll(activeIds);

      // Prioritize songs that haven't been processed in this session
      // Note: resolveForSong will handle the persistent cache internally
      final toProcess = songs.where((s) => !_processedIds.contains(s.id)).toList();
      
      debugPrint('[BackgroundFetch] Resolving ${toProcess.length} new songs in background');

      for (final song in toProcess) {
        // Small stagger to avoid rate limits
        await Future.delayed(const Duration(milliseconds: 300));
        
        try {
          await YouTubeService.instance.resolveForSong(
            songDbId: song.id,
            title: song.title,
            artist: song.artist,
          );
          _processedIds.add(song.id);
        } catch (e) {
          debugPrint('[BackgroundFetch] Error resolving "${song.title}": $e');
        }
      }
      debugPrint('[BackgroundFetch] Prefetch cycle complete');
    } finally {
      _isProcessing = false;
    }
  }
}

final backgroundFetchProvider = Provider((ref) {
  final service = BackgroundFetchService(ref);
  service.init();
  return service;
});

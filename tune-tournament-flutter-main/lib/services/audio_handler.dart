import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';
import '../models/song.dart';
import '../utils/api/api_config.dart';
import 'youtube_service.dart';

/// Audio handler that backs the audio_service background service.
///
/// On mobile: resolves YouTube audio-only stream URLs via [YouTubeService]
///            and plays them through [AudioPlayer] (just_audio).
///
/// On web: [AudioPlayer] is still used as a fallback for songs that have
///         a direct preview/audio URL. Full YouTube playback on web is
///         handled by [WebYouTubeController] directly from [PlayerNotifier].
class MyAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer();

  List<Song> _playlist = [];
  // Tracks pre-fetched (resolved) indices so we don't fetch twice
  // Tracks pre-fetched (resolved) indices so we don't fetch twice
  final Set<int> _resolvedIndices = {};
  ConcatenatingAudioSource? _concatenating;

  static const _headers = {
    'User-Agent': 'Mozilla/5.0 (Linux; Android 11; Pixel 5) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Mobile Safari/537.36',
  };

  Future<void> Function(String action, dynamic value)? onNotificationAction;

  MyAudioHandler() {
    _initListeners();
  }

  void _initListeners() {
    // Sync current media item when the queue index advances
    _player.currentIndexStream.listen((index) {
      if (index != null &&
          queue.value.isNotEmpty &&
          index < queue.value.length) {
        final item = queue.value[index];
        if (mediaItem.value?.id != item.id) {
          mediaItem.add(item);
        }
      }
    });

    // Sync actual duration into the media item once the player knows it
    _player.durationStream.listen((duration) {
      final index = _player.currentIndex;
      if (index != null &&
          index < queue.value.length &&
          duration != null) {
        final current = queue.value[index];
        if (current.duration != duration) {
          final updated = current.copyWith(duration: duration);
          final newQueue = List<MediaItem>.from(queue.value);
          newQueue[index] = updated;
          queue.add(newQueue);
          mediaItem.add(updated);
        }
      }
    });

    _player.playbackEventStream.listen(_broadcastState, onError: (Object e, StackTrace st) {
      debugPrint('[AudioHandler] Playback error: $e');
    });
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Playlist management
  // ─────────────────────────────────────────────────────────────────────────

  /// Loads [songs] into just_audio.
  Future<void> setPlaylist(List<Song> songs, {int initialIndex = 0}) async {
    _playlist = List.from(songs);
    _resolvedIndices.clear();

    final mediaItems = songs.map(_convertToMediaItem).toList();
    queue.add(mediaItems);

    // Load preview/audio-file URLs so there is always something
    // to play for songs that have a direct URL (non-YouTube fallback).
    final sources = songs.map((song) {
      final url = _fallbackUrl(song);
      return AudioSource.uri(
        Uri.parse(url ?? 'about:blank'),
        tag: _convertToMediaItem(song),
        headers: _headers,
      );
    }).toList();

    _concatenating = ConcatenatingAudioSource(
      useLazyPreparation: true,
      children: sources,
    );

    try {
      await _player.setAudioSource(
        _concatenating!,
        initialIndex: initialIndex,
        preload: true,
      );
    } catch (e) {
      debugPrint('[AudioHandler] setAudioSource error: $e');
      rethrow;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────────────

  String? _fallbackUrl(Song song) {
    if (song.audioFile != null && song.audioFile!.isNotEmpty) {
      final f = song.audioFile!;
      if (f.startsWith('http')) return f;
      return '${ApiConfig.baseUrl}${f.startsWith('/') ? '' : '/'}$f';
    }
    return song.previewUrl;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BaseAudioHandler overrides
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Future<void> play() async {
    if (onNotificationAction != null) {
      await onNotificationAction!('play', null);
    } else {
      await _player.play();
    }
  }

  @override
  Future<void> pause() async {
    if (onNotificationAction != null) {
      await onNotificationAction!('pause', null);
    } else {
      await _player.pause();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (onNotificationAction != null) {
      await onNotificationAction!('seek', position);
    } else {
      await _player.seek(position);
    }
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    if (onNotificationAction != null) {
      await onNotificationAction!('next', null);
    } else {
      final next = (_player.currentIndex ?? 0) + 1;
      await _player.seekToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onNotificationAction != null) {
      await onNotificationAction!('previous', null);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= (_playlist.length)) return;
    await _player.seek(Duration.zero, index: index);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // State broadcasting
  // ─────────────────────────────────────────────────────────────────────────

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.stop,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    ));
  }

  /// Used by PlayerNotifier to forward external state (e.g. web YouTube player)
  /// into the audio_service notification system.
  void broadcastCustomState({
    required bool isPlaying,
    required Duration position,
    required Duration duration,
    required MediaItem? item,
  }) {
    if (item != null) mediaItem.add(item);
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (isPlaying) MediaControl.pause else MediaControl.play,
        MediaControl.stop,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: AudioProcessingState.ready,
      playing: isPlaying,
      updatePosition: position,
      bufferedPosition: position,
      speed: 1.0,
    ));
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────────────

  MediaItem _convertToMediaItem(Song song) {
    return MediaItem(
      id: song.id.toString(),
      album: song.album ?? 'Unknown Album',
      title: song.title,
      artist: song.artist,
      duration: song.durationMs != null
          ? Duration(milliseconds: song.durationMs!)
          : null,
      artUri:
          song.coverArtUrl != null ? Uri.parse(song.coverArtUrl!) : null,
      extras: {
        'sourcePlatform': song.sourcePlatform,
        'audioFile': song.audioFile,
        'previewUrl': song.previewUrl,
        'externalId': song.externalId,
      },
    );
  }

  MediaItem convertSongToMediaItem(Song song) => _convertToMediaItem(song);

  AudioPlayer get player => _player;
}

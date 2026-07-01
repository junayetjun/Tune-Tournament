import 'package:audio_service/audio_service.dart';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';
import '../models/song.dart';
import '../services/audio_handler.dart';
import '../services/youtube_service.dart';
import '../services/youtube_player_controller.dart';
import '../providers/music_provider.dart';

export 'package:just_audio/just_audio.dart' show LoopMode;

enum PlayerRepeatMode { off, one, all }

enum PlaylistContext { library, top10, favorites, playlist, search, all }

class PlayerState {
  final Song? currentSong;
  final bool isPlaying;
  final double progress; // 0.0 – 1.0
  final double bufferedProgress;
  final Duration? duration;

  Duration get position => duration != null
      ? Duration(milliseconds: (progress * duration!.inMilliseconds).round())
      : Duration.zero;

  final List<Song> playlist;
  final int currentIndex;
  final bool isShuffled;
  final PlayerRepeatMode repeatMode;
  final PlaylistContext context;
  final int? playlistId;
  final bool isLoading;
  final bool isBuffering;
  // Whether the YouTube player (IFrame/WebView) is actively playing
  final bool isYouTubePlaying;
  final String? error;

  PlayerState({
    this.currentSong,
    this.isPlaying = false,
    this.progress = 0.0,
    this.bufferedProgress = 0.0,
    this.duration,
    this.playlist = const [],
    this.currentIndex = 0,
    this.isShuffled = false,
    this.repeatMode = PlayerRepeatMode.off,
    this.context = PlaylistContext.all,
    this.playlistId,
    this.isLoading = false,
    this.isBuffering = false,
    this.isYouTubePlaying = false,
    this.error,
  });

  PlayerState copyWith({
    Song? currentSong,
    bool? isPlaying,
    double? progress,
    double? bufferedProgress,
    Duration? duration,
    List<Song>? playlist,
    int? currentIndex,
    bool? isShuffled,
    PlayerRepeatMode? repeatMode,
    PlaylistContext? context,
    int? playlistId,
    bool? isLoading,
    bool? isBuffering,
    bool? isYouTubePlaying,
    String? error,
  }) {
    return PlayerState(
      currentSong: currentSong ?? this.currentSong,
      isPlaying: isPlaying ?? this.isPlaying,
      progress: progress ?? this.progress,
      bufferedProgress: bufferedProgress ?? this.bufferedProgress,
      duration: duration ?? this.duration,
      playlist: playlist ?? this.playlist,
      currentIndex: currentIndex ?? this.currentIndex,
      isShuffled: isShuffled ?? this.isShuffled,
      repeatMode: repeatMode ?? this.repeatMode,
      context: context ?? this.context,
      playlistId: playlistId ?? this.playlistId,
      isLoading: isLoading ?? this.isLoading,
      isBuffering: isBuffering ?? this.isBuffering,
      isYouTubePlaying: isYouTubePlaying ?? this.isYouTubePlaying,
      error: error,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Audio service bootstrap
// ─────────────────────────────────────────────────────────────────────────────

late MyAudioHandler _globalAudioHandler;

Future<void> initAudioService() async {
  _globalAudioHandler = await AudioService.init(
    builder: () => MyAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.tune.tournament.channel.audio',
      androidNotificationChannelName: 'Music Playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  // Initialise the YouTube controller
  UniversalYouTubeController.instance.initialize();
}

// ─────────────────────────────────────────────────────────────────────────────
// PlayerNotifier
// ─────────────────────────────────────────────────────────────────────────────

class PlayerNotifier extends StateNotifier<PlayerState> {
  final MyAudioHandler _audioHandler = _globalAudioHandler;
  final Ref _ref;

  PlayerNotifier(this._ref) : super(PlayerState()) {
    _init();
  }

  bool _isToggling = false;
  bool _isSeeking = false;
  int _currentPlayId = 0;

  Timer? _progressTimer;
  StreamSubscription<YTPlayerState>? _ytStateSub;

  // ── Initialization ────────────────────────────────────────────────────────

  void _init() {
    // Listen to AudioHandler (mobile / preview fallback on web)
    _audioHandler.playbackState.listen((ps) {
      final isPlaying = ps.playing;
      final proc = ps.processingState;

      if (proc == AudioProcessingState.completed) {
        if (state.repeatMode == PlayerRepeatMode.off && !state.isYouTubePlaying) {
          state = state.copyWith(isPlaying: false, progress: 1.0);
        }
      } else if (!state.isYouTubePlaying) {
        final isLoading = proc == AudioProcessingState.loading;
        final isBuffering = proc == AudioProcessingState.buffering;
        if (state.isPlaying != isPlaying ||
            state.isLoading != isLoading ||
            state.isBuffering != isBuffering) {
          state = state.copyWith(
            isPlaying: isPlaying,
            isLoading: isLoading,
            isBuffering: isBuffering,
          );
        }
        final dur = state.duration;
        if (dur != null && dur.inMilliseconds > 0) {
          state = state.copyWith(
            bufferedProgress: (ps.bufferedPosition.inMilliseconds /
                    dur.inMilliseconds)
                .clamp(0, 1.0),
          );
        }
      }
    });

    _audioHandler.mediaItem.listen((item) {
      if (item == null || state.isYouTubePlaying) return;
      final dur = item.duration;
      if (dur != null && state.duration != dur) {
        state = state.copyWith(duration: dur);
      }
      final mediaId = item.id;
      if (state.currentSong?.id.toString() != mediaId) {
        final newIdx =
            state.playlist.indexWhere((s) => s.id.toString() == mediaId);
        if (newIdx != -1) {
          state = state.copyWith(
            currentSong: state.playlist[newIdx],
            currentIndex: newIdx,
            progress: 0.0,
          );
        }
      }
    });

    // Position from audio_service (mobile / non-YouTube-web)
    AudioService.position.listen((position) {
      final dur = state.duration;
      if (!_isSeeking &&
          !state.isYouTubePlaying &&
          dur != null &&
          dur.inMilliseconds > 0) {
        state = state.copyWith(
          progress: (position.inMilliseconds / dur.inMilliseconds)
              .clamp(0, 1.0),
        );
      }
    });

    // Listen for YouTube state changes (Web & Mobile)
    _ytStateSub = UniversalYouTubeController.instance.onStateChange.listen(_onYtState);
    
    // Progress polling timer (YouTube doesn't push position automatically)
    _progressTimer = Timer.periodic(
      const Duration(milliseconds: 300),
      (_) => _pollYtProgress(),
    );

    _audioHandler.onNotificationAction = _handleNotificationAction;
  }

  // ── YouTube state handling ───────────────────────────────────────────────

  void _onYtState(YTPlayerState ytState) {
    switch (ytState) {
      case YTPlayerState.playing:
        // Update duration now that the player knows it
        final durSecs = UniversalYouTubeController.instance.getDuration();
        final dur = durSecs > 0
            ? Duration(milliseconds: (durSecs * 1000).round())
            : state.duration;
        state = state.copyWith(
          isPlaying: true,
          isLoading: false,
          isBuffering: false,
          isYouTubePlaying: true,
          duration: dur,
        );
        _syncNotification();
        break;

      case YTPlayerState.paused:
        state = state.copyWith(isPlaying: false);
        _syncNotification();
        break;

      case YTPlayerState.buffering:
        state = state.copyWith(isBuffering: true);
        break;

      case YTPlayerState.ended:
        // Automatically advance to next song
        if (state.repeatMode == PlayerRepeatMode.one) {
          final vid = UniversalYouTubeController.instance;
          vid.seekTo(0);
          vid.resume();
        } else {
          playNext();
        }
        break;

      default:
        break;
    }
  }

  void _pollYtProgress() {
    if (!state.isYouTubePlaying || _isSeeking) return;
    final currentSec = UniversalYouTubeController.instance.getCurrentTime();
    final totalSec = UniversalYouTubeController.instance.getDuration();
    if (totalSec > 0) {
      final progress = (currentSec / totalSec).clamp(0.0, 1.0);
      final dur = Duration(milliseconds: (totalSec * 1000).round());
      if (state.duration != dur) {
        state = state.copyWith(duration: dur);
      }
      state = state.copyWith(progress: progress);
    }
  }

  void _syncNotification() {
    final song = state.currentSong;
    if (song == null || !state.isYouTubePlaying) return;
    final dur = state.duration ?? Duration(milliseconds: song.durationMs ?? 0);
    final pos = Duration(
        milliseconds: (state.progress * dur.inMilliseconds).round());
    _audioHandler.broadcastCustomState(
      isPlaying: state.isPlaying,
      position: pos,
      duration: dur,
      item: _audioHandler.convertSongToMediaItem(song),
    );
  }

  // ── Notification / remote control ────────────────────────────────────────

  Future<void> _handleNotificationAction(String action, dynamic value) async {
    switch (action) {
      case 'play':
      case 'pause':
        await togglePlay();
        break;
      case 'seek':
        if (value is Duration) {
          final dur = state.duration;
          if (dur != null && dur.inMilliseconds > 0) {
            await updateProgress(
                value.inMilliseconds / dur.inMilliseconds);
          }
        }
        break;
      case 'next':
        await playNext();
        break;
      case 'previous':
        await playPrevious();
        break;
    }
  }

  // ── Core playback ─────────────────────────────────────────────────────────

  Future<void> playSong(
    Song song, {
    List<Song>? playlist,
    PlaylistContext? context,
    int? playlistId,
  }) async {
    final int playId = ++_currentPlayId;

    try {
      // Stop any currently playing audio
      _audioHandler.player.pause();
      UniversalYouTubeController.instance.pause();

      if (playId != _currentPlayId) return;

      final bool isSamePlaylist = playlistId != null &&
          state.playlistId == playlistId &&
          state.playlist.length == (playlist?.length ?? 0);

      state = state.copyWith(
        currentSong: song,
        progress: 0.0,
        duration: null,
        error: null,
        isPlaying: true,
        isLoading: true,
        isYouTubePlaying: false,
      );

      List<Song> effectivePlaylist =
          playlist ?? (state.playlist.isNotEmpty ? state.playlist : [song]);
      int effectiveIndex =
          effectivePlaylist.indexWhere((s) => s.id == song.id);
      if (effectiveIndex == -1) {
        effectivePlaylist = [song];
        effectiveIndex = 0;
      }

      if (playId != _currentPlayId) return;

      state = state.copyWith(
        playlist: effectivePlaylist,
        currentIndex: effectiveIndex,
        context: context ?? state.context,
        playlistId: playlistId ?? state.playlistId,
      );

      // ── UNIVERSAL YOUTUBE STREAMING ──────────────────────────────────────
      state = state.copyWith(isLoading: true);

      final videoId = await YouTubeService.instance.resolveForSong(
        songDbId: song.id,
        title: song.title,
        artist: song.artist,
      );

      if (playId != _currentPlayId) return;

      if (videoId != null) {
        UniversalYouTubeController.instance.loadAndPlay(videoId);
        // State will be updated via _onYtState callback when playing starts
        state = state.copyWith(isYouTubePlaying: true);

        // Pre-fetch next video ID in background
        _prefetchNextSongs(effectivePlaylist, effectiveIndex);

        if (mounted) {
          _ref.read(musicActionProvider.notifier).recordPlayback(song.id);
        }
        return;
      }

      // Fallback: no YouTube video ID found → try preview URL via just_audio
      debugPrint('[Player] No YouTube video ID for "${song.title}", using preview fallback');
      state = state.copyWith(isYouTubePlaying: false);
      
      if (!isSamePlaylist) {
        await _audioHandler.setPlaylist(effectivePlaylist,
            initialIndex: effectiveIndex);
      } else {
        await _audioHandler.skipToQueueItem(effectiveIndex);
      }

      if (playId != _currentPlayId) return;
      if (mounted) await _audioHandler.player.play();
      if (playId == _currentPlayId && mounted) {
        state = state.copyWith(isLoading: false);
        _prefetchNextSongs(effectivePlaylist, effectiveIndex);
        _ref.read(musicActionProvider.notifier).recordPlayback(song.id);
      }
    } catch (e) {
      if (playId == _currentPlayId && mounted) {
        state = state.copyWith(
            error: 'Playback error: $e', isLoading: false, isPlaying: false);
      }
    } finally {
      if (playId == _currentPlayId && mounted && state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// Pre-fetches the YouTube metadata for the next N songs so playback is instant.
  void _prefetchNextSongs(List<Song> playlist, int currentIndex) {
    for (int offset = 1; offset <= 3; offset++) {
      final idx = currentIndex + offset;
      if (idx < playlist.length) {
        final next = playlist[idx];
        YouTubeService.instance.resolveForSong(
          songDbId: next.id,
          title: next.title,
          artist: next.artist,
        );
      }
    }
  }

  // ── Playback controls ─────────────────────────────────────────────────────

  Future<void> togglePlay() async {
    if (_isToggling || state.currentSong == null) return;
    _isToggling = true;

    final bool wasPlaying = state.isPlaying;
    state = state.copyWith(isPlaying: !wasPlaying);

    try {
      if (state.isYouTubePlaying) {
        if (wasPlaying) {
          UniversalYouTubeController.instance.pause();
        } else {
          UniversalYouTubeController.instance.resume();
        }
        return;
      }

      if (wasPlaying) {
        await _audioHandler.player.pause();
      } else {
        if (_audioHandler.player.processingState == ProcessingState.completed) {
          await _audioHandler.seek(Duration.zero);
        }
        await _audioHandler.player.play();
      }
    } catch (e) {
      state = state.copyWith(
          isPlaying: wasPlaying, error: 'Playback error: $e');
    } finally {
      _isToggling = false;
    }
  }

  Future<void> playNext() async {
    if (state.playlist.isEmpty) return;

    int nextIndex;
    if (state.isShuffled && state.playlist.length > 1) {
      final currentId = state.currentSong?.id;
      final others =
          state.playlist.where((s) => s.id != currentId).toList();
      final random =
          others[DateTime.now().millisecondsSinceEpoch % others.length];
      nextIndex = state.playlist.indexWhere((s) => s.id == random.id);
    } else {
      nextIndex = (state.currentIndex + 1) % state.playlist.length;
    }

    await playSong(state.playlist[nextIndex]);
  }

  Future<void> playPrevious() async {
    if (state.playlist.isEmpty) return;

    // Restart if > 3s in
    if (state.duration != null &&
        state.progress * state.duration!.inSeconds > 3) {
      await updateProgress(0.0);
      return;
    }
    if (!state.isYouTubePlaying && _audioHandler.player.position.inSeconds > 3) {
      await _audioHandler.seek(Duration.zero);
      return;
    }

    int prevIndex;
    if (state.isShuffled) {
      prevIndex = (state.currentIndex -
              1 +
              (DateTime.now().millisecondsSinceEpoch %
                  state.playlist.length)) %
          state.playlist.length;
    } else {
      prevIndex = (state.currentIndex - 1 + state.playlist.length) %
          state.playlist.length;
    }

    await playSong(state.playlist[prevIndex]);
  }

  Future<void> updateProgress(double value) async {
    if (_isSeeking) return;
    _isSeeking = true;

    final durationMs = state.duration?.inMilliseconds ?? 0;
    if (durationMs > 0) {
      final double oldProgress = state.progress;
      state = state.copyWith(progress: value);

      try {
        if (state.isYouTubePlaying) {
          final seekSec = (value * durationMs / 1000.0);
          UniversalYouTubeController.instance.seekTo(seekSec);
          return;
        }
        await _audioHandler.seek(
            Duration(milliseconds: (value * durationMs).round()));
      } catch (e) {
        state = state.copyWith(progress: oldProgress);
      } finally {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _isSeeking = false;
        });
      }
    } else {
      _isSeeking = false;
    }
  }

  Future<void> seekForward([int seconds = 10]) async {
    final pos = state.progress * (state.duration?.inMilliseconds ?? 0);
    final dur = state.duration?.inMilliseconds ?? 0;
    if (dur > 0) {
      await updateProgress((pos + seconds * 1000).clamp(0, dur) / dur);
    }
  }

  Future<void> seekBackward([int seconds = 10]) async {
    final pos = state.progress * (state.duration?.inMilliseconds ?? 0);
    final dur = state.duration?.inMilliseconds ?? 0;
    if (dur > 0) {
      await updateProgress((pos - seconds * 1000).clamp(0, dur) / dur);
    }
  }

  void toggleShuffle() {
    state = state.copyWith(isShuffled: !state.isShuffled);
  }

  void toggleRepeat() {
    final next = state.repeatMode == PlayerRepeatMode.off
        ? PlayerRepeatMode.all
        : state.repeatMode == PlayerRepeatMode.all
            ? PlayerRepeatMode.one
            : PlayerRepeatMode.off;
    state = state.copyWith(repeatMode: next);
    if (!state.isYouTubePlaying) {
      _audioHandler.player.setLoopMode(next == PlayerRepeatMode.one
          ? LoopMode.one
          : next == PlayerRepeatMode.all
              ? LoopMode.all
              : LoopMode.off);
    }
  }

  Future<void> stop() async {
    UniversalYouTubeController.instance.pause();
    await _audioHandler.stop();
    state = PlayerState();
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _ytStateSub?.cancel();
    super.dispose();
  }
}

final playerProvider =
    StateNotifierProvider<PlayerNotifier, PlayerState>((ref) {
  return PlayerNotifier(ref);
});

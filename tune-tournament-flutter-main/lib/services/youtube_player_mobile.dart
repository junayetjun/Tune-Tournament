import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

enum YTPlayerState {
  unstarted(-1),
  ended(0),
  playing(1),
  paused(2),
  buffering(3),
  cued(5);

  const YTPlayerState(this.code);
  final int code;

  static YTPlayerState fromPlayerState(PlayerState state) {
    switch (state) {
      case PlayerState.playing: return YTPlayerState.playing;
      case PlayerState.paused: return YTPlayerState.paused;
      case PlayerState.buffering: return YTPlayerState.buffering;
      case PlayerState.ended: return YTPlayerState.ended;
      case PlayerState.cued: return YTPlayerState.cued;
      default: return YTPlayerState.unstarted;
    }
  }
}

class UniversalYouTubeController {
  UniversalYouTubeController._();
  static final UniversalYouTubeController instance = UniversalYouTubeController._();

  YoutubePlayerController? _controller;
  final StreamController<YTPlayerState> _stateController = StreamController<YTPlayerState>.broadcast();
  Stream<YTPlayerState> get onStateChange => _stateController.stream;

  void initialize() {
    // Controller is initialized via the GlobalYouTubePlayer widget
  }

  void setController(YoutubePlayerController controller) {
    _controller = controller;
    _controller!.addListener(() {
      final state = YTPlayerState.fromPlayerState(_controller!.value.playerState);
      _stateController.add(state);
    });
  }

  void loadAndPlay(String videoId) {
    if (_controller == null) {
      debugPrint('[YT-Mobile] Controller not ready');
      return;
    }
    _controller!.load(videoId);
    _controller!.play();
  }

  void pause() {
    _controller?.pause();
  }

  void resume() {
    _controller?.play();
  }

  void seekTo(double seconds) {
    _controller?.seekTo(Duration(milliseconds: (seconds * 1000).round()));
  }

  double getCurrentTime() {
    return _controller?.value.position.inSeconds.toDouble() ?? 0.0;
  }

  double getDuration() {
    return _controller?.metadata.duration.inSeconds.toDouble() ?? 0.0;
  }

  bool get isReady => _controller != null;

  void dispose() {
    _stateController.close();
    _controller?.dispose();
  }
}

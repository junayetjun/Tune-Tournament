import 'dart:async';

enum YTPlayerState {
  unstarted(-1),
  ended(0),
  playing(1),
  paused(2),
  buffering(3),
  cued(5);

  const YTPlayerState(this.code);
  final int code;
}

class UniversalYouTubeController {
  UniversalYouTubeController._();
  static final UniversalYouTubeController instance = UniversalYouTubeController._();

  Stream<YTPlayerState> get onStateChange => const Stream.empty();

  void initialize() {}
  void setController(dynamic controller) {}
  void loadAndPlay(String videoId) {}
  void pause() {}
  void resume() {}
  void seekTo(double seconds) {}
  double getCurrentTime() => 0.0;
  double getDuration() => 0.0;
  bool get isReady => false;
  void dispose() {}
}

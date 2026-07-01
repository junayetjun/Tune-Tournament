// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:js' as js;
import 'package:flutter/foundation.dart';

import 'dart:html' as html;

enum YTPlayerState {
  unstarted(-1),
  ended(0),
  playing(1),
  paused(2),
  buffering(3),
  cued(5);

  const YTPlayerState(this.code);
  final int code;

  static YTPlayerState fromCode(int code) {
    return YTPlayerState.values.firstWhere(
      (e) => e.code == code,
      orElse: () => YTPlayerState.unstarted,
    );
  }
}

class UniversalYouTubeController {
  UniversalYouTubeController._();
  static final UniversalYouTubeController instance = UniversalYouTubeController._();

  final StreamController<YTPlayerState> _stateController =
      StreamController<YTPlayerState>.broadcast();

  Stream<YTPlayerState> get onStateChange => _stateController.stream;

  bool _initialized = false;

  void initialize() {
    if (_initialized) return;
    _initialized = true;

    if (html.document.getElementById('youtube-iframe-api') == null) {
      final script = html.ScriptElement()
        ..id = 'youtube-iframe-api'
        ..src = 'https://www.youtube.com/iframe_api';
      html.document.head?.append(script);
      
      final playerDiv = html.DivElement()
        ..id = 'youtube-player'
        ..style.display = 'none';
      html.document.body?.append(playerDiv);
      
      final wrapperScript = html.ScriptElement()
        ..text = '''
        var ytPlayer;
        function onYouTubeIframeAPIReady() {
          ytPlayer = new YT.Player('youtube-player', {
            height: '0',
            width: '0',
            playerVars: {
              'autoplay': 1,
              'controls': 0,
              'origin': window.location.origin
            },
            events: {
              'onReady': function(e) { window._ytReady = true; },
              'onStateChange': function(e) { 
                if (window._dartYtStateCallback) window._dartYtStateCallback(e.data);
              },
              'onError': function(e) {
                if (window._dartYtErrorCallback) window._dartYtErrorCallback(e.data);
              }
            }
          });
        }
        function ytLoadAndPlay(videoId) {
          if (ytPlayer && ytPlayer.loadVideoById) {
            ytPlayer.loadVideoById(videoId);
          } else {
             setTimeout(function() { ytLoadAndPlay(videoId); }, 500);
          }
        }
        function ytPause() { if (ytPlayer) ytPlayer.pauseVideo(); }
        function ytResume() { if (ytPlayer) ytPlayer.playVideo(); }
        function ytSeek(seconds) { if (ytPlayer) ytPlayer.seekTo(seconds, true); }
        function ytGetCurrentTime() { return ytPlayer ? ytPlayer.getCurrentTime() : 0.0; }
        function ytGetDuration() { return ytPlayer ? ytPlayer.getDuration() : 0.0; }
        function ytIsReady() { return window._ytReady === true; }
        ''';
      html.document.head?.append(wrapperScript);
    }

    js.context['_dartYtStateCallback'] = (dynamic stateCode) {
      final state = YTPlayerState.fromCode((stateCode as num).toInt());
      _stateController.add(state);
    };
    
    js.context['_dartYtErrorCallback'] = (dynamic errorCode) {
      debugPrint('[YT-Web] IFrame error code: $errorCode');
    };
  }

  void setController(dynamic controller) {
    // No-op on web: the controller is the IFrame in index.html
  }

  void loadAndPlay(String videoId) {
    js.context.callMethod('ytLoadAndPlay', [videoId]);
  }

  void pause() {
    js.context.callMethod('ytPause', []);
  }

  void resume() {
    js.context.callMethod('ytResume', []);
  }

  void seekTo(double seconds) {
    js.context.callMethod('ytSeek', [seconds]);
  }

  double getCurrentTime() {
    final val = js.context.callMethod('ytGetCurrentTime', []);
    return (val as num?)?.toDouble() ?? 0.0;
  }

  double getDuration() {
    final val = js.context.callMethod('ytGetDuration', []);
    return (val as num?)?.toDouble() ?? 0.0;
  }

  bool get isReady {
    final val = js.context.callMethod('ytIsReady', []);
    return val == true;
  }

  void dispose() {
    _stateController.close();
  }
}

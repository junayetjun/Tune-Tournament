import 'package:flutter/material.dart';
import 'youtube_player_view_stub.dart'
    if (dart.library.js_util) 'youtube_player_view_web.dart'
    if (dart.library.io) 'youtube_player_view_mobile.dart';

class UniversalPlayerWrapper extends StatelessWidget {
  final Widget child;
  const UniversalPlayerWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return YouTubePlayerView(child: child);
  }
}

import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../services/youtube_player_controller.dart';

class YouTubePlayerView extends StatefulWidget {
  final Widget child;
  const YouTubePlayerView({super.key, required this.child});

  @override
  State<YouTubePlayerView> createState() => _YouTubePlayerViewState();
}

class _YouTubePlayerViewState extends State<YouTubePlayerView> {
  late YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController(
      initialVideoId: '',
      flags: const YoutubePlayerFlags(
        autoPlay: false,
        mute: false,
        hideControls: true,
        disableDragSeek: true,
        loop: false,
        isLive: false,
        forceHD: false,
        enableCaption: false,
      ),
    );
    UniversalYouTubeController.instance.setController(_controller);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Hidden player for mobile (at the bottom of the stack)
        // Wrapped in IgnorePointer to ensure it doesn't block touch events
        Positioned(
          left: -100,
          top: -100,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.01, // Near-zero but some engines prefer non-zero for active widgets
              child: SizedBox(
                width: 1,
                height: 1,
                child: YoutubePlayer(
                  controller: _controller,
                  showVideoProgressIndicator: false,
                ),
              ),
            ),
          ),
        ),
        // Main Application UI (at the top of the stack)
        widget.child,
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

import 'package:flutter/material.dart';

class YouTubePlayerView extends StatelessWidget {
  final Widget child;
  const YouTubePlayerView({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // On Web, the IFrame is hosted directly in web/index.html
    return child;
  }
}

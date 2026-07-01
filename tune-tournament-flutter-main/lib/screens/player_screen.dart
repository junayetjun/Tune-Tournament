import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/app_colors.dart';
import '../utils/api/api_config.dart';
import '../providers/player_provider.dart';
import '../providers/music_provider.dart';
import '../widgets/song_review_dialog.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  double? _draggingValue;

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerProvider);
    final song = playerState.currentSong;

    if (song == null) {
      if (playerState.isLoading) {
        return const Scaffold(
          backgroundColor: Colors.black,
          body: Center(child: CircularProgressIndicator(color: Color(0xFF9BF6AB))),
        );
      }
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: Text("No song playing", style: TextStyle(color: Colors.white))),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Background Image with Blur
          Positioned.fill(
            child: Opacity(
              opacity: 0.4,
              child: CachedNetworkImage(
                imageUrl: song.coverArtUrl ?? "",
                httpHeaders: ApiConfig.getHeaders(song.coverArtUrl ?? ""),
                fit: BoxFit.cover,
                errorWidget: (context, url, error) => Container(color: Colors.black),
              ),
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 50, sigmaY: 50),
              child: Container(color: Colors.black.withOpacity(0.3)),
            ),
          ),

          // 2. Main content
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 32),
                        onPressed: () => context.pop(),
                      ),
                      Text(
                        "NOW PLAYING",
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withOpacity(0.7),
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(width: 48), // Balance for back button
                    ],
                  ),
                ),

                const Spacer(),

                // Album Art
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Hero(
                    tag: 'player_art_${song.id}',
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            blurRadius: 30,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: CachedNetworkImage(
                            imageUrl: song.coverArtUrl ?? "",
                            httpHeaders: ApiConfig.getHeaders(song.coverArtUrl ?? ""),
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(color: Colors.grey[900]),
                            errorWidget: (context, url, error) => Container(
                              color: Colors.grey[900],
                              child: const Icon(Icons.music_note, color: Colors.white24, size: 100),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const Spacer(),

                // Song Info
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Column(
                    children: [
                      Text(
                        song.title,
                        style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${song.artist}${song.averageRating > 0 ? " • ⭐ ${song.averageRating.toStringAsFixed(1)} (${song.reviewCount})" : ""}",
                        style: GoogleFonts.poppins(fontSize: 16, color: AppColors.textGrey),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 40),

                // Progress Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          // Buffering layer
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: LinearProgressIndicator(
                              value: (playerState.bufferedProgress).clamp(0, 1.0),
                              backgroundColor: Colors.transparent,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.1)),
                              minHeight: 2,
                            ),
                          ),
                          Slider(
                            value: (_draggingValue ??
                                 ((playerState.progress.isFinite &&
                                         playerState.progress >= 0.0 &&
                                         playerState.progress <= 1.0)
                                     ? playerState.progress
                                     : 0.0)).clamp(0.0, 1.0),
                            onChangeStart: (v) {
                              setState(() {
                                _draggingValue = v;
                              });
                            },
                            onChanged: (v) {
                              setState(() {
                                _draggingValue = v;
                              });
                            },
                            onChangeEnd: (v) {
                              // Ensure we update progress before clearing dragging state
                              ref.read(playerProvider.notifier).updateProgress(v);
                              
                              // Use a slight delay before clearing dragging value to prevent
                              // the slider from jumping to an old position before the next 
                              // provider update arrives
                              Future.delayed(const Duration(milliseconds: 100), () {
                                if (mounted) {
                                  setState(() {
                                    _draggingValue = null;
                                  });
                                }
                              });
                            },
                            activeColor: AppColors.neonBlue,
                            inactiveColor: Colors.white10,
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(_draggingValue ?? playerState.progress, playerState.duration),
                              style: const TextStyle(color: AppColors.textGrey, fontSize: 12),
                            ),
                            Text(
                              _formatTotalDuration(playerState.duration, song.durationMs),
                              style: const TextStyle(color: AppColors.textGrey, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Controls
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).toggleShuffle(),
                        icon: Icon(
                          Icons.shuffle,
                          color: playerState.isShuffled ? AppColors.neonBlue : AppColors.textGrey,
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).seekBackward(10),
                        icon: const Icon(Icons.replay_10_rounded, size: 28, color: Colors.white70),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).playPrevious(),
                        icon: const Icon(Icons.skip_previous_rounded, size: 40, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.primaryGradient),
                        child: IconButton(
                          onPressed: () => ref.read(playerProvider.notifier).togglePlay(),
                          icon: (playerState.isLoading || (playerState.isBuffering && playerState.isPlaying))
                              ? const SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                                )
                              : Icon(
                                  playerState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                  size: 48,
                                  color: Colors.white,
                                ),
                          iconSize: 48,
                        ),
                      ),
                      const SizedBox(width: 14),
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).playNext(),
                        icon: const Icon(Icons.skip_next_rounded, size: 40, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).seekForward(10),
                        icon: const Icon(Icons.forward_10_rounded, size: 28, color: Colors.white70),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        onPressed: () => ref.read(playerProvider.notifier).toggleRepeat(),
                        icon: Icon(
                          playerState.repeatMode == PlayerRepeatMode.one ? Icons.repeat_one : Icons.repeat,
                          color: playerState.repeatMode != PlayerRepeatMode.off ? AppColors.neonBlue : AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
                ),

                // Review Button
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => showDialog(context: context, builder: (c) => SongReviewDialog(song: song)),
                  icon: const Icon(Icons.star_outline_rounded, color: Color(0xFF9BF6AB)),
                  label: const Text(
                    "Rate & Review",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                  ),
                ),

                const Spacer(),
              ],
            ),
          ),

          // Error Overlay
          if (playerState.error != null)
            Positioned(
              bottom: 150,
              left: 20,
              right: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      playerState.error!,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (song.sourcePlatform == 'spotify' || song.sourcePlatform == 'apple')
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: song.sourcePlatform == 'spotify' ? const Color(0xFF1DB954) : Colors.white,
                          foregroundColor: song.sourcePlatform == 'spotify' ? Colors.white : Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        onPressed: () async {
                           final url = song.sourcePlatform == 'spotify' 
                               ? 'spotify:track:${song.externalId}' // Deep link
                               : 'music://${song.externalId}'; // Apple Music deep link (simplified)
                           
                           final uri = Uri.parse(url);
                           if (await canLaunchUrl(uri)) {
                             await launchUrl(uri);
                           } else {
                             // Fallback to web
                             final webUrl = song.sourcePlatform == 'spotify'
                                 ? 'https://open.spotify.com/track/${song.externalId}'
                                 : 'https://music.apple.com/song/${song.externalId}';
                             await launchUrl(Uri.parse(webUrl), mode: LaunchMode.externalApplication);
                           }
                        },
                        icon: const Icon(Icons.play_circle_fill),
                        label: Text(
                          "Play on ${song.sourcePlatform == 'spotify' ? 'Spotify' : 'Apple Music'}",
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _formatDuration(double progress, Duration? duration) {
    if (duration == null) return "0:00";
    final currentMs = (progress * duration.inMilliseconds).toInt();
    final seconds = (currentMs / 1000).round();
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  String _formatTotalDuration(Duration? actualDuration, int metadataDurationMs) {
    final durationMs = actualDuration?.inMilliseconds ?? metadataDurationMs;
    final seconds = (durationMs / 1000).round();
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}

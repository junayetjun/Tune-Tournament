import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/music_provider.dart';
import '../providers/player_provider.dart';
import '../providers/tournament_provider.dart';
import '../models/song.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/shimmer_loading.dart';
import '../utils/api/api_config.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final Color primaryGreen = const Color(0xFF99F5CD);
  final Color darkGrey = const Color(0xFF191919);

  // Lugfa font family
  final String fontFamily = 'Lugfa';

  double? _draggingValue;

  // Gradient colors for buttons
  final Gradient buttonGradient = const LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF9BF6AB), // 0%
      Color(0xFFA8F7FA), // 100%
    ],
  );

  String _formatDuration(double seconds) {
    final duration = Duration(seconds: seconds.toInt());
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${duration.inMinutes}:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final libraryAsync = ref.watch(musicLibraryProvider(null));
    final leaderboardAsync = ref.watch(leaderboardProvider('user|elo'));
    final playerState = ref.watch(playerProvider);
    final unranked = ref.watch(unrankedSongsProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            _buildHeader(context, authState),
            const SizedBox(height: 20),

            // Hero Rank Button — shows new-songs badge when applicable
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _buildRankHeroButton(context, unranked.length),
            ),

            const SizedBox(height: 20),

            // Featured Card (Music Player)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: libraryAsync.when(
                data: (songs) {
                  final songToShow = playerState.currentSong ?? (songs.isNotEmpty ? songs.first : null);
                  return songToShow != null
                      ? _buildFeaturedCard(context, ref, songToShow, playerState.isPlaying)
                      : _buildImportCallToAction(context);
                },
                loading: () => const ShimmerLoading.rectangular(height: 180),
                error: (e, s) => _buildImportCallToAction(context),
              ),
            ),

            const SizedBox(height: 32),
            _buildSectionTitleRich("Top ", "10", leftPadding: 20),
            const SizedBox(height: 16),
            leaderboardAsync.when(
              data: (data) => _buildTop10List(context, ref, data),
              loading: () => SizedBox(
                height: 222,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: 5,
                  itemBuilder: (context, index) => Container(
                    width: 172,
                    margin: const EdgeInsets.only(right: 6),
                    child: const ShimmerLoading.rectangular(height: 222),
                  ),
                ),
              ),
              error: (e, s) => const SizedBox(),
            ),

            const SizedBox(height: 32),
            _buildSectionTitle("Most Played", leftPadding: 20),
            const SizedBox(height: 16),
            libraryAsync.when(
              data: (songs) => _buildMostPlayed(context, ref, songs.take(6).toList()),
              loading: () => SizedBox(
                height: 130,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: 5,
                  itemBuilder: (context, index) => const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: ShimmerLoading.circular(width: 90, height: 90),
                  ),
                ),
              ),
              error: (e, s) => const SizedBox(),
            ),

            const SizedBox(height: 32),
            _buildSectionTitle("Popular albums and singles", leftPadding: 20),
            const SizedBox(height: 16),
            libraryAsync.when(
              data: (songs) => _buildPopularHorizontalList(context, ref, songs.take(5).toList()),
              loading: () => SizedBox(
                height: 180,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: 5,
                  itemBuilder: (context, index) => Container(
                    width: 140,
                    margin: const EdgeInsets.only(right: 16),
                    child: const ShimmerLoading.rectangular(height: 180),
                  ),
                ),
              ),
              error: (e, s) => const SizedBox(),
            ),

            const SizedBox(height: 32),
            _buildActionButtons(context),

            const SizedBox(height: 32),
            _buildSectionTitle("What's new in music", leftPadding: 20),
            const SizedBox(height: 16),
            libraryAsync.when(
              data: (songs) => _buildWhatsNew(context, ref, songs.take(5).toList()),
              loading: () => SizedBox(
                height: 164.19,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: 5,
                  itemBuilder: (context, index) => Container(
                    width: 127.21,
                    margin: const EdgeInsets.only(right: 5),
                    child: const ShimmerLoading.rectangular(height: 164.19),
                  ),
                ),
              ),
              error: (e, s) => const SizedBox(),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // --- Widgets ---

  Widget _buildFeaturedCard(BuildContext context, WidgetRef ref, Song song, bool isPlaying) {
    final playerState = ref.watch(playerProvider);
    final currentSong = playerState.currentSong ?? song;
    final progress = playerState.progress; // 0.0 to 1.0
    
    // Use actual audio duration from player, fallback to metadata or default
    final actualDuration = playerState.duration;
    final totalDuration = actualDuration != null 
        ? actualDuration.inMilliseconds / 1000.0 
        : (currentSong.durationMs / 1000.0);
    final currentPosition = progress * totalDuration;

    return SizedBox(
      height: 167 + 10,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // 1. The Notch (Behind)
          Positioned(
            top: 0,
            child: Container(
              width: 323,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0xFFD9D2FA), // Lavender
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
            ),
          ),

          // 2. The Main Player Card (Front)
          Container(
            width: double.infinity,
            height: 167,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF9BF6AB), Color(0xFF96DFE2)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF9BF6AB).withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- LEFT COLUMN: Art & Text ---
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Album Art - Dimensions Updated
                    Container(
                      width: 100.41,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: Colors.black,
                        image: currentSong.coverArtUrl != null
                            ? DecorationImage(
                          image: CachedNetworkImageProvider(currentSong.coverArtUrl!, headers: ApiConfig.getHeaders(currentSong.coverArtUrl!)),
                          fit: BoxFit.cover,
                        )
                            : null,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          )
                        ],
                      ),
                      child: currentSong.coverArtUrl == null
                          ? const Center(child: Icon(Icons.music_note, color: Colors.white))
                          : null,
                    ),

                    // Recently Played Text
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5.0),
                      child: Text(
                        "Recently Played",
                        style: TextStyle(
                          fontFamily: fontFamily,
                          color: Colors.black,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(width: 14),

                // --- RIGHT COLUMN: Info, Slider, Controls ---
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 1. Title, Artist & Star
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                Text(
                                  currentSong.title,
                                  style: TextStyle(
                                    fontFamily: fontFamily,
                                    color: Colors.black,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  currentSong.artist,
                                  style: TextStyle(
                                    fontFamily: fontFamily,
                                    color: Colors.black54,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          // Star Icon - Size Fixed
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Image.asset(
                              'assets/images/star.png',
                              width: 24,
                              height: 24,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ],
                      ),

                      // 2. Slider & Time
                      Column(
                        children: [
                          SizedBox(
                            height: 16,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                activeTrackColor: Colors.white,
                                inactiveTrackColor: Colors.white.withOpacity(0.5),
                                thumbColor: Colors.black,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                overlayShape: SliderComponentShape.noOverlay,
                                trackShape: const RectangularSliderTrackShape(),
                              ),
                              child: Slider(
                                value: _draggingValue ?? progress.clamp(0.0, 1.0),
                                min: 0.0,
                                max: 1.0,
                                onChanged: (value) {
                                  setState(() {
                                    _draggingValue = value;
                                  });
                                },
                                onChangeEnd: (value) {
                                  ref.read(playerProvider.notifier).updateProgress(value);
                                  setState(() {
                                    _draggingValue = null;
                                  });
                                },
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(currentPosition),
                                  style: TextStyle(
                                    fontFamily: fontFamily,
                                    fontSize: 9,
                                    color: Colors.black45,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  _formatDuration(totalDuration),
                                  style: TextStyle(
                                    fontFamily: fontFamily,
                                    fontSize: 9,
                                    color: Colors.black45,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // 3. Controls (Centered in this column)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: () {
                              ref.read(playerProvider.notifier).toggleShuffle();
                            },
                            child: Icon(
                              Icons.shuffle,
                              size: 16,
                              color: playerState.isShuffled ? Colors.black : Colors.white,
                            ),
                          ),

                          GestureDetector(
                            onTap: () {
                              ref.read(playerProvider.notifier).seekBackward(10);
                            },
                            child: const Icon(Icons.replay_10_rounded, size: 24, color: Colors.white),
                          ),

                          // Play Button with Lower Shadow
                          GestureDetector(
                            onTap: () {
                              final playerNotifier = ref.read(playerProvider.notifier);
                              final currentPlayerState = ref.read(playerProvider);
                              
                              if (currentPlayerState.currentSong?.id == song.id) {
                                playerNotifier.togglePlay();
                              } else {
                                // For featured card, we don't have a clear "list" if on home, 
                                // so we'll just use the library if available
                                final libraryAsync = ref.read(musicLibraryProvider(null));
                                libraryAsync.whenData((allSongs) {
                                   playerNotifier.playSong(song, playlist: allSongs);
                                });
                              }
                            },
                            child: Stack(
                              children: [
                                // Shadow Icon - Only show when displaying play icon
                                   Icon(
                                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    size: 36,
                                    color: Colors.black,
                                  ),
                                  // Shadow Icon - Only show when displaying play icon
                                  if (!isPlaying)
                                    Positioned(
                                      left: 1,
                                      top: 1,
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        size: 36,
                                        color: Colors.black.withOpacity(0.2),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                          GestureDetector(
                            onTap: () {
                              ref.read(playerProvider.notifier).seekForward(10);
                            },
                            child: const Icon(Icons.forward_10_rounded, size: 24, color: Colors.white),
                          ),

                          GestureDetector(
                            onTap: () {
                              ref.read(playerProvider.notifier).toggleRepeat();
                            },
                            child: Icon(
                              playerState.repeatMode == PlayerRepeatMode.one
                                  ? Icons.repeat_one
                                  : Icons.repeat,
                              size: 16,
                              color: playerState.repeatMode != PlayerRepeatMode.off ? Colors.black : Colors.white,
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Boilerplate Header and Lists ---

  Widget _buildHeader(BuildContext context, dynamic authState) {
    final user = authState.user;
    final displayName = user?.fullName ?? 'User';
    final firstName = displayName.split(' ').first;
    final profileImage = user?.profileImage;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              Scaffold.of(context).openDrawer();
            },
            child: Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Colors.grey[800],
                backgroundImage: (profileImage != null && profileImage.isNotEmpty)
                    ? NetworkImage(profileImage, headers: ApiConfig.getHeaders(profileImage))
                    : null,
                child: (profileImage == null)
                    ? const Icon(Icons.person, color: Colors.white)
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Hey, $firstName',
            style: TextStyle(
              fontFamily: fontFamily,
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.push('/search'),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.search, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTop10List(BuildContext context, WidgetRef ref, List<Song> data) {
    if (data.isEmpty) return const SizedBox();
    return SizedBox(
      height: 222,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: data.length > 10 ? 10 : data.length,
        itemBuilder: (context, index) {
          final song = data[index];
          final String imageUrl = song.coverArtUrl ?? "";

          return Container(
            width: 172,
            height: 222,
            margin: const EdgeInsets.only(right: 6), // Gap: 6
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xFF1C1C1E),
              image: imageUrl.isNotEmpty
                  ? DecorationImage(
                image: NetworkImage(imageUrl, headers: ApiConfig.getHeaders(imageUrl)),
                fit: BoxFit.cover,
              )
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  // Dark overlay for text visibility
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.3),
                          Colors.black.withOpacity(0.7),
                        ],
                      ),
                    ),
                  ),
                  // Song name - middle center of album art
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        song.title.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: fontFamily,
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.5),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  // Placeholder icon if no image
                  if (imageUrl.isEmpty)
                    const Center(
                      child: Icon(Icons.music_note, size: 40, color: Colors.white24),
                    ),
                  // Listen button at bottom inside album art
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: GestureDetector(
                      onTap: () {
                        final playerNotifier = ref.read(playerProvider.notifier);
                        final playerState = ref.read(playerProvider);
                        
                        if (playerState.currentSong?.id == song.id) {
                          playerNotifier.togglePlay();
                        } else {
                          playerNotifier.playSong(
                            song,
                            playlist: data,
                            context: PlaylistContext.top10,
                          );
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          gradient: buttonGradient,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Center(
                          child: Text(
                            "Listen",
                            style: TextStyle(
                              fontFamily: fontFamily,
                              color: Colors.black,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMostPlayed(BuildContext context, WidgetRef ref, List<Song> songs) {
    return SizedBox(
      height: 130,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];
          return Padding(
            padding: const EdgeInsets.only(right: 12), // Gap: 12
            child: GestureDetector(
              onTap: () {
                final playerNotifier = ref.read(playerProvider.notifier);
                if (ref.read(playerProvider).currentSong?.id == song.id) {
                  playerNotifier.togglePlay();
                } else {
                  playerNotifier.playSong(
                    song,
                    playlist: songs,
                    context: PlaylistContext.library,
                  );
                }
              },
              child: Column(
                children: [
                  // Album Art - H: 90, W: 90, Rounded (Circle)
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      image: song.coverArtUrl != null
                          ? DecorationImage(
                        image: NetworkImage(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)),
                        fit: BoxFit.cover,
                      )
                          : null,
                      color: const Color(0xFF1C1C1E),
                    ),
                    child: song.coverArtUrl == null
                        ? const Center(
                      child: Icon(Icons.music_note, color: Colors.white24, size: 30),
                    )
                        : null,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    song.artist.split(' ').first,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPopularHorizontalList(BuildContext context, WidgetRef ref, List<Song> songs) {
    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];
          return Container(
            width: 140,
            margin: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () {
                final playerNotifier = ref.read(playerProvider.notifier);
                if (ref.read(playerProvider).currentSong?.id == song.id) {
                  playerNotifier.togglePlay();
                } else {
                  playerNotifier.playSong(
                    song,
                    playlist: songs,
                    context: PlaylistContext.library,
                  );
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 130,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color(0xFF1C1C1E),
                      image: song.coverArtUrl != null
                          ? DecorationImage(image: NetworkImage(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)), fit: BoxFit.cover)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    song.title,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    song.artist,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: Colors.grey,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWhatsNew(BuildContext context, WidgetRef ref, List<Song> songs) {
    return SizedBox(
      height: 164.19, // H: 164.19
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];
          return GestureDetector(
            onTap: () {
              final playerNotifier = ref.read(playerProvider.notifier);
              if (ref.read(playerProvider).currentSong?.id == song.id) {
                playerNotifier.togglePlay();
              } else {
                playerNotifier.playSong(
                  song,
                  playlist: songs,
                  context: PlaylistContext.library,
                );
              }
            },
            child: Container(
              width: 127.21, // W: 127.21
              height: 164.19, // H: 164.19
              margin: const EdgeInsets.only(right: 5), // Gap: 5
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13.31), // R: 13.31
                image: song.coverArtUrl != null
                    ? DecorationImage(image: NetworkImage(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)), fit: BoxFit.cover)
                    : null,
                color: const Color(0xFF1C1C1E),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13.31),
                child: Stack(
                  children: [
                    // Placeholder if no image
                    if (song.coverArtUrl == null)
                      const Center(
                        child: Icon(Icons.music_note, color: Colors.white24, size: 30),
                      ),
                    // Gradient overlay at bottom
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: 60,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(13.31),
                            bottomRight: Radius.circular(13.31),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black.withOpacity(0.9)],
                          ),
                        ),
                      ),
                    ),
                    // NEW badge at bottom with gradient
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: buttonGradient,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            "NEW",
                            style: TextStyle(
                              fontFamily: fontFamily,
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _buildActionButton(
            label: "Import",
            bgColor: const Color(0xFF191919),
            textColor: Colors.white,
            onTap: () => context.push('/import'),
            fullWidth: true,
          ),
          const SizedBox(height: 12),
          _buildActionButton(
            label: "Leaderboard",
            bgColor: const Color(0xFF191919),
            textColor: Colors.white,
            onTap: () => context.push('/leaderboard'),
            fullWidth: true,
          ),
          const SizedBox(height: 12),
          _buildGradientActionButton(
            label: "Export",
            textColor: Colors.black,
            onTap: () => context.push('/exports'),
          ),
        ],
      ),
    );
  }

  Widget _buildRankHeroButton(BuildContext context, int newSongsCount) {
    final bool isInsertMode = newSongsCount > 0;
    final String label = isInsertMode ? 'Place New Songs' : 'Rank My Songs';
    final String? sublabel = isInsertMode
        ? '$newSongsCount song${newSongsCount == 1 ? '' : 's'} ready to place'
        : null;

    return GestureDetector(
      onTap: () => context.push('/dual-comparison'),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: sublabel != null ? 13 : 18),
        decoration: BoxDecoration(
          gradient: buttonGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF9BF6AB).withOpacity(0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isInsertMode ? Icons.playlist_add_rounded : Icons.emoji_events_rounded,
                  color: Colors.black,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    color: Colors.black,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.arrow_forward_ios_rounded, color: Colors.black54, size: 16),
              ],
            ),
            if (sublabel != null) ...[
              const SizedBox(height: 3),
              Text(
                sublabel,
                style: TextStyle(
                  fontFamily: fontFamily,
                  color: Colors.black54,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color bgColor,
    required Color textColor,
    required VoidCallback onTap,
    bool fullWidth = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: fontFamily,
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildGradientActionButton({
    required String label,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: buttonGradient,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: fontFamily,
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, {double leftPadding = 0}) {
    return Padding(
      padding: EdgeInsets.only(left: leftPadding),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSectionTitleRich(String first, String second, {double leftPadding = 0}) {
    return Padding(
      padding: EdgeInsets.only(left: leftPadding),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: first,
              style: TextStyle(
                fontFamily: fontFamily,
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(
              text: second,
              style: TextStyle(
                fontFamily: fontFamily,
                color: primaryGreen,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportCallToAction(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/import'),
      child: Container(
        height: 167,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: buttonGradient,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_circle_outline, size: 40, color: Colors.black),
              const SizedBox(height: 8),
              Text(
                'Import Music',
                style: TextStyle(
                  fontFamily: fontFamily,
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
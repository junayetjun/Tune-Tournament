import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/playlist_provider.dart';
import '../providers/player_provider.dart';
import '../models/song.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/shimmer_loading.dart';
import '../utils/api/api_config.dart';

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  final int playlistId;

  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  // Gradient constants
  static const LinearGradient _appGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF9BF6AB), Color(0xFF7FFFE2)],
  );

  static const LinearGradient _darkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Colors.black54,
      Colors.black87,
      Colors.black,
    ],
    stops: [0.0, 0.5, 0.8, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final playlistAsync = ref.watch(playlistDetailProvider(widget.playlistId));

    return Scaffold(
      backgroundColor: Colors.black,
      body: playlistAsync.when(
        data: (playlist) {
          if (playlist == null) {
            return _buildNotFoundState(context);
          }

          final songs = playlist.songs?.map((ps) => ps.song).toList() ?? [];
          final coverUrl = playlist.coverImageUrl ?? playlist.firstSongCover;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ---------------------------------------------
              // 1. HERO HEADER
              // ---------------------------------------------
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                stretch: true,
                backgroundColor: const Color(0xFF1C1C1E),
                leading: _buildBackButton(context),
                actions: [
                  _buildMoreOptionsButton(context, ref, playlist.name),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [
                    StretchMode.zoomBackground,
                    StretchMode.blurBackground,
                  ],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Background Image
                      if (coverUrl != null)
                        CachedNetworkImage(
                          imageUrl: coverUrl,
                          fit: BoxFit.cover,
                          httpHeaders: ApiConfig.getHeaders(coverUrl),
                          placeholder: (context, url) => const ShimmerLoading.rectangular(height: 320),
                          errorWidget: (context, url, error) => _buildPlaceholderCover(),
                        )
                      else
                        _buildPlaceholderCover(),

                      // Gradient Overlay
                      Container(
                          decoration:
                          const BoxDecoration(gradient: _darkGradient)),

                      // Playlist Info
                      Positioned(
                        bottom: 20,
                        left: 24,
                        right: 24,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Playlist Label
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: _appGradient,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                "PLAYLIST",
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Playlist Name
                            Text(
                              playlist.name,
                              style: GoogleFonts.poppins(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),

                            // Song Count
                            Row(
                              children: [
                                Icon(Icons.music_note,
                                    color: Colors.grey[400], size: 16),
                                const SizedBox(width: 4),
                                Text(
                                  "${songs.length} ${songs.length == 1 ? 'song' : 'songs'}",
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---------------------------------------------
              // 2. ACTION BUTTONS
              // ---------------------------------------------
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Row(
                    children: [
                      // Play All Button
                      Expanded(
                        child: _buildActionButton(
                          icon: Icons.play_arrow_rounded,
                          label: "Play All",
                          isPrimary: true,
                          onTap: songs.isNotEmpty
                              ? () => _playAll(ref, songs)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Shuffle Button
                      Expanded(
                        child: _buildActionButton(
                          icon: Icons.shuffle_rounded,
                          label: "Shuffle",
                          isPrimary: false,
                          onTap: songs.isNotEmpty
                              ? () => _shufflePlay(ref, songs)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---------------------------------------------
              // 3. SONGS LIST HEADER
              // ---------------------------------------------
              if (songs.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                    child: Row(
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              _appGradient.createShader(bounds),
                          child: const Icon(
                            Icons.queue_music_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          "Songs",
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // ---------------------------------------------
              // 4. SONGS LIST OR EMPTY STATE
              // ---------------------------------------------
              if (songs.isEmpty)
                SliverFillRemaining(
                  child: _buildEmptyState(),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      final song = songs[index];
                      return _buildSongTile(
                        context,
                        ref,
                        song,
                        index,
                        songs,
                      );
                    },
                    childCount: songs.length,
                  ),
                ),

              // Bottom Padding
              const SliverToBoxAdapter(
                child: SizedBox(height: 250),
              ),
            ],
          );
        },
        loading: () => _buildLoadingState(),
        error: (e, s) => _buildErrorState(e.toString()),
      ),
    );
  }

  // ---------------------------------------------
  // BACK BUTTON
  // ---------------------------------------------
  Widget _buildBackButton(BuildContext context) {
    return GestureDetector(
      onTap: () => context.pop(),
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Color.fromRGBO(0, 0, 0, 0.4),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.arrow_back_ios_new_rounded,
            color: Colors.white, size: 20),
      ),
    );
  }

  // ---------------------------------------------
  // MORE OPTIONS BUTTON
  // ---------------------------------------------
  Widget _buildMoreOptionsButton(
      BuildContext context, WidgetRef ref, String playlistName) {
    return PopupMenuButton<String>(
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Color.fromRGBO(0, 0, 0, 0.4),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.more_vert, color: Colors.white, size: 20),
      ),
      color: const Color(0xFF2C2C2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) {
        if (value == 'delete') {
          _showDeleteDialog(context, ref);
        }
      },
      itemBuilder: (context) => [
        _buildPopupMenuItem(
          icon: Icons.delete_outline,
          label: "Delete Playlist",
          value: "delete",
          isDestructive: true,
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem({
    required IconData icon,
    required String label,
    required String value,
    bool isDestructive = false,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon,
              color: isDestructive ? Colors.red : Colors.white, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: isDestructive ? Colors.red : Colors.white,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // ACTION BUTTON (Play All / Shuffle)
  // ---------------------------------------------
  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required bool isPrimary,
    VoidCallback? onTap,
  }) {
    final isEnabled = onTap != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: isPrimary && isEnabled ? _appGradient : null,
          color: isPrimary
              ? (isEnabled ? null : Colors.grey[800])
              : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
          border: !isPrimary
              ? Border.all(
            color:
            isEnabled ? const Color(0xFF9BF6AB) : Colors.grey[700]!,
            width: 1.5,
          )
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isPrimary
                  ? (isEnabled ? Colors.black : Colors.grey[600])
                  : (isEnabled ? const Color(0xFF9BF6AB) : Colors.grey[600]),
              size: 24,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isPrimary
                    ? (isEnabled ? Colors.black : Colors.grey[600])
                    : (isEnabled ? Colors.white : Colors.grey[600]),
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------
  // SONG TILE
  // ---------------------------------------------
  Widget _buildSongTile(
      BuildContext context,
      WidgetRef ref,
      Song song,
      int index,
      List<Song> allSongs,
      ) {
    final playerState = ref.watch(playerProvider);
    final isPlaying =
        playerState.isPlaying && playerState.currentSong?.id == song.id;

    return Dismissible(
      key: Key('song_${song.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: const Color.fromRGBO(255, 0, 0, 0.2),
        child: const Icon(Icons.delete_outline, color: Colors.red, size: 28),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: const Color(0xFF2C2C2E),
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              "Remove Song",
              style: GoogleFonts.poppins(
                  color: Colors.white, fontWeight: FontWeight.w600),
            ),
            content: Text(
              "Remove \"${song.title}\" from this playlist?",
              style: const TextStyle(color: Colors.grey),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child:
                Text("Cancel", style: TextStyle(color: Colors.grey[400])),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child:
                const Text("Remove", style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) {
        ref
            .read(playlistActionProvider.notifier)
            .removeSongFromPlaylist(widget.playlistId, song.id);
      },
      child: GestureDetector(
        onTap: () {
          ref.read(playerProvider.notifier).playSong(
            song,
            playlist: allSongs,
            context: PlaylistContext.playlist,
            playlistId: widget.playlistId,
          );
          context.push('/player');
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isPlaying
                ? const Color.fromRGBO(155, 246, 171, 0.1)
                : const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(16),
            border: isPlaying
                ? Border.all(
              color: const Color.fromRGBO(155, 246, 171, 0.3),
            )
                : null,
          ),
          child: Row(
            children: [
              // Track Number or Playing Indicator
              SizedBox(
                width: 30,
                child: isPlaying
                    ? ShaderMask(
                  shaderCallback: (bounds) =>
                      _appGradient.createShader(bounds),
                  child: const Icon(Icons.graphic_eq,
                      color: Colors.white, size: 22),
                )
                    : Text(
                  "${index + 1}",
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 12),

              // Cover Art
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: song.coverArtUrl != null
                    ? CachedNetworkImage(
                  imageUrl: song.coverArtUrl!,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  httpHeaders: ApiConfig.getHeaders(song.coverArtUrl!),
                  placeholder: (context, url) => const ShimmerLoading.rectangular(width: 52, height: 52),
                  errorWidget: (context, url, error) => _buildSongPlaceholder(),
                )
                    : _buildSongPlaceholder(),
              ),
              const SizedBox(width: 14),

              // Song Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.title,
                      style: GoogleFonts.poppins(
                        color:
                        isPlaying ? const Color(0xFF9BF6AB) : Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      song.artist,
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // More Options
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: Colors.grey[600], size: 20),
                color: const Color(0xFF2C2C2E),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'remove') {
                    ref
                        .read(playlistActionProvider.notifier)
                        .removeSongFromPlaylist(widget.playlistId, song.id);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'remove',
                    child: Row(
                      children: [
                        Icon(Icons.remove_circle_outline,
                            color: Colors.red, size: 20),
                        SizedBox(width: 12),
                        Text("Remove from Playlist",
                            style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------
  // PLACEHOLDER WIDGETS
  // ---------------------------------------------
  Widget _buildPlaceholderCover() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromRGBO(155, 246, 171, 0.3),
            Color.fromRGBO(127, 255, 226, 0.1),
          ],
        ),
      ),
      child: const Center(
        child: Icon(Icons.music_note_rounded, size: 80, color: Colors.white38),
      ),
    );
  }

  Widget _buildSongPlaceholder() {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.music_note, color: Colors.white38, size: 24),
    );
  }

  // ---------------------------------------------
  // STATE WIDGETS
  // ---------------------------------------------
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Color(0xFF1C1C1E),
              shape: BoxShape.circle,
            ),
            child: ShaderMask(
              shaderCallback: (bounds) => _appGradient.createShader(bounds),
              child: const Icon(
                Icons.queue_music_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "No songs yet",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Add songs to this playlist from your library",
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () => context.go('/library'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                gradient: _appGradient,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                "Browse Library",
                style: GoogleFonts.poppins(
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotFoundState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.grey[600]),
          const SizedBox(height: 16),
          Text(
            "Playlist not found",
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF9BF6AB)),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                "Go Back",
                style: TextStyle(color: Color(0xFF9BF6AB)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          expandedHeight: 320,
          backgroundColor: Color(0xFF1C1C1E),
          flexibleSpace: FlexibleSpaceBar(
            background: ShimmerLoading.rectangular(height: 320),
          ),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: SongTileShimmer(),
            ),
            childCount: 8,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              "Something went wrong",
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: TextStyle(color: Colors.grey[500], fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------
  // DELETE DIALOG - FIXED
  // ---------------------------------------------
  void _showDeleteDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          "Delete Playlist",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: const Text(
          "Are you sure you want to delete this playlist? This action cannot be undone.",
          style: TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text("Cancel", style: TextStyle(color: Colors.grey[400])),
          ),
          TextButton(
            onPressed: () async {
              // Close dialog first
              Navigator.of(dialogContext).pop();

              // Then delete and navigate
              final success = await ref
                  .read(playlistActionProvider.notifier)
                  .deletePlaylist(widget.playlistId);

              if (success && mounted) {
                // Navigate back to playlists screen
                context.pop();

                // Show snackbar
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text("Playlist deleted"),
                    backgroundColor: const Color(0xFF1C1C1E),
                    behavior: SnackBarBehavior.floating,
                    margin: const EdgeInsets.only(
                      bottom: 200,
                      left: 20,
                      right: 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              }
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // HELPER METHODS
  // ---------------------------------------------
  void _playAll(WidgetRef ref, List<Song> songs) {
    if (songs.isEmpty) return;
    ref.read(playerProvider.notifier).playSong(
      songs.first,
      playlist: songs,
      context: PlaylistContext.playlist,
      playlistId: widget.playlistId,
    );
    context.push('/player');
  }

  void _shufflePlay(WidgetRef ref, List<Song> songs) {
    if (songs.isEmpty) return;
    final shuffled = List<Song>.from(songs)..shuffle();
    ref.read(playerProvider.notifier).playSong(
      shuffled.first,
      playlist: shuffled,
      context: PlaylistContext.playlist,
      playlistId: widget.playlistId,
    );
    context.push('/player');
  }
}
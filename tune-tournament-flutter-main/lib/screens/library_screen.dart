import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/music_provider.dart';
import '../providers/player_provider.dart';
import '../providers/tournament_provider.dart';
import '../models/song.dart';
import '../providers/playlist_provider.dart';
import '../widgets/add_to_playlist_dialog.dart';
import '../widgets/song_review_dialog.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/shimmer_loading.dart';
import '../utils/api/api_config.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _selectedFilter = 'Playlist';
  String? _searchQuery;

  // Selection State
  bool _isSelectionMode = false;
  final Set<int> _selectedSongIds = {};

  // Import progress polling
  Timer? _importPollTimer;

  // Gradient constant
  static const LinearGradient _appGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF9BF6AB), Color(0xFF7FFFE2)],
  );

  @override
  void initState() {
    super.initState();
    // Start polling if an import was already in progress when we arrive
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final progress = ref.read(importProgressProvider);
      if (progress != null && progress['status'] == 'importing') {
        _startImportPolling(progress['total'] as int? ?? 0);
      }
    });
  }

  @override
  void dispose() {
    _importPollTimer?.cancel();
    super.dispose();
  }

  void _startImportPolling(int total) {
    _importPollTimer?.cancel();
    // Small delay so the import POST has time to reach server
    _importPollTimer = Timer(const Duration(milliseconds: 800), () {
      _importPollTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (!mounted) { timer.cancel(); return; }
        final status = await ref.read(musicActionProvider.notifier).getImportStatus();
        if (status == null) return;

        final s = status['status'] as String? ?? 'idle';
        final imp = status['imported'] as int? ?? 0;
        final tot = status['total'] as int? ?? total;
        final msg = status['message'] as String? ?? '';

        // Update the global provider so the banner rebuilds
        ref.read(importProgressProvider.notifier).state = {
          'status': s,
          'imported': imp,
          'total': tot,
          'message': msg,
        };

        if (s == 'importing') {
          // No-op: don't reload partial songs list continuously
        } else if (s == 'done') {
          timer.cancel();
          _importPollTimer = null;
          // Final full refresh
          ref.invalidate(musicLibraryProvider(null));
          ref.invalidate(musicLibraryProvider(''));
          ref.invalidate(leaderboardProvider('user|elo'));
          ref.invalidate(favoritesProvider);
          // Clear banner after 3s
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) ref.read(importProgressProvider.notifier).state = null;
          });
        } else if (s == 'error') {
          timer.cancel();
          _importPollTimer = null;
        }
        // 'idle' → keep waiting
      });
    });
  }


  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final libraryAsync = ref.watch(musicLibraryProvider(_searchQuery));
    final rankedSongs = ref.watch(tournamentRankingsProvider);
    final importProgress = ref.watch(importProgressProvider);

    // Kick off polling whenever the provider says importing is active
    if (importProgress != null && importProgress['status'] == 'importing' && _importPollTimer == null) {
      _startImportPolling(importProgress['total'] as int? ?? 0);
    }

    // Get current displayed songs to know what to "Select All"
    List<Song> currentSongsList = [];
    if (_selectedFilter == 'Ranked Songs') {
      currentSongsList = rankedSongs.reversed.toList();
    } else {
      libraryAsync.whenData((songs) {
        List<Song> displayedSongs = List.from(songs);
        if (_selectedFilter == 'Artist') {
          displayedSongs.sort(
              (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        } else {
          displayedSongs.sort(
              (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        }
        currentSongsList = displayedSongs;
      });
    }

    // Fallback Image
    const String dummyProfilePic =
        "https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png";
    final ImageProvider profileImage =
    (user?.profileImage != null && user!.profileImage!.isNotEmpty)
        ? NetworkImage(user.profileImage!,
        headers: ApiConfig.getHeaders(user.profileImage!))
        : NetworkImage(dummyProfilePic,
        headers: ApiConfig.getHeaders(dummyProfilePic));

    const Color bgBlack = Colors.black;
    const Color headerGrey = Color(0xFF1C1C1E);

    final musicAction = ref.watch(musicActionProvider);
    final isLoading = musicAction.isLoading;

    return Scaffold(
      backgroundColor: bgBlack,
      body: Stack(
        children: [
          Column(
            children: [
          // ---------------------------------------------
          // 1. TOP HEADER SECTION
          // ---------------------------------------------
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 20, bottom: 24),
            decoration: const BoxDecoration(
              color: headerGrey,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Profile & Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    children: [
                      // Profile Picture with Gradient Border
                      GestureDetector(
                        onTap: () {
                          context.push('/profile');
                        },
                        child: Container(
                          width: 49,
                          height: 49,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: _appGradient,
                          ),
                          padding: const EdgeInsets.all(2), // Border width
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              image: DecorationImage(
                                image: profileImage,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          "Your Library",
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Filter Chips or Action Buttons
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: _isSelectionMode
                        ? [
                      // Top Action Buttons (Selection Mode)
                      _buildActionButton(
                          "Create Playlist",
                          const Icon(Icons.playlist_add,
                              color: Colors.black, size: 18),
                          _createPlaylist),
                      const SizedBox(width: 12),
                      _buildActionButton(
                          "Delete (${_selectedSongIds.length})",
                          const Icon(Icons.delete,
                              color: Colors.white, size: 18),
                          _deleteSelectedSongs,
                          isDestructive: true),
                      const SizedBox(width: 12),
                      _buildActionButton(
                          "Cancel",
                          const Icon(Icons.close,
                              color: Colors.white, size: 18), () {
                        setState(() {
                          _isSelectionMode = false;
                          _selectedSongIds.clear();
                        });
                      }, isCancel: true),
                    ]
                        : [
                      _buildFilterChip("Playlist"),
                      _buildFilterChip("Artist"),
                      _buildFilterChip("Ranked Songs"),

                      // Plus Button
                      GestureDetector(
                        onTap: () {
                          context.push('/import');
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            gradient: _appGradient,
                            shape: BoxShape.circle,
                          ),
                          child:
                          const Icon(Icons.add, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ---------------------------------------------
          // 2. BODY SECTION
          // ---------------------------------------------
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  // Platform Icons
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.white,
                        child: FaIcon(FontAwesomeIcons.spotify,
                            color: Colors.black, size: 20),
                      ),
                      const SizedBox(width: 10),
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.music_note,
                            color: Colors.black, size: 20),
                      ),
                      const Spacer(),
                      // Select All Toggle
                      if (_isSelectionMode) ...[
                        TextButton(
                          onPressed: () {
                            setState(() {
                              final allIds = currentSongsList.map((s) => s.id).toSet();
                              if (_selectedSongIds.length == allIds.length) {
                                _selectedSongIds.clear();
                                _isSelectionMode = false;
                              } else {
                                _selectedSongIds.addAll(allIds);
                              }
                            });
                          },
                          child: Text(
                            _selectedSongIds.length == currentSongsList.length
                                ? "Deselect All"
                                : "Select All",
                            style: const TextStyle(color: Color(0xFF99F5CD)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text("${_selectedSongIds.length} Selected",
                            style: TextStyle(color: Colors.grey[400])),
                      ],
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 3. Dynamic Song List from API
                  Expanded(
                    child: _buildSongsView(ref, libraryAsync),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      if (isLoading)
        Container(
          color: Colors.black.withOpacity(0.5),
          child: const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF9BF6AB)),
            ),
          ),
        ),
    ],
  ),
);
}

  Widget _buildActionButton(String label, Icon icon, VoidCallback onTap,
      {bool isDestructive = false, bool isCancel = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: (!isDestructive && !isCancel) ? _appGradient : null,
          color: isDestructive
              ? Colors.red.withOpacity(0.8)
              : isCancel
              ? Colors.grey[800]
              : null,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    color: (isDestructive || isCancel)
                        ? Colors.white
                        : Colors.black,
                    fontWeight: FontWeight.w600,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    bool isSelected = _selectedFilter == label;

    const Color headerGrey = Color(0xFF1C1C1E);

    if (isSelected) {
      // Selected: gradient background
      return GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilter = label;
          });
        },
        child: Container(
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            gradient: _appGradient,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      );
    } else {
      // Non-selected: gradient border
      return GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilter = label;
          });
        },
        child: Container(
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            gradient: _appGradient,
            borderRadius: BorderRadius.circular(30),
          ),
          padding: const EdgeInsets.all(1.5), // Border width
          child: Container(
            padding:
            const EdgeInsets.symmetric(horizontal: 18.5, vertical: 8.5),
            decoration: BoxDecoration(
              color: headerGrey,
              borderRadius: BorderRadius.circular(28.5),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _buildSongsView(WidgetRef ref, AsyncValue<List<Song>> libraryAsync) {
    if (_selectedFilter == 'Ranked Songs') {
      // Invert: worst at top, best (#1) at bottom — countdown style
      final rankedSongs = ref.watch(tournamentRankingsProvider).reversed.toList();
      return RefreshIndicator(
        color: const Color(0xFF9BF6AB),
        backgroundColor: const Color(0xFF1C1C1E),
        onRefresh: () async {
          ref.invalidate(tournamentRankingsProvider);
        },
        child: _buildSongList(rankedSongs,
            emptyMessage: "No ranked songs yet", rankOffset: rankedSongs.length),
      );
    }

    final importProgress = ref.watch(importProgressProvider);
    final isImporting = importProgress != null && importProgress['status'] == 'importing';

    if (isImporting) {
      return ListView.builder(
        itemCount: 10,
        itemBuilder: (context, index) => const SongTileShimmer(),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF9BF6AB),
      backgroundColor: const Color(0xFF1C1C1E),
      onRefresh: () async {
        ref.invalidate(musicLibraryProvider(null));
        ref.invalidate(musicLibraryProvider(_searchQuery));
        ref.invalidate(tournamentRankingsProvider);
      },
      child: libraryAsync.when(
        data: (songs) {
          List<Song> displayedSongs = List.from(songs);

          if (_selectedFilter == 'Artist') {
            // Sort by Artist
            displayedSongs.sort(
                (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
          } else {
            // Default: sort alphabetically by title
            displayedSongs.sort(
                (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
          }

          return _buildSongList(displayedSongs);
        },
        loading: () => ListView.builder(
          itemCount: 10,
          itemBuilder: (context, index) => const SongTileShimmer(),
        ),
        error: (e, s) => Center(
            child: Text("Error loading library",
                style: TextStyle(color: Colors.red))),
      ),
    );
  }

  Widget _buildSongList(List<Song> songs,
      {String emptyMessage = "No songs found", int? rankOffset}) {
    if (songs.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.2),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.music_note, size: 64, color: Colors.grey[700]),
                const SizedBox(height: 16),
                Text(emptyMessage,
                    style: TextStyle(color: Colors.grey[400], fontSize: 16)),
                const SizedBox(height: 8),
                Text("Pull down to refresh",
                    style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ],
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 250),
      itemCount: songs.length,
      itemBuilder: (context, index) {
        // rankOffset set for Ranked Songs (inverted): rank counts down from offset to 1
        final rank = _selectedFilter == 'Ranked Songs'
            ? (rankOffset != null ? rankOffset - index : index + 1)
            : null;
        return _buildSongTile(songs[index], rank: rank);
      },
    );
  }

  void _toggleSelection(int songId) {
    setState(() {
      if (_selectedSongIds.contains(songId)) {
        _selectedSongIds.remove(songId);
        if (_selectedSongIds.isEmpty) _isSelectionMode = false;
      } else {
        _selectedSongIds.add(songId);
      }
    });
  }

  Future<void> _deleteSelectedSongs() async {
    if (_selectedSongIds.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: Text("Delete Songs?",
            style: GoogleFonts.poppins(color: Colors.white)),
        content: Text(
            "Are you sure you want to delete ${_selectedSongIds.length} songs?",
            style: const TextStyle(color: Colors.grey)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      final success = await ref
          .read(musicActionProvider.notifier)
          .deleteSongs(_selectedSongIds.toList());
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text("Songs deleted")));
          setState(() {
            _isSelectionMode = false;
            _selectedSongIds.clear();
          });
          ref.invalidate(musicLibraryProvider(null));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Failed to delete songs")));
        }
      }
    }
  }

  Future<void> _createPlaylist() async {
    final TextEditingController nameController = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: Text("Create Playlist",
            style: GoogleFonts.poppins(color: Colors.white)),
        content: TextField(
          controller: nameController,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Playlist Name",
            hintStyle: TextStyle(color: Colors.grey),
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.grey)),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF99F5CD))),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () async {
                if (nameController.text.isNotEmpty) {
                  // Use the new PlaylistActionProvider
                  final success = await ref
                      .read(playlistActionProvider.notifier)
                      .createPlaylist(nameController.text,
                      songIds: _selectedSongIds.toList());
                  if (mounted) {
                    Navigator.pop(context);
                    if (success) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Playlist Created!")));
                      setState(() {
                        _isSelectionMode = false;
                        _selectedSongIds.clear();
                      });
                      // Refresh playlists
                      ref.invalidate(playlistsProvider);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text("Failed to create playlist")));
                    }
                  }
                }
              },
              child: const Text("Create",
                  style: TextStyle(color: Color(0xFF99F5CD)))),
        ],
      ),
    );
  }

  Future<void> _deleteSong(int songId) async {
    final success =
    await ref.read(musicActionProvider.notifier).deleteSong(songId);
    if (success) {
      ref.invalidate(
          musicLibraryProvider(_searchQuery)); // Refresh current list
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Song deleted")));
      }
    }
  }

  Widget _buildSongTile(Song song, {int? rank}) {
    bool isSelected = _selectedSongIds.contains(song.id);
    final favoritesAsync = ref.watch(favoritesProvider);
    final isFavorite =
        favoritesAsync.value?.any((s) => s.id == song.id) ?? false;

    return GestureDetector(
      onLongPress: () {
        setState(() {
          _isSelectionMode = true;
          _selectedSongIds.add(song.id);
        });
      },
      onTap: () {
        if (_isSelectionMode) {
          _toggleSelection(song.id);
        } else {
          // Get the current displayed songs based on filter
          final libraryAsync = ref.read(musicLibraryProvider(_searchQuery));
          libraryAsync.whenData((allSongs) {
            List<Song> displayedSongs = allSongs;
            PlaylistContext playlistContext = PlaylistContext.library;

            if (_selectedFilter == 'Favorites') {
              final favoritesAsync = ref.read(favoritesProvider);
              favoritesAsync.whenData((favSongs) {
                ref.read(playerProvider.notifier).playSong(
                  song,
                  playlist: favSongs,
                  context: PlaylistContext.favorites,
                );
              });
              context.push('/player');
              return;
            } else if (_selectedFilter == 'Spotify') {
              displayedSongs =
                  allSongs.where((s) => s.sourcePlatform == 'spotify').toList();
            } else if (_selectedFilter == 'Apple Music') {
              displayedSongs =
                  allSongs.where((s) => s.sourcePlatform == 'apple').toList();
            }

            // Play Song using PlayerProvider with playlist context
            ref.read(playerProvider.notifier).playSong(
              song,
              playlist: displayedSongs,
              context: playlistContext,
            );
          });
          context.push('/player');
        }
      },
      child: Container(
        color: isSelected ? Colors.white.withOpacity(0.1) : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
        margin: const EdgeInsets.only(bottom: 12.0),
        child: Row(
          children: [
            if (_isSelectionMode)
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Icon(
                  isSelected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: isSelected ? const Color(0xFF99F5CD) : Colors.grey,
                ),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: song.coverArtUrl ?? "",
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                httpHeaders: ApiConfig.getHeaders(song.coverArtUrl ?? ""),
                placeholder: (context, url) => const ShimmerLoading.rectangular(height: 60, width: 60),
                errorWidget: (context, url, error) => Container(
                    width: 60,
                    height: 60,
                    color: Colors.grey[800],
                    child: const Icon(Icons.music_note, color: Colors.white)),
              ),
            ),
            if (rank != null)
              Padding(
                padding: const EdgeInsets.only(left: 16.0, right: 8.0),
                child: Text(
                  '${rank}',
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          song.title,
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    song.artist,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!_isSelectionMode) ...[
              // Favorite Icon Removed

              PopupMenuButton(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                color: const Color(0xFF1C1C1E),
                onSelected: (value) async {
                  if (value == 'review') {
                    showDialog(
                      context: context,
                      builder: (context) => SongReviewDialog(song: song),
                    );
                  } else if (value == 'delete') {
                    _deleteSong(song.id);
                  } else if (value == 'add_to_playlist') {
                    showDialog(
                      context: context,
                      builder: (context) =>
                          AddToPlaylistDialog(songId: song.id),
                    );
                  } else if (value == 'toggle_favorite') {
                    ref
                        .read(musicActionProvider.notifier)
                        .toggleFavorite(song.id);
                  }
                },
                itemBuilder: (context) => [
                  if (isFavorite)
                    const PopupMenuItem(
                      value: 'toggle_favorite',
                      child: Row(
                        children: [
                          Icon(Icons.favorite_border,
                              color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Text("Remove from Ranked Songs",
                              style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'review',
                    child: Row(
                      children: [
                        Icon(Icons.star, color: Color(0xFFFFD700), size: 20),
                        SizedBox(width: 8),
                        Text("Review Song",
                            style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'add_to_playlist',
                    child: Row(
                      children: [
                        Icon(Icons.playlist_add, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text("Add to Playlist",
                            style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, color: Colors.red, size: 20),
                        SizedBox(width: 8),
                        Text("Delete", style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
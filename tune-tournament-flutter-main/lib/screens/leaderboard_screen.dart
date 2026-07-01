import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'dart:ui';
import '../providers/music_provider.dart';
import '../providers/player_provider.dart';
import '../models/song.dart';
import '../widgets/song_review_dialog.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/tournament_provider.dart';
import '../widgets/shimmer_loading.dart';
import '../utils/api/api_config.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  // Brand Colors
  final Color _bgBlack = const Color(0xFF000000);
  final Color _cardDark = const Color(0xFF1C1C1E);
  final Color _accentGreen = const Color(0xFF99F5CD);
  final Color _darkGreenShadow = const Color(0xFF2F4F4F);

  // Gradient for buttons
  static const LinearGradient _appGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF9BF6AB), Color(0xFFA8F7FA)],
  );

  // Sort/view filter
  String _selectedFilter = 'Ranked Songs';
  final List<String> _filters = ['Ranked Songs', 'Top Rated', 'Most Reviewed', 'Most Played'];

  // Advanced filters (only applied when _selectedFilter == 'Ranked Songs')
  String? _secondarySort; // e.g. "Artist", "Genre", "Song Year"
  int? _filterCount;     // null = All, or one of [25, 50, 100, 250, 500, 1000]

  static const List<int> _countOptions = [25, 50, 100, 250, 500, 1000];

  double? _draggingValue;



  List<Song> _applyAdvancedFilters(List<Song> songs) {
    var filtered = songs;
    if (_filterCount != null) {
      filtered = filtered.take(_filterCount!).toList();
    }
    if (_secondarySort == 'Artist') {
      filtered = List.from(filtered)..sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
    } else if (_secondarySort == 'Genre') {
      filtered = List.from(filtered)..sort((a, b) => a.genre.toLowerCase().compareTo(b.genre.toLowerCase()));
    } else if (_secondarySort == 'Song Year') {
      filtered = List.from(filtered)..sort((a, b) => a.year.compareTo(b.year));
    }
    return filtered;
  }

  bool get _hasActiveAdvancedFilters =>
      _secondarySort != null || _filterCount != null;

  void _playSong(Song song, List<Song> playlist) {
    print('🎵 Attempting to play song from leaderboard...');
    print('✅ Song: ${song.title} by ${song.artist}');
    
    ref.read(playerProvider.notifier).playSong(
      song,
      playlist: playlist,
      context: PlaylistContext.top10,
    );
     
    print('🎶 Player.playSong() called');
  }



  @override
  Widget build(BuildContext context) {
    // Determine sort based on filter
    String sortBy = 'play_count';
    if (_selectedFilter == 'Top Rated') sortBy = 'rating';
    else if (_selectedFilter == 'Most Reviewed') sortBy = 'reviews';
    else if (_selectedFilter == 'Ranked Songs') sortBy = 'elo';
    
    // 1. Fixed Global Top 10 (Using our multi-factor rank)
    final localRankings = ref.watch(tournamentRankingsProvider);
    final top10Async = AsyncValue.data(localRankings.take(10).toList());
    
    // 2. Filtered Ranked Songs
    AsyncValue<List<Song>> rankedSongsAsync;
    if (_selectedFilter == 'Ranked Songs') {
      final localRankings = ref.watch(tournamentRankingsProvider);
      rankedSongsAsync = AsyncValue.data(localRankings);
    } else {
      rankedSongsAsync = ref.watch(leaderboardProvider('user|$sortBy'));
    }

    // Extract the full ranked list for deriving filter options and applying filters
    final allRankedSongs = rankedSongsAsync.maybeWhen(
      data: (s) => s,
      orElse: () => <Song>[],
    );
    
    final playerState = ref.watch(playerProvider);

    return Scaffold(
      backgroundColor: _bgBlack,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(context),
            _buildHeaderText(),

            // Featured Hero Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: rankedSongsAsync.when(
                  data: (songs) {
                    if (songs.isEmpty) return _buildEmptyHeroCard();
                    final featuredItem = playerState.currentSong != null
                        ? _findItemBySong(songs, playerState.currentSong!)
                        : songs.first;
                    return _buildHeroCard(
                      context,
                      ref,
                      featuredItem ?? songs.first,
                      playerState,
                      songs, // Pass playlist
                    );
                  },
                  loading: () => _buildLoadingHeroCard(),
                  error: (e, s) => _buildErrorHeroCard(),
                ),
              ),
            ),

            // Top 10 Section Header
            _buildTop10Header(),

            // Top 10 List (Always global elo)
            SliverToBoxAdapter(
                child: SizedBox(
                  height: 222,
                  child: top10Async.when(
                    data: (songs) => _buildTop10List(songs),
                    loading: () => ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: 5,
                      itemBuilder: (context, index) => Container(
                        width: 172,
                        margin: const EdgeInsets.only(right: 6),
                        child: const ShimmerLoading.rectangular(height: 222),
                      ),
                    ),
                    error: (e, s) => const SizedBox(),
                  ),
                ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),

            // Ranked Songs Header
            _buildRankedSongsHeader(),

            // Filter Chips
            _buildFilterRow(),

            // Advanced filters (artist / genre / decade / count) — Ranked Songs only
            if (_selectedFilter == 'Ranked Songs' && allRankedSongs.isNotEmpty)
              _buildAdvancedFilterBar(allRankedSongs),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // Ranked Songs grid using SliverGrid
            rankedSongsAsync.when(
              data: (songs) {
                // For 'Ranked Songs': best song is at index 0 (position 1).
                // Apply count filter FIRST (on best→worst order), THEN reverse
                // so the grid shows worst→best with #1 at the very bottom —
                // matching the Library screen countdown style.
                var displaySongs = songs;
                if (_selectedFilter == 'Ranked Songs') {
                  displaySongs = _applyAdvancedFilters(songs);
                  if (_secondarySort == null) {
                    // Now reverse: worst at top, #1 at bottom
                    displaySongs = displaySongs.reversed.toList();
                  }
                }
                return _buildSongsSliverGrid(displaySongs, songs);
              },
              loading: () => SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 2.5,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: 6,
                  itemBuilder: (context, index) => const ShimmerLoading.rectangular(height: 50),
                ),
              ),
              error: (e, s) => const SliverToBoxAdapter(child: SizedBox()),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }



  Song? _findItemBySong(List<Song> songs, Song currentSong) {
    try {
      return songs.firstWhere(
        (song) => song.id == currentSong.id || song.title == currentSong.title,
      );
    } catch (e) {
      return null;
    }
  }

  // ==================== APP BAR ====================
  SliverAppBar _buildAppBar(BuildContext context) {
    return SliverAppBar(
      backgroundColor: _bgBlack,
      elevation: 0,
      pinned: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new,
            color: Colors.white, size: 20),
        onPressed: () => context.pop(),
      ),
      actions: [
        GestureDetector(
          onTap: () => context.push('/search'),
          child: Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.search, color: Colors.white, size: 20),
          ),
        ),
      ],
    );
  }

  // ==================== HEADER TEXT ====================
  SliverToBoxAdapter _buildHeaderText() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "TuneTournament:",
              style: GoogleFonts.poppins(
                color: _accentGreen,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                height: 1.2,
              ),
            ),
            Text(
              "Every beat is a fight!",
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== HERO CARD ====================
  Widget _buildHeroCard(
      BuildContext context,
      WidgetRef ref,
      Song song,
      PlayerState playerState,
      List<Song> playlist,
      ) {
    final isCurrentSong = playerState.currentSong?.id == song.id;
    final isPlaying = isCurrentSong && playerState.isPlaying;

    final progress = isCurrentSong ? playerState.progress : 0.0;
    
    // Use actual audio duration from player, fallback to metadata
    final actualDuration = isCurrentSong ? playerState.duration : null;
    final durationMs = actualDuration?.inMilliseconds ?? song.durationMs;
    final currentMs = (progress * durationMs).toInt();

    const double buttonWidth = 98;
    const double buttonHeight = 29;
    const double notchWidth = 220;
    const double notchHeight = 40;

    return Container(
      height: 298,
      width: 412,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: _cardDark,
        image: song.coverArtUrl?.isNotEmpty == true
            ? DecorationImage(
          image: NetworkImage(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)),
          fit: BoxFit.cover,
        )
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            // Gradient Overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.2),
                    Colors.black.withOpacity(0.5),
                    Colors.black.withOpacity(0.9),
                  ],
                  stops: const [0.0, 0.6, 1.0],
                ),
              ),
            ),

            // Black Notch with Button
            Align(
              alignment: Alignment.topCenter,
              child: CustomPaint(
                painter: NotchPainter(
                  notchWidth: notchWidth,
                  notchHeight: notchHeight,
                ),
                child: Container(
                  width: notchWidth,
                  height: notchHeight,
                  alignment: Alignment.center,
                  child: Container(
                    width: buttonWidth,
                    height: buttonHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF9BF6AB), Color(0xFF96DFE2)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(19),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                      ],
                    ),
                    child: Text(
                      "Latest Hits!",
                      style: GoogleFonts.poppins(
                        color: Colors.black,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Green "+" Button
            Positioned(
              top: 0,
              right: 10,
              child: GestureDetector(
                onTap: () {
                  final currentSong = ref.read(playerProvider).currentSong;
                  if (currentSong != null) {
                    context.push('/dual-comparison?songId=${currentSong.id}');
                  } else {
                    context.push('/dual-comparison');
                  }
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _accentGreen,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: const Icon(Icons.add, color: Colors.black, size: 24),
                ),
              ),
            ),

            // Main Content
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Artist Name Capsule
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        song.artist,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Song Title
                    Text(
                      song.title,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 6),
                    // Rating and Stats
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 18),
                        const SizedBox(width: 4),
                        Text(
                          song.averageRating.toStringAsFixed(1),
                          style: GoogleFonts.poppins(
                            color: const Color(0xFFFFD700),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Icon(Icons.play_arrow_rounded, color: Colors.grey[400], size: 16),
                        const SizedBox(width: 4),
                        Text(
                          "${song.playCount}",
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 15),
                        Icon(Icons.emoji_events_rounded, color: Colors.amber[600], size: 16),
                        const SizedBox(width: 4),
                        Text(
                          "${(ref.watch(comparisonWinsProvider)[song.id] ?? 0) > song.comparisonWins ? (ref.watch(comparisonWinsProvider)[song.id] ?? 0) : song.comparisonWins}",
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    
                    // Optimized Hero Player Controls
                    HeroPlayerControls(song: song, playlist: playlist),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== HERO HELPERS ====================
  Widget _buildEmptyHeroCard() {
    return Container(
      height: 298,
      width: 412,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: _appGradient,
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emoji_events, size: 48, color: Colors.black54),
            const SizedBox(height: 12),
            Text(
              "Start ranking songs\nto see your leaderboard!",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                  color: Colors.black87,
                  fontSize: 16,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingHeroCard() {
    return Container(
      height: 298,
      width: 412,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: _cardDark,
      ),
      child: Center(child: CircularProgressIndicator(color: _accentGreen)),
    );
  }

  Widget _buildErrorHeroCard() {
    return Container(
      height: 298,
      width: 412,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: _cardDark,
      ),
      child: const Center(
          child: Icon(Icons.error_outline, color: Colors.red, size: 40)),
    );
  }

  // ==================== TOP 10 SECTION HEADER ====================
  SliverToBoxAdapter _buildTop10Header() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(left: 20, top: 24, bottom: 16),
        child: RichText(
          text: TextSpan(
            text: "Global Top ",
            style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600),
            children: [
              TextSpan(
                  text: "10",
                  style: GoogleFonts.poppins(color: _accentGreen)),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== RANKED SONGS HEADER ====================
  SliverToBoxAdapter _buildRankedSongsHeader() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Text(
              "Ranked",
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              "Songs",
              style: GoogleFonts.poppins(
                color: _accentGreen,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== FILTER ROW ====================
  SliverToBoxAdapter _buildFilterRow() {
    return SliverToBoxAdapter(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Row(
          children: _filters.map((filter) {
            final isSelected = _selectedFilter == filter;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? _accentGreen : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? Colors.transparent : Colors.white.withOpacity(0.1),
                    ),
                  ),
                  child: Text(
                    filter,
                    style: GoogleFonts.poppins(
                      color: isSelected ? Colors.black : Colors.white.withOpacity(0.7),
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==================== ADVANCED FILTER BAR ====================
  SliverToBoxAdapter _buildAdvancedFilterBar(List<Song> allSongs) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Count toggle chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                _buildCountChip('All', _filterCount == null, () => setState(() => _filterCount = null)),
                const SizedBox(width: 6),
                ..._countOptions.map((n) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _buildCountChip('Top $n', _filterCount == n, () => setState(() => _filterCount = n)),
                )),
              ],
            ),
          ),

          // Row 2: Secondary Sort dropdown + Clear
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                _buildDropdownChip(
                  'Sort by',
                  _secondarySort,
                  ['Artist', 'Genre', 'Song Year'],
                  (v) => setState(() => _secondarySort = v),
                ),
                if (_hasActiveAdvancedFilters) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() {
                      _secondarySort = null;
                      _filterCount = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.close, size: 12, color: Colors.red),
                          const SizedBox(width: 4),
                          Text('Clear', style: GoogleFonts.poppins(
                              color: Colors.red, fontSize: 11, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _accentGreen : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? Colors.transparent : Colors.white.withOpacity(0.12),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            color: active ? Colors.black : Colors.white70,
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownChip(
      String label, String? value, List<String> options, void Function(String?) onSelected) {
    final isActive = value != null;
    return PopupMenuButton<String>(
      color: const Color(0xFF1C1C1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (val) => setState(() => onSelected(val.isEmpty ? null : val)),
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: '',
          child: Text('Ranked Order', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 13)),
        ),
        ...options.map((opt) => PopupMenuItem(
          value: opt,
          child: Text(
            opt,
            style: GoogleFonts.poppins(
              color: value == opt ? _accentGreen : Colors.white,
              fontSize: 13,
            ),
          ),
        )),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? _accentGreen : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive ? Colors.transparent : Colors.white.withOpacity(0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value ?? label,
              style: GoogleFonts.poppins(
                color: isActive ? Colors.black : Colors.white70,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down,
                size: 14, color: isActive ? Colors.black : Colors.white54),
          ],
        ),
      ),
    );
  }

  // ==================== TOP 10 LIST ====================
  Widget _buildTop10List(List<Song> songs) {
    if (songs.isEmpty) return const SizedBox();
    final top10 = songs.take(10).toList();

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: top10.length,
      itemBuilder: (context, index) {
        final song = top10[index];
        final title = song.title;
        final imageUrl = song.coverArtUrl ?? '';

        return Container(
          width: 172,
          height: 222,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: _cardDark,
            image: imageUrl.isNotEmpty
                ? DecorationImage(
              image: CachedNetworkImageProvider(imageUrl, headers: ApiConfig.getHeaders(imageUrl)),
              fit: BoxFit.cover,
            )
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                // Dark gradient overlay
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

                // Song name and Stats
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 12),
                            const SizedBox(width: 2),
                            Text(song.averageRating.toStringAsFixed(1), style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                            const SizedBox(width: 8),
                            Icon(Icons.play_arrow_rounded, size: 12, color: Colors.grey[400]),
                            const SizedBox(width: 2),
                            Text("${song.playCount}", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 10)),
                            const SizedBox(width: 8),
                            Icon(Icons.emoji_events_rounded, size: 12, color: Colors.amber[600]),
                            const SizedBox(width: 2),
                            Text("${ref.watch(comparisonWinsProvider)[song.id] ?? song.comparisonWins}", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 10)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Placeholder icon if no image
                if (imageUrl.isEmpty)
                  const Center(
                    child:
                    Icon(Icons.music_note, size: 40, color: Colors.white24),
                  ),

                // Listen button at bottom
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: GestureDetector(
                    onTap: () => _playSong(song, songs),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        gradient: _appGradient,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Center(
                        child: Text(
                          "Listen",
                          style: GoogleFonts.poppins(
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
    );
  }



  String _formatDurationFromMs(int milliseconds) {
    final seconds = (milliseconds / 1000).round();
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Widget _buildSongsSliverGrid(List<Song> songs, [List<Song>? fullRankedList]) {
    if (songs.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.music_off, size: 48, color: Colors.grey[700]),
                const SizedBox(height: 12),
                Text(
                  "No songs found for this filter",
                  style: TextStyle(color: Colors.grey[400], fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      );
    }



    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 2.5,
          crossAxisSpacing: 10,
          mainAxisSpacing: 16,
        ),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];
          // Use absolute rank from the original fullRankedList
          final rank = _selectedFilter == 'Ranked Songs'
              ? (fullRankedList != null ? fullRankedList.indexOf(song) + 1 : null)
              : null;
          return _SongGridItem(
            song: song,
            playlist: songs,
            selectedFilter: _selectedFilter,
            accentGreen: _accentGreen,
            rank: rank,
            onPlay: (s, p) => _playSong(s, p),
          );
        },
      ),
    );
  }

  String _getSubtitleText(Song song) {
    return song.artist;
  }
}

// ==================== OPTIMIZED HERO CONTROLS ====================
class HeroPlayerControls extends ConsumerStatefulWidget {
  final Song song;
  final List<Song> playlist;

  const HeroPlayerControls({super.key, required this.song, required this.playlist});

  @override
  ConsumerState<HeroPlayerControls> createState() => _HeroPlayerControlsState();
}

class _HeroPlayerControlsState extends ConsumerState<HeroPlayerControls> {
  double? _draggingValue;
  final Color _accentGreen = const Color(0xFF99F5CD);
  final Color _darkGreenShadow = const Color(0xFF2F4F4F);

  String _formatDurationFromMs(int milliseconds) {
    final seconds = (milliseconds / 1000).round();
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerProvider);
    final isCurrentSong = playerState.currentSong?.id == widget.song.id;
    final isPlaying = isCurrentSong && playerState.isPlaying;
    final progress = isCurrentSong ? playerState.progress : 0.0;
    
    final actualDuration = isCurrentSong ? playerState.duration : null;
    final durationMs = actualDuration?.inMilliseconds ?? widget.song.durationMs;
    final currentMs = (progress * durationMs).toInt();

    return Column(
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 2,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, elevation: 0),
            overlayShape: SliderComponentShape.noOverlay,
            activeTrackColor: Colors.white,
            inactiveTrackColor: Colors.white.withOpacity(0.3),
            thumbColor: Colors.white,
          ),
          child: Slider(
            value: _draggingValue ?? progress.clamp(0.0, 1.0),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatDurationFromMs(currentMs),
                style: GoogleFonts.poppins(color: Colors.white70, fontSize: 11),
              ),
              Text(
                _formatDurationFromMs(durationMs),
                style: GoogleFonts.poppins(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).toggleShuffle(),
              child: Icon(
                Icons.shuffle,
                color: playerState.isShuffled ? _accentGreen : Colors.white,
                size: 20,
              ),
            ),
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).seekBackward(10),
              child: const Icon(Icons.replay_10_rounded, color: Colors.white70, size: 24),
            ),
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).playPrevious(),
              child: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 32),
            ),
            GestureDetector(
              onTap: () {
                if (isCurrentSong) {
                  ref.read(playerProvider.notifier).togglePlay();
                } else {
                  ref.read(playerProvider.notifier).playSong(widget.song, playlist: widget.playlist, context: PlaylistContext.top10);
                }
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!isPlaying)
                    Transform.translate(
                      offset: const Offset(2, 3),
                      child: Icon(Icons.play_arrow_rounded, color: _darkGreenShadow, size: 55),
                    ),
                  Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 55,
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).playNext(),
              child: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 32),
            ),
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).seekForward(10),
              child: const Icon(Icons.forward_10_rounded, color: Colors.white70, size: 24),
            ),
            const SizedBox(width: 30),
            GestureDetector(
              onTap: () => ref.read(playerProvider.notifier).toggleRepeat(),
              child: Icon(
                playerState.repeatMode == PlayerRepeatMode.one ? Icons.repeat_one : Icons.repeat,
                color: playerState.repeatMode != PlayerRepeatMode.off ? _accentGreen : Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ==================== SONG GRID ITEM ====================
class _SongGridItem extends ConsumerWidget {
  final Song song;
  final List<Song> playlist;
  final String selectedFilter;
  final Color accentGreen;
  final int? rank;
  final Function(Song, List<Song>) onPlay;

  const _SongGridItem({
    required this.song,
    required this.playlist,
    required this.selectedFilter,
    required this.accentGreen,
    this.rank,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSongId = ref.watch(playerProvider.select((s) => s.currentSong?.id));
    final isCurrentlyPlaying = currentSongId == song.id;
    
    // Merge local wins with backend wins to ensure UI updates immediately
    final localWinMap = ref.watch(comparisonWinsProvider);
    final localWins = localWinMap[song.id] ?? 0;
    final displayWins = (localWins > song.comparisonWins) ? localWins : song.comparisonWins;

    return GestureDetector(
      onTap: () => onPlay(song, playlist),
      child: Row(
        children: [
          // Rank badge (only in Ranked Songs mode)
          if (rank != null)
            SizedBox(
              width: 26,
              child: Text(
                '$rank',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: rank! <= 3
                      ? const Color(0xFFFFD700)
                      : Colors.white54,
                  fontSize: rank! <= 3 ? 11 : 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFF1C1C1E),
              image: song.coverArtUrl?.isNotEmpty == true
                  ? DecorationImage(
                      image: NetworkImage(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)),
                      fit: BoxFit.cover)
                  : null),
            child: song.coverArtUrl?.isNotEmpty != true
                ? const Icon(Icons.music_note, color: Colors.white54, size: 20)
                : null),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isCurrentlyPlaying)
                  Text("Playing...", style: TextStyle(color: accentGreen, fontSize: 8)),
                Text(song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
                Text(song.artist, style: GoogleFonts.poppins(color: Colors.grey, fontSize: 9)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 10),
                    const SizedBox(width: 2),
                    Text(
                      song.averageRating.toStringAsFixed(1),
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.play_arrow_rounded, size: 10, color: Colors.grey[600]),
                    const SizedBox(width: 2),
                    Text("${song.playCount}", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 10)),
                    const SizedBox(width: 6),
                    Icon(Icons.emoji_events_rounded, size: 10, color: Colors.amber[600]),
                    const SizedBox(width: 2),
                    Text("$displayWins", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 10)),
                  ],
                ),
              ],
            )),
        ],
      ),
    );
  }
}

// ==================== CUSTOM PAINTER FOR BLACK NOTCH ====================
class NotchPainter extends CustomPainter {
  final double notchWidth;
  final double notchHeight;

  const NotchPainter({
    this.notchWidth = 220,
    this.notchHeight = 40,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    final path = Path();

    final double c = size.width / 2;
    final double h = size.height;
    final double w = size.width;

    path.moveTo(0, 0);
    path.lineTo(c - 85, 0);
    path.cubicTo(c - 75, 0, c - 72, 2, c - 68, 12);
    path.lineTo(c - 64, h - 12);
    path.cubicTo(c - 62, h - 2, c - 60, h, c - 54, h);
    path.lineTo(c + 54, h);
    path.cubicTo(c + 60, h, c + 62, h - 2, c + 64, h - 12);
    path.lineTo(c + 68, 12);
    path.cubicTo(c + 72, 2, c + 75, 0, c + 85, 0);
    path.lineTo(w, 0);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant NotchPainter oldDelegate) {
    return oldDelegate.notchWidth != notchWidth ||
        oldDelegate.notchHeight != notchHeight;
  }
}
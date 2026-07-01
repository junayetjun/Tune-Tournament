import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/music_provider.dart';
import '../providers/player_provider.dart';
import '../models/song.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/shimmer_loading.dart';
import '../utils/api/api_config.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // ---------------------------------------------
  // GRADIENT DEFINITIONS
  // ---------------------------------------------

  // Top Vocalist Gradient 1 (Odd cards) - Top Left to Bottom Right
  static const LinearGradient kVocalistGradient1 = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF9BF6AB), // 0%
      Color(0xFF96DFE2), // 100%
    ],
  );

  // Top Vocalist Gradient 2 (Even cards) - Top Left to Bottom Right
  static const LinearGradient kVocalistGradient2 = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF96DFE2), // 0%
      Color(0xFF9BF6AB), // 100%
    ],
  );

  // Start Browsing Categories Gradient - Left to Right
  static const LinearGradient kBrowsingGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF9BF6AB), // 0%
      Color(0xFFA8F7FA), // 100%
    ],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Helper to trigger search
  void _triggerSearch(String query) {
    setState(() {
      _searchQuery = query;
      _searchController.text = query;
    });
  }

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------
    // DESIGN SPECIFIC COLORS & DIMENSIONS
    // ---------------------------------------------
    const Color kMintGreen = Color(0xFF99F5CD);
    const Color kSearchBarBg = Color(0xFF232329);
    const Color kHeaderBg = Color(0xFF191919);
    const Color kBackground = Colors.black;

    // Layout Constants
    const double kSearchBarHeight = 58.28;
    final BorderRadius kSearchBarRadius = BorderRadius.circular(31.08);
    const double kSidePadding = 24.0;

    // Data Providers
    final searchResults = _searchQuery.isNotEmpty
        ? ref.watch(musicLibraryProvider(_searchQuery))
        : const AsyncValue.data(<Song>[]);

    final libraryAsync = ref.watch(musicLibraryProvider(null));
    final favoritesAsync = ref.watch(favoritesProvider);

    return Scaffold(
      backgroundColor: kBackground,
      body: Column(
        children: [
          // ---------------------------------------------
          // 1. HEADER SECTION
          // ---------------------------------------------
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 24,
                bottom: 28,
                left: kSidePadding,
                right: kSidePadding),
            decoration: const BoxDecoration(
              color: kHeaderBg,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // ---------------------------------------------
                // SEARCH BAR
                // ---------------------------------------------
                SizedBox(
                  height: kSearchBarHeight,
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontFamily: 'Lugfa',
                    ),
                    textAlignVertical: TextAlignVertical.center,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: kSearchBarBg,
                      hintText: "What do you want to listen to?",
                      hintStyle: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 13,
                        fontFamily: 'Lugfa',
                      ),
                      suffixIcon: const Padding(
                        padding:
                        EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                        child: Icon(Icons.search, color: kMintGreen, size: 26),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: kSearchBarRadius,
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: kSearchBarRadius,
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: kSearchBarRadius,
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                if (_searchQuery.isEmpty) ...[
                  const SizedBox(height: 32),
                  _buildRichTitle("Start", "Browsing"),
                ],
              ],
            ),
          ),

          // ---------------------------------------------
          // 2. SCROLLABLE BODY
          // ---------------------------------------------
          Expanded(
            child: _searchQuery.isNotEmpty
                ? _buildSearchResults(searchResults)
                : SingleChildScrollView(
              padding: const EdgeInsets.only(
                  top: 24, bottom: 250), // INCREASED BOTTOM PADDING
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Start Browsing List ---
                  _buildStartBrowsingList(kSidePadding),

                  const SizedBox(height: 32),

                  // --- Top Vocalists ---
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: kSidePadding),
                    child: _buildRichTitle("Top", "Vocalists"),
                  ),
                  const SizedBox(height: 16),
                  libraryAsync.when(
                    data: (songs) =>
                        _buildTopVocalists2Rows(songs, kSidePadding),
                    loading: () => const SizedBox(height: 286),
                    error: (e, s) => const SizedBox(),
                  ),

                  const SizedBox(height: 32),

                  // --- Your Favorites ---
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: kSidePadding),
                    child: _buildRichTitle("Your", "Favorites"),
                  ),
                  const SizedBox(height: 16),
                  favoritesAsync.when(
                    data: (songs) =>
                        _buildFavorites(songs, kSidePadding),
                    loading: () => const SizedBox(),
                    error: (e, s) => const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRichTitle(String boldText, String normalText) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: "$boldText ",
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontFamily: 'Lugfa',
            ),
          ),
          TextSpan(
            text: normalText,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: Colors.grey.shade600,
              fontFamily: 'Lugfa',
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // 1. START BROWSING LIST (With Gradient Pills)
  // ---------------------------------------------
  Widget _buildStartBrowsingList(double padding) {
    final categories = [
      {
        'title': 'Music',
        'image': 'assets/images/music.png',
        'query': 'Music',
      },
      {
        'title': 'Podcasts',
        'image': 'assets/images/podcast.png',
        'query': 'Podcast',
      },
      {
        'title': 'Live Events',
        'image': 'assets/images/life_event.png',
        'query': 'Live Event',
      },
    ];

    return SizedBox(
      height: 160.94,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: padding),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];

          return GestureDetector(
            onTap: () => _triggerSearch(cat['query'] as String),
            child: Container(
              width: 127.7,
              height: 160.94,
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13.05),
                image: DecorationImage(
                  image: AssetImage(cat['image'] as String),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                      Colors.black.withOpacity(0.1), BlendMode.darken),
                ),
                color: const Color(0xFF1C1C1E),
              ),
              child: Stack(
                children: [
                  Positioned(
                    bottom: 16,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: kBrowsingGradient,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          cat['title'] as String,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Lugfa',
                          ),
                          maxLines: 1,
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

  // ---------------------------------------------
  // 2. TOP VOCALISTS (2 ROWS, Alternating Gradients)
  // ---------------------------------------------
  Widget _buildTopVocalists2Rows(List<Song> songs, double padding) {
    // 1. Deduplicate artists: Keep only the first song for each artist
    final seenArtists = <String>{};
    final uniqueArtists =
    songs.where((song) => seenArtists.add(song.artist)).toList();

    if (uniqueArtists.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: const Text("No vocalists found",
            style: TextStyle(color: Colors.grey, fontFamily: 'Lugfa')),
      );
    }

    // Number of columns needed (2 items per column)
    final int columnCount = (uniqueArtists.length / 2).ceil();

    // Total Height calculation: Row 1 (137) + Gap (12) + Row 2 (137) = 286
    const double totalHeight = 286.0;

    return SizedBox(
      height: totalHeight,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(right: padding),
        itemCount: columnCount,
        itemBuilder: (context, index) {
          final int firstSongIndex = index * 2;
          final int secondSongIndex = index * 2 + 1;

          final song1 = uniqueArtists[firstSongIndex];
          final song2 = (secondSongIndex < uniqueArtists.length)
              ? uniqueArtists[secondSongIndex]
              : null;

          // Alternate gradients: Odd (index 0, 2, 4...) gets Gradient1, Even (index 1, 3, 5...) gets Gradient2
          final gradient1 =
          index % 2 == 0 ? kVocalistGradient1 : kVocalistGradient2;
          final gradient2 =
          index % 2 == 0 ? kVocalistGradient2 : kVocalistGradient1;

          return Container(
            margin: EdgeInsets.only(left: index == 0 ? padding : 0, right: 12),
            width: 302,
            child: Column(
              children: [
                // ROW 1 ITEM
                Expanded(
                  child: GestureDetector(
                    onTap: () => _triggerSearch(song1.artist),
                    child: _buildVocalistCard(
                      title: song1.artist,
                      subtitle: "Artist",
                      gradient: gradient1,
                      imageUrl: song1.coverArtUrl,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ROW 2 ITEM (If exists)
                if (song2 != null)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _triggerSearch(song2.artist),
                      child: _buildVocalistCard(
                        title: song2.artist,
                        subtitle: "Artist",
                        gradient: gradient2,
                        imageUrl: song2.coverArtUrl,
                      ),
                    ),
                  )
                else
                  const Spacer(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVocalistCard({
    required String title,
    required String subtitle,
    required LinearGradient gradient,
    String? imageUrl,
  }) {
    return Container(
      width: 302,
      height: 137,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          // Background Image (Right aligned circle cutout style)
          if (imageUrl != null)
            Positioned(
              right: -20,
              bottom: -20,
              top: 0,
              width: 150,
              child: Opacity(
                opacity: 0.9,
                child: Container(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: CachedNetworkImageProvider(imageUrl,
                          headers: ApiConfig.getHeaders(imageUrl)),
                      fit: BoxFit.cover,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),

          // Gradient Overlay for text readability
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                stops: const [0.4, 1.0],
                colors: [
                  gradient.colors.first,
                  gradient.colors.last.withOpacity(0.1),
                ],
              ),
            ),
          ),

          // Text Content
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      fontFamily: 'Lugfa',
                      shadows: [
                        Shadow(
                            blurRadius: 4,
                            color: Colors.black26,
                            offset: Offset(1, 1))
                      ]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Lugfa',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------
  // 3. YOUR FAVORITES (W: 92, H: 92, Circle Shape, Gap: 9)
  // ---------------------------------------------
  Widget _buildFavorites(List<Song> songs, double padding) {
    if (songs.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(left: padding),
        child: const Text("No favorites yet",
            style: TextStyle(color: Colors.grey, fontFamily: 'Lugfa')),
      );
    }

    return SizedBox(
      height: 92,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: padding),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];
          return GestureDetector(
            onTap: () {
              ref
                  .read(playerProvider.notifier)
                  .playSong(song, playlist: songs);
              context.push('/player');
            },
            child: Container(
              width: 92,
              height: 92,
              margin: const EdgeInsets.only(right: 9),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                image: song.coverArtUrl != null
                    ? DecorationImage(
                  image: CachedNetworkImageProvider(song.coverArtUrl!,
                      headers: ApiConfig.getHeaders(song.coverArtUrl!)),
                  fit: BoxFit.cover,
                )
                    : null,
                color: const Color(0xFF1C1C1E),
                border:
                Border.all(color: Colors.white.withOpacity(0.1), width: 1),
              ),
              child: song.coverArtUrl == null
                  ? const Icon(Icons.music_note,
                  color: Colors.white54, size: 36)
                  : null,
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------
  // SEARCH RESULTS LIST
  // ---------------------------------------------
  Widget _buildSearchResults(AsyncValue<List<Song>> searchResults) {
    final playerState = ref.watch(playerProvider);

    return searchResults.when(
      data: (songs) {
        if (songs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  "No results found",
                  style: TextStyle(
                      color: Colors.grey, fontSize: 16, fontFamily: 'Lugfa'),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.only(
              left: 24,
              right: 24,
              top: 20,
              bottom: 250), // INCREASED BOTTOM PADDING
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            final isPlaying =
                playerState.isPlaying && playerState.currentSong?.id == song.id;

            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: song.coverArtUrl != null
                    ? CachedNetworkImage(
                  imageUrl: song.coverArtUrl!,
                  httpHeaders: ApiConfig.getHeaders(song.coverArtUrl!),
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => const ShimmerLoading.rectangular(width: 50, height: 50),
                  errorWidget: (c, url, e) => Container(
                      width: 50, height: 50, color: Colors.grey.shade800),
                )
                    : Container(
                    width: 50, height: 50, color: Colors.grey.shade800),
              ),
              title: Text(
                song.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  fontFamily: 'Lugfa',
                ),
                maxLines: 1,
              ),
              subtitle: Text(
                song.artist,
                style: const TextStyle(
                    color: Colors.grey, fontSize: 12, fontFamily: 'Lugfa'),
              ),
              onTap: () {
                ref
                    .read(playerProvider.notifier)
                    .playSong(song, playlist: songs);
                context.push('/player');
              },
              trailing: isPlaying
                  ? const Icon(Icons.graphic_eq, color: Color(0xFF99F5CD))
                  : null,
            );
          },
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        itemCount: 8,
        itemBuilder: (context, index) => const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: SongTileShimmer(),
        ),
      ),
      error: (e, s) => const Center(
        child: Text(
          "Error loading results",
          style: TextStyle(color: Colors.grey, fontFamily: 'Lugfa'),
        ),
      ),
    );
  }
}
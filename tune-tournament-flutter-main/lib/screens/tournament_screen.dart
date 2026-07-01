import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../providers/tournament_provider.dart';
import '../models/song.dart';
import '../utils/api/api_config.dart';

class TournamentScreen extends ConsumerWidget {
  const TournamentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Use local tournament rankings — same source as Library "Ranked Songs"
    // and the Leaderboard "Ranked Songs" view.
    final rankedSongs = ref.watch(tournamentRankingsProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          "Rankings",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: rankedSongs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.leaderboard_outlined,
                      size: 64, color: Colors.grey.shade800),
                  const SizedBox(height: 16),
                  Text(
                    "No rankings yet",
                    style: GoogleFonts.poppins(
                        color: Colors.grey, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Complete a tournament to see your list",
                    style: GoogleFonts.poppins(
                        color: Colors.grey.shade700, fontSize: 13),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              // +1 for the "Rank Your Song" button at the bottom
              itemCount: rankedSongs.length + 1,
              itemBuilder: (context, index) {
                // Last item is the action button
                if (index == rankedSongs.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: ElevatedButton.icon(
                        onPressed: () => context.push('/dual-comparison'),
                        icon: const Icon(Icons.play_arrow,
                            color: Colors.black, size: 20),
                        label: Text(
                          "Rank Your Songs",
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                            fontSize: 15,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF9BF6AB),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 32, vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                          elevation: 4,
                        ),
                      ),
                    ),
                  );
                }

                // Rank 1 = index 0 (best song first)
                final rank = index + 1;
                final song = rankedSongs[index];
                return _buildRankedTile(context, ref, rank, song);
              },
            ),
    );
  }

  Widget _buildRankedTile(
      BuildContext context, WidgetRef ref, int rank, Song song) {
    // Determine medal colors
    Color rankColor = Colors.grey;
    if (rank == 1) rankColor = const Color(0xFFFFD700); // Gold
    if (rank == 2) rankColor = const Color(0xFFC0C0C0); // Silver
    if (rank == 3) rankColor = const Color(0xFFCD7F32); // Bronze

    final localWinMap = ref.watch(comparisonWinsProvider);
    final localWins = localWinMap[song.id] ?? 0;
    final displayWins =
        (localWins > song.comparisonWins) ? localWins : song.comparisonWins;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(16),
        border: rank <= 3
            ? Border.all(color: rankColor.withOpacity(0.4), width: 1.2)
            : null,
        boxShadow: rank <= 3
            ? [
                BoxShadow(
                  color: rankColor.withOpacity(0.08),
                  blurRadius: 12,
                  spreadRadius: 1,
                )
              ]
            : null,
      ),
      child: Row(
        children: [
          // Rank badge
          SizedBox(
            width: 44,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (rank <= 3)
                  Icon(
                    Icons.emoji_events_rounded,
                    color: rankColor,
                    size: 18,
                  ),
                Text(
                  "#$rank",
                  style: GoogleFonts.poppins(
                    color: rankColor,
                    fontSize: rank <= 3 ? 13 : 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Cover art
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: song.coverArtUrl != null
                ? Image.network(
                    song.coverArtUrl!,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    headers: ApiConfig.getHeaders(song.coverArtUrl!),
                    errorBuilder: (c, e, s) => _placeholderArt(),
                  )
                : _placeholderArt(),
          ),
          const SizedBox(width: 14),

          // Song info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  song.artist,
                  style: GoogleFonts.poppins(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                // Stats row
                Row(
                  children: [
                    const Icon(Icons.star_rounded,
                        color: Color(0xFFFFD700), size: 12),
                    const SizedBox(width: 2),
                    Text(
                      song.averageRating.toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.play_arrow_rounded,
                        size: 12, color: Colors.grey[600]),
                    const SizedBox(width: 2),
                    Text("${song.playCount}",
                        style: GoogleFonts.poppins(
                            color: Colors.grey[400], fontSize: 11)),
                    const SizedBox(width: 8),
                    Icon(Icons.emoji_events_rounded,
                        size: 12, color: Colors.amber[600]),
                    const SizedBox(width: 2),
                    Text("$displayWins",
                        style: GoogleFonts.poppins(
                            color: Colors.grey[400], fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholderArt() {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.music_note, color: Colors.white54),
    );
  }
}

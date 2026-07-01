import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../models/song.dart';
import '../models/tournament_song.dart';
import '../providers/music_provider.dart';
import '../providers/player_provider.dart';
import '../providers/tournament_provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/api/api_config.dart';

class DualComparisonScreen extends ConsumerStatefulWidget {
  const DualComparisonScreen({super.key});

  @override
  ConsumerState<DualComparisonScreen> createState() => _DualComparisonScreenState();
}

class _DualComparisonScreenState extends ConsumerState<DualComparisonScreen> {
  bool _showTutorial = true;
  static const Color _neonGreen = Color(0xFF9BF6AB);

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _initializeTournament());
  }

  Future<void> _initializeTournament() async {
    final tournamentState = ref.read(tournamentProvider);
    // Resume if already in progress — don't wipe the tournament on every screen entry
    if (tournamentState.isInitialized && !tournamentState.isFinished) return;

    final libraryAsync = ref.read(musicLibraryProvider(null));
    libraryAsync.whenData((songs) {
      if (songs.isEmpty) return;
      ref.read(tournamentProvider.notifier).initialize(
        songs,
        // Only force restart when the user explicitly wants to rank again after finishing
        forceRestart: tournamentState.isFinished,
        seedingMode: SeedingMode.sorted,
      );
    });
  }




  void _submitComparison(TournamentSong winner) {
    if (_showTutorial) {
      _closeTutorial();
    }
    // Stop playback when moving to next comparison
    ref.read(playerProvider.notifier).stop();
    
    ref.read(tournamentProvider.notifier).submitComparison(winner);
  }

  int _newSongsEstimate(int newCount, int existingCount) {
    if (existingCount <= 0) return newCount;
    final logN = existingCount > 1 ? (math.log(existingCount) / math.log(2)).ceil() : 1;
    return newCount * logN + newCount * (newCount - 1) ~/ 2;
  }

  Widget _finishedButton({
    required String label,
    required String sublabel,
    required Color textColor,
    required VoidCallback onTap,
    Gradient? gradient,
    Color? border,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? Colors.transparent : null,
          borderRadius: BorderRadius.circular(16),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Column(
          children: [
            Text(label,
                style: GoogleFonts.poppins(
                    color: textColor, fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 2),
            Text(sublabel,
                style: GoogleFonts.poppins(
                    color: textColor.withOpacity(0.65), fontSize: 11)),
          ],
        ),
      ),
    );
  }

  int _estimatedComparisons(TournamentState s) {
    if (!s.isInsertMode || s.newSongsCount == 0) return s.totalMatches;
    final existingCount = s.songs.where((ts) => !ts.isPlaceholder).length - s.newSongsCount;
    if (existingCount <= 0) return s.newSongsCount;
    final logN = existingCount > 1 ? (math.log(existingCount) / math.log(2)).ceil() : 1;
    return s.newSongsCount * logN + s.newSongsCount * (s.newSongsCount - 1) ~/ 2;
  }

  void _closeTutorial() {
    setState(() {
      _showTutorial = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tournamentState = ref.watch(tournamentProvider);

    // SnackBar removed


    if (tournamentState.isFinished) {
      return _buildFinishedScreen(context);
    }

    if (!tournamentState.isInitialized || tournamentState.song1 == null || tournamentState.song2 == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: _neonGreen)),
      );
    }

    return Stack(
      children: [
        Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
              onPressed: () => context.pop(),
            ),
            title: tournamentState.isInsertMode
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PLACING NEW SONGS',
                        style: GoogleFonts.permanentMarker(
                          fontSize: 20,
                          color: _neonGreen,
                          shadows: [Shadow(color: _neonGreen.withOpacity(0.5), blurRadius: 10)],
                        ),
                      ),
                      Text(
                        '${tournamentState.newSongsCount} song${tournamentState.newSongsCount == 1 ? '' : 's'} · ~${_estimatedComparisons(tournamentState)} comparisons',
                        style: GoogleFonts.poppins(fontSize: 11, color: Colors.white54),
                      ),
                    ],
                  )
                : Text(
                    'DUEL TIME!',
                    style: GoogleFonts.permanentMarker(
                      fontSize: 28,
                      color: _neonGreen,
                      shadows: [Shadow(color: _neonGreen.withOpacity(0.5), blurRadius: 10)],
                    ),
                  ),
            actions: [
              IconButton(
                icon: const Icon(Icons.undo, color: Colors.white70, size: 20),
                onPressed: tournamentState.matchHistory.isEmpty
                    ? null
                    : () => ref.read(tournamentProvider.notifier).undo(),
              ),
            ],
          ),
          body: Column(
            children: [
              // Progress bar — for insert mode show per-song binary search progress
              if (tournamentState.completedMatches > 0 || tournamentState.isInsertMode)
                LinearProgressIndicator(
                  value: tournamentState.isInsertMode
                      ? (tournamentState.completedMatches /
                              (_estimatedComparisons(tournamentState).clamp(1, 999999)))
                          .clamp(0.0, 1.0)
                      : tournamentState.totalMatches > 0
                          ? (tournamentState.completedMatches / tournamentState.totalMatches)
                              .clamp(0.0, 1.0)
                          : 0.0,
                  backgroundColor: Colors.white.withOpacity(0.05),
                  valueColor: const AlwaysStoppedAnimation<Color>(_neonGreen),
                  minHeight: 2,
                ),
              const SizedBox(height: 10),
              // Top Song
              Expanded(
                child: AnimatedSongCard(
                  key: ValueKey('song1_${tournamentState.song1!.id}'),
                  tournamentSong: tournamentState.song1!,
                  otherSong: tournamentState.song2!.originalSong!,
                  onVote: _submitComparison,
                ),
              ),

              // VS Image
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                child: Image.asset(
                  'assets/images/comparison.png',
                  height: 50,
                  fit: BoxFit.contain,
                ),
              ),

              // Bottom Song
              Expanded(
                child: AnimatedSongCard(
                  key: ValueKey('song2_${tournamentState.song2!.id}'),
                  tournamentSong: tournamentState.song2!,
                  otherSong: tournamentState.song1!.originalSong!,
                  onVote: _submitComparison,
                ),
              ),
              SizedBox(height: 20 + MediaQuery.of(context).padding.bottom),
            ],
          ),
        ),

        // Tutorial Overlay
        if (_showTutorial)
          Positioned.fill(
            child: Stack(
              children: [
                IgnorePointer(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                    child: Container(color: Colors.black.withOpacity(0.6)),
                  ),
                ),
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.15,
                  right: -70,
                  child: GestureDetector(
                    onTap: () {}, // Consume taps on the bubble itself
                    child: Container(
                      width: 280,
                      clipBehavior: Clip.none,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              'Swipe right on\nyour favorite song',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                color: Colors.black,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                            ),
                          ),
                          Positioned(
                            top: -16,
                            left: -16,
                            child: GestureDetector(
                              onTap: _closeTutorial,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                height: 44,
                                width: 44,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFC1FCD3),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                    Icons.close,
                                    size: 24,
                                    color: Colors.black87
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildFinishedScreen(BuildContext context) {
    final tournamentState = ref.watch(tournamentProvider);
    final unranked = ref.watch(unrankedSongsProvider);
    final libraryAsync = ref.watch(musicLibraryProvider(null));

    final displayedSongs = tournamentState.songs
        .where((s) => !s.isPlaceholder)
        .toList();
    // Display worst -> best: rank #27 (worst) at the top down to #1 (winner) at the bottom.
    displayedSongs.sort((a, b) => b.currentPosition.compareTo(a.currentPosition));


    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'RESULTS',
          style: GoogleFonts.permanentMarker(
            fontSize: 24,
            color: _neonGreen,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 20),
          const Icon(Icons.emoji_events_outlined, size: 60, color: _neonGreen),
          const SizedBox(height: 12),
          Text(
            'Tournament Complete!',
            style: GoogleFonts.poppins(
              fontSize: 20, 
              fontWeight: FontWeight.bold, 
              color: Colors.white
            ),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: displayedSongs.length,
              itemBuilder: (context, index) {
                final song = displayedSongs[index];
                final isWinner = song.currentPosition == 1;
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: isWinner ? Border.all(color: _neonGreen.withOpacity(0.5)) : null,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isWinner ? _neonGreen : Colors.white10,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${song.currentPosition}',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      if (song.originalSong?.coverArtUrl != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: song.originalSong!.coverArtUrl!,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            httpHeaders: ApiConfig.getHeaders(song.originalSong!.coverArtUrl!),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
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
                          ],
                        ),
                      ),

                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          // Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            child: Column(
              children: [
                // ── Primary: Place new songs (binary search) ──
                if (unranked.isNotEmpty)
                  _finishedButton(
                    label: 'Place ${unranked.length} New Song${unranked.length == 1 ? '' : 's'}',
                    sublabel: '~${_newSongsEstimate(unranked.length, displayedSongs.length)} comparisons',
                    gradient: const LinearGradient(
                      colors: [Color(0xFF9BF6AB), Color(0xFF43D9AD)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    textColor: Colors.black,
                    onTap: () {
                      libraryAsync.whenData((allSongs) {
                        ref.read(tournamentProvider.notifier).initialize(
                          allSongs,
                          forceRestart: true,
                        );
                      });
                    },
                  ),
                if (unranked.isNotEmpty) const SizedBox(height: 10),

                // ── Re-rank everything ──
                _finishedButton(
                  label: 'Re-rank Everything',
                  sublabel: 'Full tournament from current order',
                  border: _neonGreen.withOpacity(0.3),
                  textColor: _neonGreen,
                  onTap: () {
                    libraryAsync.whenData((allSongs) {
                      ref.read(tournamentProvider.notifier).initialize(
                        allSongs,
                        forceRestart: true,
                        forceFullRerank: true,
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),

                // ── Import more ──
                _finishedButton(
                  label: 'Import More Music',
                  sublabel: 'Add songs then place them here',
                  border: Colors.white12,
                  textColor: Colors.white70,
                  onTap: () => context.push('/import'),
                ),
              ],
            ),
          ),
          SizedBox(height: 30 + MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SETUP DIALOG
// ---------------------------------------------------------------------------

class _SetupDialog extends StatefulWidget {
  final Function(SeedingMode, bool) onStart;

  const _SetupDialog({required this.onStart});

  @override
  State<_SetupDialog> createState() => _SetupDialogState();
}

class _SetupDialogState extends State<_SetupDialog> {
  SeedingMode _seeding = SeedingMode.random;
  bool _transitivity = false; 

  @override
  Widget build(BuildContext context) {
    const neonGreen = Color(0xFF9BF6AB);
    
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        backgroundColor: Colors.black.withOpacity(0.8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: neonGreen.withOpacity(0.2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'TOURNAMENT SETUP',
                style: GoogleFonts.permanentMarker(
                  fontSize: 24,
                  color: neonGreen,
                ),
              ),
              const SizedBox(height: 24),
              
              // Seeding
              _buildOptionGroup(
                'Seeding Mode',
                [
                  _OptionItem(
                    label: 'Randomized',
                    isSelected: _seeding == SeedingMode.random,
                    onTap: () => setState(() => _seeding = SeedingMode.random),
                    icon: Icons.shuffle,
                  ),
                  _OptionItem(
                    label: 'Sorted Rank',
                    isSelected: _seeding == SeedingMode.sorted,
                    onTap: () => setState(() => _seeding = SeedingMode.sorted),
                    icon: Icons.sort,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              
              /* Fairness logic removed for ELO */
              
              const SizedBox(height: 32),
              
              GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  widget.onStart(_seeding, false);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [neonGreen, Color(0xFF43D9AD)],
                    ),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Center(
                    child: Text(
                      'START DUEL',
                      style: GoogleFonts.poppins(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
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
  }

  Widget _buildOptionGroup(String title, List<Widget> options, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.white70,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        Row(children: options.expand((w) => [Expanded(child: w), const SizedBox(width: 12)]).toList()..removeLast()),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey),
          ),
        ],
      ],
    );
  }
}

class _OptionItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final IconData icon;

  const _OptionItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    const neonGreen = Color(0xFF9BF6AB);
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? neonGreen.withOpacity(0.1) : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? neonGreen : Colors.white.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? neonGreen : Colors.white54, size: 20),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: isSelected ? Colors.white : Colors.white54,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ANIMATED SONG CARD
// ---------------------------------------------------------------------------

class AnimatedSongCard extends ConsumerStatefulWidget {
  final TournamentSong tournamentSong;
  final Song otherSong;
  final Function(TournamentSong) onVote;

  const AnimatedSongCard({
    super.key,
    required this.tournamentSong,
    required this.otherSong,
    required this.onVote,
  });

  @override
  ConsumerState<AnimatedSongCard> createState() => _AnimatedSongCardState();
}

class _AnimatedSongCardState extends ConsumerState<AnimatedSongCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  double? _draggingValue;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // Elastic effect for the pop
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );

    // Fade in
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.3, curve: Curves.easeIn)),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 200), () {
          widget.onVote(widget.tournamentSong);
          if (mounted) _controller.reset();
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleWinGesture() {
    _controller.forward(from: 0.0);
  }

  void _playSong() {
    final playerState = ref.read(playerProvider);
    final song = widget.tournamentSong.originalSong!;
    
    if (playerState.currentSong?.id == song.id) {
        ref.read(playerProvider.notifier).togglePlay();
    } else {
        ref.read(playerProvider.notifier).playSong(
          song,
          playlist: [widget.tournamentSong.originalSong!, widget.otherSong],
          context: PlaylistContext.all,
        );
    }
  }

  void _onSeek(double value) {
    final playerState = ref.read(playerProvider);
    if (playerState.currentSong?.id != widget.tournamentSong.originalSong?.id) return;
    ref.read(playerProvider.notifier).updateProgress(value / (playerState.duration?.inSeconds ?? 1.0));
  }

  String _formatDuration(Duration d) {
    final min = d.inMinutes;
    final sec = d.inSeconds % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  void _showStatsDialog(BuildContext context) {
    final song = widget.tournamentSong;
    final ts = ref.read(tournamentProvider);
    
    // Simple transparency logic
    final beatenNames = ts.songs
      .where((s) => song.songsBeaten.contains(s.assignedNumber))
      .map((s) => s.title)
      .take(3)
      .toList();
      
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: Colors.black.withOpacity(0.9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.white10)),
          title: Text(
            'SONG INSIGHTS',
            style: GoogleFonts.permanentMarker(color: const Color(0xFF9BF6AB), fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current Position: #${song.currentPosition}', 
                style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)
              ),
              const SizedBox(height: 12),
              if (beatenNames.isNotEmpty) ...[
                Text('Recently defeated:', style: GoogleFonts.poppins(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 4),
                ...beatenNames.map((n) => Text('• $n', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 13))),
              ] else 
                Text('No victories yet in this tournament.', style: GoogleFonts.poppins(color: Colors.white54, fontSize: 13)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('GOT IT', style: TextStyle(color: Color(0xFF9BF6AB)))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.tournamentSong.originalSong!;
    final playerState = ref.watch(playerProvider);
    final isPlaying = playerState.currentSong?.id == song.id && playerState.isPlaying;

    final currentPos = playerState.position;
    final totalDur = playerState.duration ?? const Duration(minutes: 3, seconds: 30);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity! > 500) {
          _handleWinGesture();
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: Colors.grey[900],
          image: song.coverArtUrl != null
              ? DecorationImage(
            image: CachedNetworkImageProvider(song.coverArtUrl!, headers: ApiConfig.getHeaders(song.coverArtUrl!)),
            fit: BoxFit.cover,
          )
              : null,
        ),
        // ClipRRect ensures the blur doesn't bleed outside the rounded corners
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 1. Dark Overlay (Bottom Layer)
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.2),
                ),
              ),

              // 2. Glassmorphism Player Card (Middle Layer)
              // This is visible normally, but will be blurred when animation triggers
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.1), width: 0.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              // Transparency Tooltip
                              GestureDetector(
                                onTap: () => _showStatsDialog(context),
                                child: Icon(Icons.info_outline, color: Colors.white.withOpacity(0.5), size: 16),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                              // Gamification Badge (Subtle)
                              if (widget.tournamentSong.currentPosition > widget.otherSong.ratingScore / 100)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF9BF6AB).withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'UPSET!',
                                    style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF9BF6AB)),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 20,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Buffering Progress Layer
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2), // Tiny offset to match slider
                                  child: LinearProgressIndicator(
                                    value: isPlaying ? (playerState.bufferedProgress).clamp(0.0, 1.0) : 0,
                                    backgroundColor: Colors.transparent,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.15)),
                                    minHeight: 2,
                                  ),
                                ),
                                // Interactive Slider Layer
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2,
                                    activeTrackColor: Colors.white,
                                    inactiveTrackColor: Colors.white24,
                                    thumbColor: Colors.white,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, elevation: 0),
                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                                    trackShape: const RectangularSliderTrackShape(),
                                  ),
                                  child: Slider(
                                    value: _draggingValue ?? (isPlaying
                                        ? currentPos.inSeconds.toDouble().clamp(0, totalDur.inSeconds.toDouble())
                                        : 0),
                                    min: 0,
                                    max: totalDur.inSeconds.toDouble() > 0 ? totalDur.inSeconds.toDouble() : 1.0,
                                    onChanged: (val) {
                                      setState(() {
                                        _draggingValue = val;
                                      });
                                    },
                                    onChangeEnd: (val) {
                                      if (isPlaying) {
                                         final durationSeconds = totalDur.inSeconds.toDouble();
                                         if (durationSeconds > 0) {
                                            ref.read(playerProvider.notifier).updateProgress(val / durationSeconds);
                                         }
                                      }
                                      setState(() {
                                        _draggingValue = null;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isPlaying ? _formatDuration(currentPos) : "00:00",
                                  style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[400]),
                                ),
                                Text(
                                  isPlaying ? _formatDuration(totalDur) : "-:--",
                                  style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[400]),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.shuffle, 
                                  color: playerState.isShuffled ? const Color(0xFF9BF6AB) : Colors.white70, 
                                  size: 18
                                ),
                                onPressed: () {
                                  ref.read(playerProvider.notifier).toggleShuffle();
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.replay_10, color: Colors.white70, size: 20),
                                onPressed: () {
                                  ref.read(playerProvider.notifier).seekBackward(10);
                                },
                              ),
                              GestureDetector(
                                onTap: _playSong,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 8),
                                  child: ((playerState.isLoading && playerState.currentSong?.id == song.id) || 
                                          (playerState.isBuffering && isPlaying)) 
                                  ? const SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: CircularProgressIndicator(
                                        color: Colors.white70,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      isPlaying ? Icons.pause_circle_filled : Icons.play_arrow,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.forward_10, color: Colors.white70, size: 20),
                                onPressed: () {
                                  ref.read(playerProvider.notifier).seekForward(10);
                                },
                              ),
                              IconButton(
                                icon: Icon(
                                  playerState.repeatMode == PlayerRepeatMode.one ? Icons.repeat_one : Icons.repeat,
                                  color: playerState.repeatMode != PlayerRepeatMode.off ? const Color(0xFF9BF6AB) : Colors.white70, 
                                  size: 18
                                ),
                                onPressed: () {
                                  ref.read(playerProvider.notifier).toggleRepeat();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. FULL BLUR OVERLAY (Animated)
              // This layer sits ON TOP of the player but BELOW the crown
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    if (_opacityAnimation.value == 0) return const SizedBox();
                    return Opacity(
                      opacity: _opacityAnimation.value,
                      child: BackdropFilter(
                        // High blur value to match the reference image
                        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
                        child: Container(
                          // Add a black overlay to darken the background so the crown pops
                          color: Colors.black.withOpacity(0.4),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // 4. Animation Icon Overlay (Top Layer)
              IgnorePointer(
                ignoring: _controller.isDismissed,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _opacityAnimation.value,
                      child: Transform.scale(
                        scale: _scaleAnimation.value,
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF9BF6AB), // Neon Green
                          Color(0xFF43D9AD), // Teal
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF9BF6AB).withOpacity(0.5),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Center(
                      // Using the Custom Asset Image (Crown)
                      child: Padding(
                        padding: const EdgeInsets.all(28.0),
                        child: Image.asset(
                          'assets/images/crown.png',
                          fit: BoxFit.contain,
                          color: Colors.black, // Tinting black to match the reference style
                        ),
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
  }
}
import 'song.dart';

class TournamentSong {
  final String id;
  final Song? originalSong; // Null if placeholder
  final int assignedNumber; // Permanent ID 1, 2, 3...
  
  int currentPosition; // 1 = best
  final List<int> songsBeaten; // assignedNumbers beaten
  
  final int starRating; // 1-5, 0 if unrated
  final int playCount;
  
  final bool isCompared;
  final bool isPlaceholder;
  final bool isProblematic;
  final int year;
  final String genre;
  final int extraPoints;
  
  String get title => originalSong?.title ?? 'N/A';
  String get artist => originalSong?.artist ?? 'N/A';
  
  int get totalWins => songsBeaten.length + extraPoints;

  TournamentSong({
    required this.id,
    this.originalSong,
    required this.assignedNumber,
    required this.currentPosition,
    List<int>? songsBeaten,
    this.starRating = 0,
    this.playCount = 0,
    this.isPlaceholder = false,
    this.isCompared = false,
    this.isProblematic = false,
    this.year = 0,
    this.genre = 'Unknown',
    this.extraPoints = 0,
  }) : songsBeaten = songsBeaten ?? [];

  // Helper to create from a Song
  factory TournamentSong.fromSong(Song song, int assignedNumber, {int currentPosition = -1}) {
    // Determine starting ELO. If ratingScore is 0 or 1000, default to 1200.
    double startingElo = song.ratingScore;
    if (startingElo <= 0 || (startingElo - 1000.0).abs() < 0.1) {
      startingElo = 1200.0;
    }

    return TournamentSong(
      id: song.id.toString(),
      originalSong: song,
      assignedNumber: assignedNumber,
      currentPosition: currentPosition == -1 ? assignedNumber : currentPosition,
      playCount: song.playCount,
      starRating: song.averageRating.round(),
      year: song.year,
      genre: song.genre,
      isPlaceholder: false,
      isCompared: false,
      isProblematic: false,
    );
  }

  // Helper to create placeholder
  factory TournamentSong.placeholder(int currentPosition, {int? assignedNumber}) {
    return TournamentSong(
      id: 'placeholder_dummy',
      originalSong: Song(
        id: -1,
        title: 'Dummy Opponent',
        artist: 'Free Win',
        durationMs: 0,
        sourcePlatform: 'system',
        externalId: 'dummy',
      ),
      assignedNumber: assignedNumber ?? -1,
      currentPosition: currentPosition,
      isPlaceholder: true,
      starRating: 0, 
      playCount: 0,
      year: 2024,
      genre: 'N/A',
      isCompared: false,
      isProblematic: false,
    );
  }


  TournamentSong copyWith({
    String? id,
    Song? originalSong,
    int? assignedNumber,
    int? currentPosition,
    List<int>? songsBeaten,
    int? starRating,
    int? playCount,
    bool? isPlaceholder,
    bool? isCompared,
    bool? isProblematic,
    int? year,
    String? genre,
    int? extraPoints,
  }) {
    return TournamentSong(
      id: id ?? this.id,
      originalSong: originalSong ?? this.originalSong,
      assignedNumber: assignedNumber ?? this.assignedNumber,
      currentPosition: currentPosition ?? this.currentPosition,
      songsBeaten: songsBeaten ?? this.songsBeaten,
      starRating: starRating ?? this.starRating,
      playCount: playCount ?? this.playCount,
      isPlaceholder: isPlaceholder ?? this.isPlaceholder,
      isCompared: isCompared ?? this.isCompared,
      isProblematic: isProblematic ?? this.isProblematic,
      year: year ?? this.year,
      genre: genre ?? this.genre,
      extraPoints: extraPoints ?? this.extraPoints,
    );
  }

  @override
  String toString() {
    return 'TournamentSong(pos: $currentPosition, id: $assignedNumber, name: ${originalSong?.title ?? "Placeholder"})';
  }
}

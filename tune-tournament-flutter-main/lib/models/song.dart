import 'package:json_annotation/json_annotation.dart';

part 'song.g.dart';

@JsonSerializable()
class Song {
  final int id;
  final String title;
  final String artist;
  final String? album;
  final int year;
  final String genre;
  
  @JsonKey(name: 'duration_ms')
  final int durationMs;
  
  @JsonKey(name: 'source_platform')
  final String sourcePlatform;
  
  @JsonKey(name: 'external_id')
  final String externalId;
  
  @JsonKey(name: 'rating_score')
  final double ratingScore;
  
  @JsonKey(name: 'review_count')
  final int reviewCount;
  
  @JsonKey(name: 'average_rating')
  final double averageRating;
  
  // Optional fields for future use
  @JsonKey(name: 'cover_image_url')
  final String? coverArtUrl;

  @JsonKey(name: 'play_count')
  final int playCount;

  @JsonKey(name: 'comparison_wins')
  final int comparisonWins;

  @JsonKey(name: 'wins')
  final int wins;

  @JsonKey(name: 'losses')
  final int losses;

  @JsonKey(name: 'audio_url')
  final String? previewUrl;

  @JsonKey(name: 'audio_file')
  final String? audioFile;

  Song({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    required this.durationMs,
    required this.sourcePlatform,
    required this.externalId,
    this.ratingScore = 1000.0,
    this.reviewCount = 0,
    this.averageRating = 0.0,
    this.coverArtUrl,
    this.playCount = 0,
    this.comparisonWins = 0,
    this.wins = 0,
    this.losses = 0,
    this.year = 0,
    this.genre = 'Unknown',
    this.previewUrl,
    this.audioFile,
  });

  factory Song.fromJson(Map<String, dynamic> json) => _$SongFromJson(json);
  Map<String, dynamic> toJson() => _$SongToJson(this);
  
  Song copyWith({
    int? id,
    String? title,
    String? artist,
    String? album,
    int? durationMs,
    String? sourcePlatform,
    String? externalId,
    double? ratingScore,
    int? reviewCount,
    double? averageRating,
    String? coverArtUrl,
    int? playCount,
    int? comparisonWins,
    int? wins,
    int? losses,
    int? year,
    String? genre,
    String? previewUrl,
    String? audioFile,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      durationMs: durationMs ?? this.durationMs,
      sourcePlatform: sourcePlatform ?? this.sourcePlatform,
      externalId: externalId ?? this.externalId,
      ratingScore: ratingScore ?? this.ratingScore,
      reviewCount: reviewCount ?? this.reviewCount,
      averageRating: averageRating ?? this.averageRating,
      coverArtUrl: coverArtUrl ?? this.coverArtUrl,
      playCount: playCount ?? this.playCount,
      comparisonWins: comparisonWins ?? this.comparisonWins,
      wins: wins ?? this.wins,
      losses: losses ?? this.losses,
      year: year ?? this.year,
      genre: genre ?? this.genre,
      previewUrl: previewUrl ?? this.previewUrl,
      audioFile: audioFile ?? this.audioFile,
    );
  }

  // Helper method to format duration
  String get formattedDuration {
    final seconds = (durationMs / 1000).round();
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}

// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'song.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Song _$SongFromJson(Map<String, dynamic> json) => Song(
  id: (json['id'] as num).toInt(),
  title: json['title'] as String,
  artist: json['artist'] as String,
  album: json['album'] as String?,
  durationMs: (json['duration_ms'] as num).toInt(),
  sourcePlatform: json['source_platform'] as String,
  externalId: json['external_id'] as String,
  ratingScore: (json['rating_score'] as num?)?.toDouble() ?? 1000.0,
  reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
  averageRating: (json['average_rating'] as num?)?.toDouble() ?? 0.0,
  coverArtUrl: json['cover_image_url'] as String?,
  playCount: (json['play_count'] as num?)?.toInt() ?? 0,
  comparisonWins: (json['comparison_wins'] as num?)?.toInt() ?? 0,
  wins: (json['wins'] as num?)?.toInt() ?? 0,
  losses: (json['losses'] as num?)?.toInt() ?? 0,
  year: (json['year'] as num?)?.toInt() ?? 0,
  genre: json['genre'] as String? ?? 'Unknown',
  previewUrl: json['audio_url'] as String?,
  audioFile: json['audio_file'] as String?,
);

Map<String, dynamic> _$SongToJson(Song instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'artist': instance.artist,
  'album': instance.album,
  'year': instance.year,
  'genre': instance.genre,
  'duration_ms': instance.durationMs,
  'source_platform': instance.sourcePlatform,
  'external_id': instance.externalId,
  'rating_score': instance.ratingScore,
  'review_count': instance.reviewCount,
  'average_rating': instance.averageRating,
  'cover_image_url': instance.coverArtUrl,
  'play_count': instance.playCount,
  'comparison_wins': instance.comparisonWins,
  'wins': instance.wins,
  'losses': instance.losses,
  'audio_url': instance.previewUrl,
  'audio_file': instance.audioFile,
};

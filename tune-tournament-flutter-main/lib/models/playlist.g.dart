// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playlist.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlaylistSong _$PlaylistSongFromJson(Map<String, dynamic> json) => PlaylistSong(
  id: (json['id'] as num).toInt(),
  song: Song.fromJson(json['song'] as Map<String, dynamic>),
  addedAt: json['added_at'] as String,
  order: (json['order'] as num).toInt(),
);

Map<String, dynamic> _$PlaylistSongToJson(PlaylistSong instance) =>
    <String, dynamic>{
      'id': instance.id,
      'song': instance.song,
      'added_at': instance.addedAt,
      'order': instance.order,
    };

Playlist _$PlaylistFromJson(Map<String, dynamic> json) => Playlist(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  description: json['description'] as String?,
  coverImageUrl: json['cover_image_url'] as String?,
  firstSongCover: json['first_song_cover'] as String?,
  createdAt: json['created_at'] as String,
  updatedAt: json['updated_at'] as String,
  songs: (json['songs'] as List<dynamic>?)
      ?.map((e) => PlaylistSong.fromJson(e as Map<String, dynamic>))
      .toList(),
  songCount: (json['song_count'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$PlaylistToJson(Playlist instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'cover_image_url': instance.coverImageUrl,
  'first_song_cover': instance.firstSongCover,
  'created_at': instance.createdAt,
  'updated_at': instance.updatedAt,
  'songs': instance.songs,
  'song_count': instance.songCount,
};

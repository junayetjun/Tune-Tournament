// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_song_library.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserSongLibrary _$UserSongLibraryFromJson(Map<String, dynamic> json) =>
    UserSongLibrary(
      id: (json['id'] as num).toInt(),
      song: Song.fromJson(json['song'] as Map<String, dynamic>),
      importedAt: json['imported_at'] as String,
      isFavorite: json['is_favorite'] as bool? ?? false,
    );

Map<String, dynamic> _$UserSongLibraryToJson(UserSongLibrary instance) =>
    <String, dynamic>{
      'id': instance.id,
      'song': instance.song,
      'imported_at': instance.importedAt,
      'is_favorite': instance.isFavorite,
    };

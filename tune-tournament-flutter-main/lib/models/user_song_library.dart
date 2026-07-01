import 'package:json_annotation/json_annotation.dart';
import 'song.dart';

part 'user_song_library.g.dart';

@JsonSerializable()
class UserSongLibrary {
  final int id;
  final Song song;
  
  @JsonKey(name: 'imported_at')
  final String importedAt;

  @JsonKey(name: 'is_favorite')
  final bool isFavorite;

  UserSongLibrary({
    required this.id,
    required this.song,
    required this.importedAt,
    this.isFavorite = false,
  });

  factory UserSongLibrary.fromJson(Map<String, dynamic> json) => _$UserSongLibraryFromJson(json);
  Map<String, dynamic> toJson() => _$UserSongLibraryToJson(this);
}

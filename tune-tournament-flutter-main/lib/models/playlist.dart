import 'package:json_annotation/json_annotation.dart';
import 'song.dart';

part 'playlist.g.dart';

@JsonSerializable()
class PlaylistSong {
  final int id;
  final Song song;
  
  @JsonKey(name: 'added_at')
  final String addedAt;
  
  final int order;

  PlaylistSong({
    required this.id,
    required this.song,
    required this.addedAt,
    required this.order,
  });

  factory PlaylistSong.fromJson(Map<String, dynamic> json) => _$PlaylistSongFromJson(json);
  Map<String, dynamic> toJson() => _$PlaylistSongToJson(this);
}

@JsonSerializable()
class Playlist {
  final int id;
  final String name;
  final String? description;
  
  @JsonKey(name: 'cover_image_url')
  final String? coverImageUrl;
  
  @JsonKey(name: 'first_song_cover')
  final String? firstSongCover;
  
  @JsonKey(name: 'created_at')
  final String createdAt;
  
  @JsonKey(name: 'updated_at')
  final String updatedAt;
  
  final List<PlaylistSong>? songs;
  
  @JsonKey(name: 'song_count')
  final int songCount;

  Playlist({
    required this.id,
    required this.name,
    this.description,
    this.coverImageUrl,
    this.firstSongCover,
    required this.createdAt,
    required this.updatedAt,
    this.songs,
    this.songCount = 0,
  });

  factory Playlist.fromJson(Map<String, dynamic> json) => _$PlaylistFromJson(json);
  Map<String, dynamic> toJson() => _$PlaylistToJson(this);
}

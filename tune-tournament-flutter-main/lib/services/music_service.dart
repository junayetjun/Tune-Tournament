import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/song.dart';
import '../models/user_song_library.dart';
import '../utils/api/api_config.dart';
import '../utils/api/dio_client.dart';

class MusicService {
  final Dio _dio = DioClient().dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<List<Song>> getLibrary({String? query}) async {
    try {
      final response = await _dio.get(
        ApiConfig.musicLibraryUrl,
        queryParameters: query != null ? {'search': query} : null,
      );
      if (response.statusCode == 200) {
        final List<Song> songs = [];
        for (var e in response.data as List) {
          try {
            final songData = e['song'];
            if (songData == null) continue;
            
            final id = songData['id'];
            final durationMs = songData['duration_ms'];
            final ratingScore = songData['rating_score'];
            final reviewCount = songData['review_count'];
            final averageRating = songData['average_rating'];
            final playCount = songData['play_count'];
            final comparisonWins = songData['comparison_wins'];
            final wins = songData['wins'];
            final losses = songData['losses'];
            
            final song = Song(
              id: id is int ? id : int.tryParse(id.toString()) ?? 0,
              title: songData['title'] ?? 'Unknown',
              artist: songData['artist'] ?? 'Unknown',
              album: songData['album'],
              durationMs: durationMs is int ? durationMs : int.tryParse(durationMs.toString()) ?? 180000,
              sourcePlatform: songData['source_platform'] ?? 'library',
              externalId: songData['external_id'] ?? '',
              coverArtUrl: songData['cover_image_url'],
              previewUrl: songData['audio_url'],
              audioFile: songData['audio_file'],
              ratingScore: (ratingScore is num) ? ratingScore.toDouble() : double.tryParse(ratingScore.toString()) ?? 1000.0,
              reviewCount: reviewCount is int ? reviewCount : int.tryParse(reviewCount.toString()) ?? 0,
              averageRating: (averageRating is num) ? averageRating.toDouble() : double.tryParse(averageRating.toString()) ?? 0.0,
              playCount: playCount is int ? playCount : int.tryParse(playCount.toString()) ?? 0,
              comparisonWins: comparisonWins is int ? comparisonWins : int.tryParse(comparisonWins.toString()) ?? 0,
              wins: wins is int ? wins : int.tryParse(wins.toString()) ?? 0,
              losses: losses is int ? losses : int.tryParse(losses.toString()) ?? 0,
            );
            songs.add(song);
          } catch (err) {
            print('Error parsing song: $err');
          }
        }
        return songs;
      }
    } catch (e) {
      print('MusicService.getLibrary error: $e');
      rethrow;
    }
    return [];
  }

  Future<int?> importMusic({required String platform, String? playlistId, List<String>? externalIds}) async {
    print('DEBUG: Sending import to ${ApiConfig.musicImportUrl}');
    try {
      final response = await _dio.post(
        ApiConfig.musicImportUrl,
        data: {
          'platform': platform,
          'playlist_id': playlistId,
          'external_ids': externalIds,
        },
        // Increase timeout for imports due to iTunes fallback delays
        options: Options(
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 60),
        ),
      );
      print('DEBUG: Import response: ${response.statusCode}');
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['imported_count'] ?? 0;
      }
      return null;
    } catch (e) {
      print('Import error: $e');
      if (e is DioException) {
        print('Dio response status: ${e.response?.statusCode}');
        print('Dio response data: ${e.response?.data}');
      }
      return null;
    }
  }

  /// Returns `{'status': 'idle'|'importing'|'done'|'error', 'imported': int, 'total': int, 'message': String}`
  Future<Map<String, dynamic>?> getImportStatus() async {
    try {
      final response = await _dio.get(ApiConfig.musicImportStatusUrl);
      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(response.data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getPlaylists(String platform) async {
    try {
      final response = await _dio.get(
        ApiConfig.integrationPlaylistsUrl,
        queryParameters: {'platform': platform},
      );
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      print('Get Playlists error: $e');
      rethrow; // CRITICAL: Rethrow so UI knows it failed (e.g. 401/403)
    }
    return []; 
  }

  Future<List<Map<String, dynamic>>> getPlatformSongs(String platform, {String? playlistId}) async {
    try {
      final Map<String, dynamic> queryParams = {'platform': platform};
      if (playlistId != null) {
        queryParams['playlist_id'] = playlistId;
      }
      final response = await _dio.get(
        ApiConfig.integrationSongsUrl,
        queryParameters: queryParams,
      );
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      print('Get Platform Songs error: $e');
      rethrow;
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> searchTracks(String platform, String query) async {
    try {
      final response = await _dio.get(
        ApiConfig.integrationSearchUrl,
        queryParameters: {'platform': platform, 'query': query},
      );
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      print('Search Tracks error: $e');
    }
    return [];
  }

  Future<bool> deleteSong(int songId) async {
    try {
      final response = await _dio.delete(
        '/api/music/library/delete/$songId/',
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Delete Song error: $e');
      return false;
    }
  }

  Future<bool> deleteSongs(List<int> songIds) async {
    try {
      final response = await _dio.post(
        '/api/music/library/delete-batch/',
        data: {
          'song_ids': songIds,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Delete Songs batch error: $e');
      return false;
    }
  }

  Future<bool> createPlaylist(String name, List<int> songIds) async {
    try {
      final response = await _dio.post(
        '/api/music/library/create-playlist/',
        data: {
          'name': name,
          'song_ids': songIds,
        }
      );
      return response.statusCode == 201;
    } catch (e) {
      print('Create Playlist error: $e');
      return false;
    }
  }

  Future<List<Song>> getFavorites() async {
    try {
      final response = await _dio.get('/api/music/library/favorites/');
      final libraries = (response.data as List)
          .map((e) => UserSongLibrary.fromJson(e))
          .toList();
      return libraries.map((lib) => lib.song).toList();
    } catch (e) {
      print('Get Favorites error: $e');
      return [];
    }
  }

  Future<bool> toggleFavorite(int songId) async {
    try {
      final response = await _dio.post('/api/music/library/favorite/$songId/');
      return response.statusCode == 200;
    } catch (e) {
      print('Toggle Favorite error: $e');
      return false;
    }
  }

  Future<List<Song>> getLeaderboard({String scope = 'global', String sortBy = 'play_count'}) async {
    try {
      final response = await _dio.get(
        '/api/music/leaderboard/', 
        queryParameters: {'scope': scope, 'limit': 50, 'sort_by': sortBy}
      );
      final List<dynamic> list = response.data['leaderboard'];
      
      return list.map((item) {
        final data = item as Map<String, dynamic>;
        
        // Handle flattened keys (song__field) or direct keys
        final id = data['song__id'] ?? data['id'];
        final title = data['song__title'] ?? data['title'] ?? 'Unknown';
        final artist = data['song__artist'] ?? data['artist'] ?? 'Unknown';
        final album = data['song__album'] ?? data['album'];
        final coverUrl = data['song__cover_image_url'] ?? data['cover_image_url'];
        final audioUrl = data['song__audio_url'] ?? data['audio_url'];
        final audioFile = data['song__audio_file'] ?? data['audio_file'];
        final sourcePlatform = data['song__source_platform'] ?? data['source_platform'] ?? 'library';
        final externalId = data['song__external_id'] ?? data['external_id'] ?? '';
        final durationMs = data['song__duration_ms'] ?? data['duration_ms'] ?? 180000;
        
        return Song(
          id: id is int ? id : int.tryParse(id.toString()) ?? 0,
          title: title,
          artist: artist,
          album: album,
          durationMs: durationMs is int ? durationMs : int.tryParse(durationMs.toString()) ?? 180000,
          sourcePlatform: sourcePlatform,
          externalId: externalId,
          coverArtUrl: coverUrl,
          previewUrl: audioUrl,
          audioFile: audioFile,
          ratingScore: (data['rating_score'] ?? 1000.0).toDouble(),
          reviewCount: data['review_count'] ?? 0,
          averageRating: (data['average_rating'] ?? 0.0).toDouble(),
          playCount: data['play_count'] ?? 0,
          comparisonWins: data['comparison_wins'] ?? 0,
          wins: data['wins'] ?? 0,
          losses: data['losses'] ?? 0,
        );
      }).toList();
    } catch (e) {
      print('Get Leaderboard error: $e');
      return [];
    }
  }

  Future<void> playbackControl(String action, {int? songId}) async {
    try {
      await _dio.post(
        ApiConfig.musicPlaybackUrl(action),
        data: songId != null ? {'song_id': songId} : null,
      );
    } catch (e) {
      print('MusicService.playbackControl error: $e');
      rethrow;
    }
  }

  Future<bool> submitSongReview(int songId, {required int rating, String? feedback}) async {
    try {
      final response = await _dio.post(
        '/api/music/songs/$songId/review/',
        data: {
          'rating': rating,
          if (feedback != null && feedback.isNotEmpty) 'feedback': feedback,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Submit Song Review error: $e');
      return false;
    }
  }

  Future<bool> submitComparison(int song1Id, int song2Id, int winnerId) async {
    try {
      final response = await _dio.post(
        '/api/tournaments/record/',
        data: {
          'song_a_id': song1Id,
          'song_b_id': song2Id,
          'winner_id': winnerId,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Submit Comparison error: $e');
      return false;
    }
  }

  Future<String?> getAuthUrl(String platform, {int? userId}) async {
    if (platform == 'spotify') {
      try {
        final response = await _dio.get(ApiConfig.spotifyAuthUrl);
        if (response.statusCode == 200) {
          return response.data['url'];
        }
      } catch (e) {
        print('Get Auth URL error: $e');
      }
    } else if (platform == 'apple') {
      // Backend hosts the Apple Auth Page
      String url = '${ApiConfig.baseUrl}${ApiConfig.appleAuthPageUrl}';
      
      final queryParams = <String>[];
      if (userId != null) {
        queryParams.add('user_id=$userId');
      }
      
      // Also pass the JWT so the web page can authenticate backend API calls
      final token = await _storage.read(key: 'access_token');
      if (token != null) {
        queryParams.add('jwt=$token');
      }
      
      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }
      
      return url;
    }
    return null;
  }

  Future<bool> sendAppleToken(String token) async {
    try {
      final response = await _dio.post(
        ApiConfig.appleMusicTokenUrl,
        data: {'music_user_token': token},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Send Apple Token error: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getIntegrations() async {
    try {
      final response = await _dio.get(ApiConfig.integrationListUrl);
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
    } catch (e) {
      print('Get Integrations error: $e');
    }
    return [];
  }

  Future<bool> disconnectPlatform(String platform) async {
    try {
      final response = await _dio.post(
        ApiConfig.integrationDisconnectUrl,
        data: {'platform': platform},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Disconnect Platform error: $e');
      return false;
    }
  }
}


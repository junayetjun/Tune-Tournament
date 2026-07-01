import '../models/playlist.dart';
import '../utils/api/dio_client.dart';

class PlaylistService {
  final DioClient _dioClient;

  PlaylistService(this._dioClient);

  // Get all playlists
  Future<List<Playlist>> getPlaylists() async {
    try {
      final response = await _dioClient.dio.get('/api/playlists/');
      final List<dynamic> data = response.data;
      return data.map((json) => Playlist.fromJson(json)).toList();
    } catch (e) {
      print('Error fetching playlists: $e');
      return [];
    }
  }

  // Get single playlist details
  Future<Playlist?> getPlaylist(int id) async {
    try {
      final response = await _dioClient.dio.get('/api/playlists/$id/');
      return Playlist.fromJson(response.data);
    } catch (e) {
      print('Error fetching playlist $id: $e');
      return null;
    }
  }

  // Create playlist
  Future<Playlist?> createPlaylist(String name, {String? description, List<int>? songIds}) async {
    try {
      final data = {
        'name': name,
        'description': description ?? '',
        'song_ids': songIds ?? []
      };
      
      final response = await _dioClient.dio.post('/api/music/library/create-playlist/', data: data);
      
      // Backend returns {status, playlist_id, name, count}
      // We need to fetch the full playlist details
      if (response.data['status'] == 'success') {
        final playlistId = response.data['playlist_id'];
        // Fetch the full playlist object
        return await getPlaylist(playlistId);
      }
      return null;
    } catch (e) {
      print('Error creating playlist: $e');
      return null;
    }
  }

  // Add song to playlist
  Future<bool> addSongToPlaylist(int playlistId, int songId) async {
    try {
      await _dioClient.dio.post('/api/playlists/$playlistId/add-song/', data: {'song_id': songId});
      return true;
    } catch (e) {
      print('Error adding song to playlist: $e');
      return false;
    }
  }

  // Remove song from playlist
  Future<bool> removeSongFromPlaylist(int playlistId, int songId) async {
    try {
      await _dioClient.dio.delete('/api/playlists/$playlistId/remove-song/$songId/');
      return true;
    } catch (e) {
      print('Error removing song from playlist: $e');
      return false;
    }
  }

  // Delete playlist
  Future<bool> deletePlaylist(int id) async {
    try {
      await _dioClient.dio.delete('/api/playlists/$id/');
      return true;
    } catch (e) {
      print('Error deleting playlist: $e');
      return false;
    }
  }
}

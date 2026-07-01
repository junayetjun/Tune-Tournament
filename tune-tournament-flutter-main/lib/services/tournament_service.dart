import 'package:dio/dio.dart';
import '../models/song.dart';
import '../utils/api/api_config.dart';
import '../utils/api/dio_client.dart';

class TournamentService {
  final Dio _dio = DioClient().dio;

  Future<List<Song>> getMatchup() async {
    try {
      final response = await _dio.get(ApiConfig.tournamentMatchupUrl);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((item) => Song.fromJson(item)).toList();
      }
    } catch (e) {
      rethrow;
    }
    return [];
  }

  Future<bool> recordResult(int winnerId, int loserId) async {
    try {
      final response = await _dio.post(
        ApiConfig.tournamentRecordUrl,
        data: {
          'winner_id': winnerId,
          'loser_id': loserId,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      rethrow;
    }
  }
}

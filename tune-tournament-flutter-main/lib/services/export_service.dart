import 'package:dio/dio.dart';
import '../models/export_stat.dart';
import '../models/export_history.dart';
import '../models/platform_export_job.dart';
import '../utils/api/api_config.dart';
import '../utils/api/dio_client.dart';
import '../utils/file_saver_helper.dart';

class ExportService {
  final Dio _dio = DioClient().dio;

  Future<ExportStat?> getStats() async {
    try {
      final response = await _dio.get(ApiConfig.exportStatsUrl);
      if (response.statusCode == 200) {
        return ExportStat.fromJson(response.data);
      }
    } catch (e) {
      rethrow;
    }
    return null;
  }

  Future<String?> exportSongs(String format, {String source = 'library', int? playlistId, String? playlistName}) async {
    try {
      final response = await _dio.get(
        ApiConfig.exportSongsUrl,
        queryParameters: {
          'export_format': format.toLowerCase(),
          'source': source,
          if (playlistId != null) 'playlist_id': playlistId,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      
      if (response.statusCode == 200) {
        final dateStr = DateTime.now().toString().split(' ')[0]; // yyyy-mm-dd
        final sourceLabel = (source == 'playlist' && playlistName != null) ? playlistName : source;
        final fileName = "tune_tournament_export_${sourceLabel.toString().toLowerCase().replaceAll(' ', '_')}_$dateStr.${format.toLowerCase()}";
        
        return await saveFile(
          response.data, 
          fileName, 
          subDir: "Tune Tournament/export"
        );
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> exportPlatform(String platform, {
    String source = 'library',
    int? playlistId,
    String? playlistName,
    List<int>? songIds,  // filtered song IDs for ranked playlist export
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.exportPlatformUrl,
        data: {
          'platform': platform,
          'source': source,
          if (playlistId != null) 'playlist_id': playlistId,
          if (playlistName != null) 'playlist_name': playlistName,
          if (songIds != null) 'song_ids': songIds,
        },
      );
      return response.statusCode == 202 || response.statusCode == 201 || response.statusCode == 200;
    } catch (e) {
      rethrow;
    }
  }

  Future<List<ExportHistory>> getHistory() async {
    try {
      final response = await _dio.get(ApiConfig.exportHistoryUrl);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((item) => ExportHistory.fromJson(item)).toList();
      }
    } catch (e) {
      rethrow;
    }
    return [];
  }

  Future<List<PlatformExportJob>> getPlatformJobs() async {
    try {
      final response = await _dio.get(ApiConfig.exportPlatformJobsUrl);
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((item) => PlatformExportJob.fromJson(item)).toList();
      }
    } catch (e) {
      rethrow;
    }
    return [];
  }

  Future<PlatformExportJob?> getJobDetails(String jobId) async {
    try {
      final response = await _dio.get('${ApiConfig.exportPlatformJobsUrl}$jobId/');
      if (response.statusCode == 200) {
        return PlatformExportJob.fromJson(response.data);
      }
    } catch (e) {
      rethrow;
    }
    return null;
  }
}

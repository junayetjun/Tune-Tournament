import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/export_stat.dart';
import '../models/export_history.dart';
import '../models/platform_export_job.dart';
import '../services/export_service.dart';

final exportServiceProvider = Provider((ref) => ExportService());

final exportStatsProvider = FutureProvider<ExportStat?>((ref) async {
  return ref.watch(exportServiceProvider).getStats();
});

final exportHistoryProvider = FutureProvider<List<ExportHistory>>((ref) async {
  return ref.watch(exportServiceProvider).getHistory();
});

final platformJobsProvider = FutureProvider<List<PlatformExportJob>>((ref) async {
  return ref.watch(exportServiceProvider).getPlatformJobs();
});

class ExportNotifier extends StateNotifier<AsyncValue<void>> {
  final ExportService _exportService;
  final Ref _ref;

  ExportNotifier(this._exportService, this._ref) : super(const AsyncValue.data(null));

  Future<void> exportSongs(String format, {String source = 'library', int? playlistId, String? playlistName}) async {
    state = const AsyncValue.loading();
    try {
      await _exportService.exportSongs(format, source: source, playlistId: playlistId, playlistName: playlistName);
      _ref.invalidate(exportHistoryProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> exportPlatform(String platform, {
    String source = 'library',
    int? playlistId,
    String? playlistName,
    List<int>? songIds,
  }) async {
    state = const AsyncValue.loading();
    try {
      final success = await _exportService.exportPlatform(
        platform,
        source: source,
        playlistId: playlistId,
        playlistName: playlistName,
        songIds: songIds,
      );
      if (success) {
        _ref.invalidate(platformJobsProvider);
      }
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final exportActionProvider = StateNotifierProvider<ExportNotifier, AsyncValue<void>>((ref) {
  return ExportNotifier(ref.watch(exportServiceProvider), ref);
});

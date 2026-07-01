import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/song.dart';
import '../models/tournament_song.dart';
import '../providers/tournament_provider.dart';

class TournamentStorageService {
  static const String _kStateKey = 'tournament_full_state_v2';
  // Lightweight key: only the final songId→position map, survives app restarts
  // without requiring the full bracket to be reloaded first.
  static const String _kFinalRankingKey = 'tournament_final_ranking_v1';

  Future<void> saveState(TournamentState state) async {
    if (!state.isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();

      final songsData = state.songs.map((s) => {
        'id': s.id,
        'originalSongId': s.originalSong?.id,
        'assignedNumber': s.assignedNumber,
        'currentPosition': s.currentPosition,
        'songsBeaten': s.songsBeaten,
        'isPlaceholder': s.isPlaceholder,
        'isCompared': s.isCompared,
        'isProblematic': s.isProblematic,
        'starRating': s.starRating,
        'playCount': s.playCount,
        'year': s.year,
        'genre': s.genre,
        'extraPoints': s.extraPoints,
      }).toList();

      final stateMap = {
        'songs': songsData,
        'isFinished': state.isFinished,
        'comparisonHistory': state.comparisonHistory.toList(),
        'currentRoundLeftIds': state.currentRoundLeftIds,
        'currentRoundRightIds': state.currentRoundRightIds,
        'nextRoundWinners': state.nextRoundWinners,
        'nextRoundLosers': state.nextRoundLosers,
        'roundNumber': state.roundNumber,
        'currentPairIndex': state.currentPairIndex,
        'completedMatches': state.completedMatches,
        'totalMatches': state.totalMatches,
        'anyManualMatchInCurrentRound': state.anyManualMatchInCurrentRound,
      };

      await prefs.setString(_kStateKey, jsonEncode(stateMap));

      // Also persist the final ranking map whenever the tournament is finished
      // so it can be restored cheaply at app startup.
      if (state.isFinished) {
        await saveFinalRanking(state);
      }
    } catch (e) {
      print('TournamentStorageService.saveState error: $e');
    }
  }

  /// Saves only the songId→currentPosition map for fast restoration at startup.
  Future<void> saveFinalRanking(TournamentState state) async {
    if (!state.isFinished) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final posMap = <String, int>{};
      for (final ts in state.songs) {
        if (!ts.isPlaceholder && ts.originalSong != null) {
          posMap[ts.originalSong!.id.toString()] = ts.currentPosition;
        }
      }
      await prefs.setString(_kFinalRankingKey, jsonEncode(posMap));
    } catch (e) {
      print('TournamentStorageService.saveFinalRanking error: $e');
    }
  }

  /// Loads the persisted final songId→position map. Returns null if none saved.
  Future<Map<int, int>?> loadFinalRanking() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_kFinalRankingKey);
      if (jsonStr == null) return null;
      final raw = jsonDecode(jsonStr) as Map<String, dynamic>;
      return raw.map((k, v) => MapEntry(int.parse(k), v as int));
    } catch (e) {
      print('TournamentStorageService.loadFinalRanking error: $e');
      return null;
    }
  }

  Future<TournamentState?> loadState(List<Song> library) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_kStateKey);
      if (jsonStr == null) return null;

      final map = jsonDecode(jsonStr) as Map<String, dynamic>;

      final songById = <int, Song>{for (final s in library) s.id: s};

      final songsData = (map['songs'] as List<dynamic>);
      final songs = <TournamentSong>[];
      for (final raw in songsData) {
        final s = raw as Map<String, dynamic>;
        final originalSongId = s['originalSongId'] as int?;
        final originalSong = originalSongId != null ? songById[originalSongId] : null;

        songs.add(TournamentSong(
          id: s['id'] as String,
          originalSong: originalSong,
          assignedNumber: s['assignedNumber'] as int,
          currentPosition: s['currentPosition'] as int,
          songsBeaten: (s['songsBeaten'] as List<dynamic>).cast<int>(),
          isPlaceholder: s['isPlaceholder'] as bool,
          isCompared: s['isCompared'] as bool,
          isProblematic: s['isProblematic'] as bool? ?? false,
          starRating: s['starRating'] as int,
          playCount: s['playCount'] as int,
          year: s['year'] as int? ?? 0,
          genre: s['genre'] as String? ?? 'Unknown',
          extraPoints: s['extraPoints'] as int? ?? 0,
        ));
      }

      final currentRoundLeftIds = List<String>.from(map['currentRoundLeftIds'] as List);
      final currentRoundRightIds = List<String>.from(map['currentRoundRightIds'] as List);
      final nextRoundWinners = List<String>.from(map['nextRoundWinners'] as List);
      final nextRoundLosers = List<String>.from(map['nextRoundLosers'] as List);
      final currentPairIndex = map['currentPairIndex'] as int;
      final isFinished = map['isFinished'] as bool;

      // Reconstruct the current song pair being shown to the user
      TournamentSong? song1;
      TournamentSong? song2;
      if (!isFinished && currentPairIndex < currentRoundLeftIds.length) {
        final id1 = currentRoundLeftIds[currentPairIndex];
        final id2 = currentRoundRightIds[currentPairIndex];
        song1 = songs.where((s) => s.id == id1).firstOrNull;
        song2 = songs.where((s) => s.id == id2).firstOrNull;
      }

      return TournamentState(
        songs: songs,
        song1: song1,
        song2: song2,
        isInitialized: true,
        isFinished: isFinished,
        comparisonHistory: Set<String>.from(map['comparisonHistory'] as List),
        seedingMode: SeedingMode.sorted,
        transitivityEnabled: true,
        matchHistory: [],
        completedMatches: map['completedMatches'] as int,
        totalMatches: map['totalMatches'] as int,
        currentRoundLeftIds: currentRoundLeftIds,
        currentRoundRightIds: currentRoundRightIds,
        nextRoundWinners: nextRoundWinners,
        nextRoundLosers: nextRoundLosers,
        roundNumber: map['roundNumber'] as int,
        currentPairIndex: currentPairIndex,
        anyManualMatchInCurrentRound: map['anyManualMatchInCurrentRound'] as bool,
      );
    } catch (e) {
      print('TournamentStorageService.loadState error: $e');
      return null;
    }
  }

  Future<void> clearState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kStateKey);
    await prefs.remove(_kFinalRankingKey);
  }
}

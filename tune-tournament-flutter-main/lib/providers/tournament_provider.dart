import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'dart:collection';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/song.dart';
import '../models/tournament_song.dart';
import '../providers/music_provider.dart';
import '../services/tournament_storage_service.dart';

enum SeedingMode { sorted, random }
enum FairnessLevel { standard, wildcard }

// ---------------------------------------------------------------------------
// STATE
// ---------------------------------------------------------------------------

class TournamentState {
  final List<TournamentSong> songs;
  final TournamentSong? song1;
  final TournamentSong? song2;
  final bool isInitialized;
  final bool isFinished;
  final Set<String> comparisonHistory;
  final SeedingMode seedingMode;
  final bool transitivityEnabled;
  final List<TournamentState> matchHistory;
  final int totalMatches;
  final int completedMatches;
  final List<String> currentRoundLeftIds;
  final List<String> currentRoundRightIds;
  final List<String> nextRoundWinners;
  final List<String> nextRoundLosers;
  final int roundNumber;
  final int currentPairIndex;
  final bool anyManualMatchInCurrentRound;
  // Insert-mode metadata (binary search insertion of new songs)
  final bool isInsertMode;
  final int newSongsCount;

  TournamentState({
    this.songs = const [],
    this.song1,
    this.song2,
    this.isInitialized = false,
    this.isFinished = false,
    this.comparisonHistory = const {},
    this.seedingMode = SeedingMode.sorted,
    this.transitivityEnabled = true,
    this.matchHistory = const [],
    this.totalMatches = 0,
    this.completedMatches = 0,
    this.currentRoundLeftIds = const [],
    this.currentRoundRightIds = const [],
    this.nextRoundWinners = const [],
    this.nextRoundLosers = const [],
    this.roundNumber = 1,
    this.currentPairIndex = 0,
    this.anyManualMatchInCurrentRound = false,
    this.isInsertMode = false,
    this.newSongsCount = 0,
  });

  TournamentState copyWith({
    List<TournamentSong>? songs,
    TournamentSong? song1,
    TournamentSong? song2,
    bool? isInitialized,
    bool? isFinished,
    Set<String>? comparisonHistory,
    SeedingMode? seedingMode,
    bool? transitivityEnabled,
    List<TournamentState>? matchHistory,
    int? totalMatches,
    int? completedMatches,
    List<String>? currentRoundLeftIds,
    List<String>? currentRoundRightIds,
    List<String>? nextRoundWinners,
    List<String>? nextRoundLosers,
    int? roundNumber,
    int? currentPairIndex,
    bool? anyManualMatchInCurrentRound,
    bool? isInsertMode,
    int? newSongsCount,
  }) {
    return TournamentState(
      songs: songs ?? this.songs,
      song1: song1 ?? this.song1,
      song2: song2 ?? this.song2,
      isInitialized: isInitialized ?? this.isInitialized,
      isFinished: isFinished ?? this.isFinished,
      comparisonHistory: comparisonHistory ?? this.comparisonHistory,
      seedingMode: seedingMode ?? this.seedingMode,
      transitivityEnabled: transitivityEnabled ?? this.transitivityEnabled,
      matchHistory: matchHistory ?? this.matchHistory,
      totalMatches: totalMatches ?? this.totalMatches,
      completedMatches: completedMatches ?? this.completedMatches,
      currentRoundLeftIds: currentRoundLeftIds ?? this.currentRoundLeftIds,
      currentRoundRightIds: currentRoundRightIds ?? this.currentRoundRightIds,
      nextRoundWinners: nextRoundWinners ?? this.nextRoundWinners,
      nextRoundLosers: nextRoundLosers ?? this.nextRoundLosers,
      roundNumber: roundNumber ?? this.roundNumber,
      currentPairIndex: currentPairIndex ?? this.currentPairIndex,
      anyManualMatchInCurrentRound:
          anyManualMatchInCurrentRound ?? this.anyManualMatchInCurrentRound,
      isInsertMode: isInsertMode ?? this.isInsertMode,
      newSongsCount: newSongsCount ?? this.newSongsCount,
    );
  }
}

// ---------------------------------------------------------------------------
// NOTIFIER
// ---------------------------------------------------------------------------

class TournamentNotifier extends StateNotifier<TournamentState> {
  final Ref _ref;
  final _storage = TournamentStorageService();

  TournamentNotifier(this._ref) : super(TournamentState());

  // -------------------------------------------------------------------------
  // INITIALIZE
  // -------------------------------------------------------------------------

  Future<void> initialize(
    List<Song> library, {
    bool forceRestart = false,
    bool forceFullRerank = false,  // skip binary search, re-run full cascade
    SeedingMode seedingMode = SeedingMode.sorted,
    bool transitivityEnabled = true,
  }) async {
    if (library.isEmpty) {
      state = state.copyWith(isInitialized: true, isFinished: true);
      return;
    }

    if (state.isInitialized && !state.isFinished && !forceRestart) return;

    // Try to restore a saved in-progress tournament (skip when explicitly restarting)
    if (!forceRestart) {
      final saved = await _storage.loadState(library);
      if (saved != null && saved.isInitialized && !saved.isFinished) {
        state = saved;
        return;
      }
    }

    // When re-ranking after a finished tournament, use previous final positions as seeding
    final bool hasExistingRankings =
        forceRestart && state.isFinished && state.songs.isNotEmpty;

    List<Song> songsToPool;
    if (hasExistingRankings) {
      final positionMap = <int, int>{};
      for (final ts in state.songs) {
        if (!ts.isPlaceholder && ts.originalSong != null) {
          positionMap[ts.originalSong!.id] = ts.currentPosition;
        }
      }
      songsToPool = List<Song>.from(library)
        ..sort((a, b) {
          final posA = positionMap[a.id] ?? 999999;
          final posB = positionMap[b.id] ?? 999999;
          return posA.compareTo(posB);
        });
    } else {
      // Sort by Star Rating (Primary) and Play Count (Secondary) - User Requirement
      songsToPool = List<Song>.from(library)
        ..sort((a, b) {
          int ratingCmp = b.averageRating.compareTo(a.averageRating);
          if (ratingCmp != 0) return ratingCmp;
          int playCmp = b.playCount.compareTo(a.playCount);
          if (playCmp != 0) return playCmp;
          int artistCmp = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          if (artistCmp != 0) return artistCmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
    }

    // Build new songId → assignedNumber mapping (needed for beaten list translation on re-rank)
    final newSongIdToNum = <int, int>{};
    for (int i = 0; i < songsToPool.length; i++) {
      newSongIdToNum[songsToPool[i].id] = i + 1;
    }

    // Preserve songsBeaten relationships across re-rank by translating old assignedNumbers
    final Map<int, int> oldNumToSongId = {};
    final Map<int, List<int>> oldSongsBeatenBySongId = {};
    if (hasExistingRankings) {
      for (final ts in state.songs) {
        if (!ts.isPlaceholder && ts.originalSong != null) {
          oldNumToSongId[ts.assignedNumber] = ts.originalSong!.id;
          oldSongsBeatenBySongId[ts.originalSong!.id] = ts.songsBeaten;
        }
      }
    }

    // Build TournamentSongs with assignedNumber = 1-indexed position (1=best)
    final tournamentSongs = <TournamentSong>[];
    final activeIds = <String>[];
    for (int i = 0; i < songsToPool.length; i++) {
      final song = songsToPool[i];
      final newAssignedNum = i + 1;

      TournamentSong tSong = TournamentSong.fromSong(
        song,
        newAssignedNum,
        currentPosition: newAssignedNum,
      );

      // Preserve prior win relationships ONLY for the binary-search insert path
      // (placing new songs into an existing ranking). A full re-rank must start
      // from a clean slate, otherwise the carried-over win graph makes every
      // pair transitively determined and the tournament finishes instantly
      // without presenting a single comparison.
      if (hasExistingRankings && !forceFullRerank) {
        final oldBeaten = oldSongsBeatenBySongId[song.id];
        if (oldBeaten != null && oldBeaten.isNotEmpty) {
          final translatedBeaten = oldBeaten
              .map((oldNum) {
                final songId = oldNumToSongId[oldNum];
                return songId != null ? newSongIdToNum[songId] : null;
              })
              .whereType<int>()
              .toList();
          if (translatedBeaten.isNotEmpty) {
            tSong = tSong.copyWith(songsBeaten: translatedBeaten);
          }
        }
      }

      tournamentSongs.add(tSong);
      activeIds.add(tSong.id);
    }

    // ── BINARY SEARCH INSERTION (re-rank with new songs) ──────────────────────
    // When adding new songs to an existing ranking, bypass the full cascade and
    // use binary search to find each new song's correct position.
    // This reduces comparisons from O(N) to O(log N) per new song.
    // For 3600 songs that means ~12 comparisons instead of ~1800.
    if (hasExistingRankings && !forceFullRerank) {
      final newSongIds = <String>{};
      for (final ts in tournamentSongs) {
        if (!ts.isPlaceholder && ts.originalSong != null &&
            !oldSongsBeatenBySongId.containsKey(ts.originalSong!.id)) {
          newSongIds.add(ts.id);
        }
      }

      if (newSongIds.isNotEmpty) {
        final existingTs = tournamentSongs
            .where((s) => !s.isPlaceholder && !newSongIds.contains(s.id))
            .toList()
          ..sort((a, b) => a.currentPosition.compareTo(b.currentPosition));

        final newTs = tournamentSongs
            .where((s) => !s.isPlaceholder && newSongIds.contains(s.id))
            .toList();

        final leftIds = <String>[];
        final rightIds = <String>[];

        // For each new song, generate comparisons in binary search (pre-order) order.
        // The midpoint is presented first; transitive resolution eliminates the
        // irrelevant half after each comparison, giving O(log N) manual steps.
        void addBinaryPairs(String newId, int lo, int hi) {
          if (lo > hi) return;
          final mid = (lo + hi) ~/ 2;
          leftIds.add(newId);
          rightIds.add(existingTs[mid].id);
          addBinaryPairs(newId, lo, mid - 1);
          addBinaryPairs(newId, mid + 1, hi);
        }

        for (final ns in newTs) {
          if (existingTs.isNotEmpty) {
            addBinaryPairs(ns.id, 0, existingTs.length - 1);
          }
        }

        // Pairs between multiple new songs (if more than one was added)
        for (int i = 0; i < newTs.length - 1; i++) {
          for (int j = i + 1; j < newTs.length; j++) {
            leftIds.add(newTs[i].id);
            rightIds.add(newTs[j].id);
          }
        }

        final int realCount =
            tournamentSongs.where((s) => !s.isPlaceholder).length;
        final int pairsAmt = leftIds.length;

        state = TournamentState(
          songs: tournamentSongs,
          isInitialized: true,
          isFinished: false,
          comparisonHistory: {},
          seedingMode: seedingMode,
          transitivityEnabled: true,
          matchHistory: [],
          completedMatches: 0,
          totalMatches: realCount > 0 ? (realCount - 1) : 0,
          currentRoundLeftIds: leftIds,
          currentRoundRightIds: rightIds,
          nextRoundWinners: List.filled(pairsAmt, ''),
          nextRoundLosers: List.filled(pairsAmt, ''),
          roundNumber: 1,
          currentPairIndex: 0,
          anyManualMatchInCurrentRound: false,
          isInsertMode: true,
          newSongsCount: newTs.length,
        );

        _findNextComparison();
        return;
      }
    }
    // ──────────────────────────────────────────────────────────────────────────

    // Add dummy if odd count (Spec: Dummy ID=-1, always last position)
    if (activeIds.length % 2 != 0) {
      final dummyPos = tournamentSongs.length + 1;
      final placeholder = TournamentSong.placeholder(
        dummyPos,
        assignedNumber: -1,
      ).copyWith(id: 'dummy_placeholder_fixed');
      tournamentSongs.add(placeholder);
      activeIds.add(placeholder.id);
    }

    final int realSongsCount =
        activeIds.where((id) => !id.contains('dummy')).length;
    final int pairsAmount = activeIds.length ~/ 2;

    // Round 1: consecutive pairs S1 vs S2, S3 vs S4, ...
    final curLeftIds = <String>[];
    final curRightIds = <String>[];
    for (int i = 0; i < pairsAmount; i++) {
      curLeftIds.add(activeIds[2 * i]);
      curRightIds.add(activeIds[2 * i + 1]);
    }

    state = TournamentState(
      songs: tournamentSongs,
      isInitialized: true,
      isFinished: false,
      comparisonHistory: {},
      seedingMode: seedingMode,
      transitivityEnabled: true,
      matchHistory: [],
      completedMatches: 0,
      totalMatches: realSongsCount > 0 ? (realSongsCount - 1) : 0,
      currentRoundLeftIds: curLeftIds,
      currentRoundRightIds: curRightIds,
      nextRoundWinners: List.filled(pairsAmount, ''),
      nextRoundLosers: List.filled(pairsAmount, ''),
      roundNumber: 1,
      currentPairIndex: 0,
      anyManualMatchInCurrentRound: false,
    );

    _findNextComparison();
  }

  // -------------------------------------------------------------------------
  // UNDO
  // -------------------------------------------------------------------------

  void undo() {
    if (state.matchHistory.isEmpty) return;
    final previousState = state.matchHistory.last;
    final newHistory = List<TournamentState>.from(state.matchHistory)
      ..removeLast();
    state = previousState.copyWith(matchHistory: newHistory);
  }

  // -------------------------------------------------------------------------
  // STEP 5 — Back-Propagation (queue-based for full transitive cascade)
  // When A beats B, every song X that beat A must also learn everything B knew,
  // and every song that beat X must too, cascading all the way up the chain.
  // -------------------------------------------------------------------------

  void _backPropagate(
    List<TournamentSong> songs,
    int winnerAssignedNum,
    int loserAssignedNum,
    List<int> loserBeatenList,
  ) {
    final newKnowledge = <int>{loserAssignedNum, ...loserBeatenList};

    // Queue of assignedNumbers whose ancestors need to inherit newKnowledge
    final queue = Queue<int>()..add(winnerAssignedNum);
    final enqueued = <int>{winnerAssignedNum};

    while (queue.isNotEmpty) {
      final current = queue.removeFirst();

      for (int i = 0; i < songs.length; i++) {
        final s = songs[i];
        if (s.isPlaceholder) continue;
        if (s.assignedNumber == winnerAssignedNum) continue;
        if (s.songsBeaten.contains(current)) {
          final merged = Set<int>.from(s.songsBeaten);
          final sizeBefore = merged.length;
          merged.addAll(newKnowledge);
          if (merged.length > sizeBefore) {
            songs[i] = s.copyWith(songsBeaten: merged.toList());
            if (!enqueued.contains(s.assignedNumber)) {
              enqueued.add(s.assignedNumber);
              queue.add(s.assignedNumber);
            }
          }
        }
      }
    }
  }

  // -------------------------------------------------------------------------
  // STEP 6 — Rank Update: Shift Method (spec-exact)
  // If winner.position > loser.position:
  //   winner moves to loser's position.
  //   Songs previously at [loserPos .. winnerPos-1] shift down by 1.
  // -------------------------------------------------------------------------

  void _shiftPositions(
    List<TournamentSong> songs,
    int winnerAssignedNum,
    int loserAssignedNum,
  ) {
    final wIdx = songs.indexWhere((s) => s.assignedNumber == winnerAssignedNum);
    final lIdx = songs.indexWhere((s) => s.assignedNumber == loserAssignedNum);
    if (wIdx == -1 || lIdx == -1) return;
    if (songs[wIdx].isPlaceholder || songs[lIdx].isPlaceholder) return;

    final winnerPos = songs[wIdx].currentPosition;
    final loserPos = songs[lIdx].currentPosition;

    // No change if winner is already ranked above (or equal to) loser
    if (winnerPos <= loserPos) return;

    // Shift: winner slides up to loserPos;
    // songs in range [loserPos, winnerPos-1] each shift down by 1.
    for (int i = 0; i < songs.length; i++) {
      if (songs[i].isPlaceholder) continue;
      final pos = songs[i].currentPosition;
      if (songs[i].assignedNumber == winnerAssignedNum) {
        songs[i] = songs[i].copyWith(currentPosition: loserPos);
      } else if (pos >= loserPos && pos < winnerPos) {
        songs[i] = songs[i].copyWith(currentPosition: pos + 1);
      }
    }
  }

  // -------------------------------------------------------------------------
  // FIND NEXT COMPARISON
  // -------------------------------------------------------------------------

  void _findNextComparison() {
    var activeLeftIds = List<String>.from(state.currentRoundLeftIds);
    var activeRightIds = List<String>.from(state.currentRoundRightIds);
    var nextWinners = List<String>.from(state.nextRoundWinners);
    var nextLosers = List<String>.from(state.nextRoundLosers);
    var currentPairIdx = state.currentPairIndex;
    int roundNum = state.roundNumber;
    int compMatches = state.completedMatches;
    var updatedSongs = List<TournamentSong>.from(state.songs);
    var newHistory = Set<String>.from(state.comparisonHistory);
    bool anyManual = state.anyManualMatchInCurrentRound;

    int pairsAmount = activeLeftIds.length;

    while (true) {
      // ---- End of round ----
      if (currentPairIdx >= pairsAmount) {
        // Universal termination check: all pairs must be transitively determined.
        // This catches cases where the cascade terminates before a bottom-seeded
        // song has been compared (directly or transitively) against every other song.
        final undetermined = _findUndeterminedPairs(updatedSongs);
        if (undetermined.isEmpty) {
          updatedSongs.removeWhere((s) => s.isPlaceholder);
          // Rank by transitive win count. At termination every pair is
          // determined, so win counts are unique and yield the correct total
          // order — unlike the incrementally-shifted currentPosition, which can
          // drift when a song you beat later climbs above you. Renumber
          // currentPosition (1 = best) so it stays consistent with the ranking.
          updatedSongs.sort((a, b) {
            final byWins = b.songsBeaten.length.compareTo(a.songsBeaten.length);
            if (byWins != 0) return byWins;
            return a.currentPosition.compareTo(b.currentPosition);
          });
          for (int i = 0; i < updatedSongs.length; i++) {
            updatedSongs[i] =
                updatedSongs[i].copyWith(currentPosition: i + 1);
          }
          state = state.copyWith(
            songs: updatedSongs,
            isFinished: true,
            song1: null,
            song2: null,
            comparisonHistory: newHistory,
          );
          _storage.saveState(state);
          return;
        }

        roundNum++;
        currentPairIdx = 0;

        state = state.copyWith(
          roundNumber: roundNum,
          currentPairIndex: 0,
          anyManualMatchInCurrentRound: false,
        );

        if (!anyManual) {
          // Cascade produced no manual matches but ordering is incomplete.
          // Build a cleanup round directly from the undetermined pairs.
          pairsAmount = undetermined.length;
          activeLeftIds = undetermined.map((p) => p[0].id).toList();
          activeRightIds = undetermined.map((p) => p[1].id).toList();
          nextWinners = List.filled(pairsAmount, '');
          nextLosers = List.filled(pairsAmount, '');
          anyManual = false;
          continue;
        }

        // Normal cascade round:
        // Left  = losers of current round
        // Right = winners[1..last], then Dummy only if losers count is odd
        anyManual = false;
        const dummyId = 'dummy_placeholder_fixed';
        final needsDummy = pairsAmount % 2 == 1;
        if (needsDummy && !updatedSongs.any((s) => s.id == dummyId)) {
          updatedSongs.add(
            TournamentSong.placeholder(
              updatedSongs.length + 1,
              assignedNumber: -1,
            ).copyWith(id: dummyId),
          );
        }

        final newLeft = List<String>.from(nextLosers);
        final newRight = List<String>.filled(pairsAmount, '');
        for (int i = 0; i < pairsAmount - 1; i++) {
          newRight[i] = nextWinners[i + 1];
        }
        if (needsDummy) {
          newRight[pairsAmount - 1] = dummyId;
        }

        activeLeftIds = newLeft;
        activeRightIds = newRight;
        nextWinners = List.filled(pairsAmount, '');
        nextLosers = List.filled(pairsAmount, '');
        continue;
      }

      final id1 = activeLeftIds[currentPairIdx];
      final id2 = activeRightIds[currentPairIdx];

      // ---- Empty slot: auto-advance non-empty side ----
      if (id1.isEmpty || id2.isEmpty) {
        nextWinners[currentPairIdx] = id1.isEmpty ? id2 : id1;
        nextLosers[currentPairIdx] = id1.isEmpty ? id1 : id2;
        currentPairIdx++;
        continue;
      }

      final s1Idx = updatedSongs.indexWhere((s) => s.id == id1);
      final s2Idx = updatedSongs.indexWhere((s) => s.id == id2);

      // ---- Song not found: auto-advance the other ----
      if (s1Idx == -1 || s2Idx == -1) {
        nextWinners[currentPairIdx] = s1Idx == -1 ? id2 : id1;
        nextLosers[currentPairIdx] = s1Idx == -1 ? id1 : id2;
        currentPairIdx++;
        continue;
      }

      final s1 = updatedSongs[s1Idx];
      final s2 = updatedSongs[s2Idx];

      final bool isS1Dummy = s1.id.contains('dummy_placeholder_fixed');
      final bool isS2Dummy = s2.id.contains('dummy_placeholder_fixed');

      // ---- STEP 1: Dummy Check ----
      // Real song wins automatically; NO beaten list update needed for Dummy (spec).
      if (isS1Dummy || isS2Dummy) {
        final autoWinner = isS1Dummy ? s2 : s1;
        final autoLoser = isS1Dummy ? s1 : s2;
        nextWinners[currentPairIdx] = autoWinner.id;
        nextLosers[currentPairIdx] = autoLoser.id;

        // NO beaten list update needed for Dummy wins (spec)
        currentPairIdx++;
        continue;
      }

      // ---- STEP 2: Transitive Check (Auto-Skip) ----
      // The result is already captured in songsBeaten lists — no separate history check needed.
      if (s1.songsBeaten.contains(s2.assignedNumber)) {
        nextWinners[currentPairIdx] = s1.id;
        nextLosers[currentPairIdx] = s2.id;
        currentPairIdx++;
        continue;
      }
      if (s2.songsBeaten.contains(s1.assignedNumber)) {
        nextWinners[currentPairIdx] = s2.id;
        nextLosers[currentPairIdx] = s1.id;
        currentPairIdx++;
        continue;
      }

      // ---- STEP 3: Manual Selection needed — present to user ----
      state = state.copyWith(
        songs: updatedSongs,
        song1: s1,
        song2: s2,
        currentRoundLeftIds: activeLeftIds,
        currentRoundRightIds: activeRightIds,
        nextRoundWinners: nextWinners,
        nextRoundLosers: nextLosers,
        roundNumber: roundNum,
        currentPairIndex: currentPairIdx,
        completedMatches: compMatches,
        comparisonHistory: newHistory,
      );
      return;
    }
  }

  // -------------------------------------------------------------------------
  // SUBMIT COMPARISON (manual vote)
  // -------------------------------------------------------------------------

  void submitComparison(TournamentSong winner) {
    final actualS1 = state.song1;
    final actualS2 = state.song2;
    if (actualS1 == null || actualS2 == null) return;
    if (winner.id != actualS1.id && winner.id != actualS2.id) return;

    final loser = (winner.id == actualS1.id) ? actualS2 : actualS1;

    // Save state for undo
    final history = List<TournamentState>.from(state.matchHistory)..add(state);
    final newHistory = Set<String>.from(state.comparisonHistory);
    newHistory.add(_pairKey(actualS1.assignedNumber, actualS2.assignedNumber));

    var updatedSongs = List<TournamentSong>.from(state.songs);
    var nextWinners = List<String>.from(state.nextRoundWinners);
    var nextLosers = List<String>.from(state.nextRoundLosers);

    nextWinners[state.currentPairIndex] = winner.id;
    nextLosers[state.currentPairIndex] = loser.id;

    _applyWin(updatedSongs, winner, loser);

    state = state.copyWith(
      songs: updatedSongs,
      comparisonHistory: newHistory,
      matchHistory: history,
      nextRoundWinners: nextWinners,
      nextRoundLosers: nextLosers,
      anyManualMatchInCurrentRound: true,
      completedMatches: state.completedMatches + 1,
      currentPairIndex: state.currentPairIndex + 1,
    );

    // Persist win for API side-effect
    if (winner.originalSong != null && loser.originalSong != null &&
        !winner.id.contains('dummy_placeholder_fixed') &&
        !loser.id.contains('dummy_placeholder_fixed')) {
      _ref.read(musicActionProvider.notifier).submitComparison(
        winner.originalSong!.id,
        loser.originalSong!.id,
        winner.originalSong!.id,
      );
    }

    _findNextComparison();
    _saveState();
  }

  void _applyWin(List<TournamentSong> songs, TournamentSong winner, TournamentSong loser) {
    final winnerIdx = songs.indexWhere((s) => s.id == winner.id);
    final loserIdx = songs.indexWhere((s) => s.id == loser.id);

    if (winnerIdx == -1 || loserIdx == -1) return;

    final loserAssignedNum = songs[loserIdx].assignedNumber;
    final winnerAssignedNum = songs[winnerIdx].assignedNumber;
    final loserBeatenList = List<int>.from(songs[loserIdx].songsBeaten);

    // STEP 4: Direct Inheritance
    final winnersBeaten = Set<int>.from(songs[winnerIdx].songsBeaten);
    winnersBeaten.add(loserAssignedNum);
    winnersBeaten.addAll(loserBeatenList);

    songs[winnerIdx] = songs[winnerIdx].copyWith(
      songsBeaten: winnersBeaten.toList(),
      isCompared: true,
    );
    songs[loserIdx] = songs[loserIdx].copyWith(
      isCompared: true,
    );

    // STEP 5: Back-Propagation (queue-based full cascade)
    _backPropagate(
      songs,
      winnerAssignedNum,
      loserAssignedNum,
      loserBeatenList,
    );

    // STEP 6: Rank Update — Shift Method (spec-exact)
    // Dummy never moves (Step 6 spec)
    if (!winner.isPlaceholder && !loser.isPlaceholder) {
      _shiftPositions(songs, winnerAssignedNum, loserAssignedNum);
    }
  }

  String _pairKey(int id1, int id2) {
    final ids = [id1, id2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  // Returns every pair of real songs where neither has beaten the other
  // (directly or transitively). An empty list means the ordering is complete.
  List<List<TournamentSong>> _findUndeterminedPairs(List<TournamentSong> songs) {
    final real = songs.where((s) => !s.isPlaceholder).toList();
    final pairs = <List<TournamentSong>>[];
    for (int i = 0; i < real.length; i++) {
      for (int j = i + 1; j < real.length; j++) {
        final a = real[i];
        final b = real[j];
        if (!a.songsBeaten.contains(b.assignedNumber) &&
            !b.songsBeaten.contains(a.assignedNumber)) {
          pairs.add([a, b]);
        }
      }
    }
    return pairs;
  }

  void _saveState() {
    _storage.saveState(state);
  }

  void syncWithLibrary(List<Song> librarySongs) {
    if (!state.isInitialized) return;
  }
}

// ---------------------------------------------------------------------------
// PROVIDERS
// ---------------------------------------------------------------------------

final tournamentProvider =
    StateNotifierProvider<TournamentNotifier, TournamentState>((ref) {
  return TournamentNotifier(ref);
});

// ---------------------------------------------------------------------------
// COMPARISON WINS (kept for API compatibility; updated from currentPosition)
// ---------------------------------------------------------------------------

class ComparisonWinsNotifier extends StateNotifier<Map<int, int>> {
  ComparisonWinsNotifier() : super({}) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('comparison_wins_map');
    if (jsonStr != null) {
      try {
        final Map<String, dynamic> map = jsonDecode(jsonStr);
        state = map.map((k, v) => MapEntry(int.parse(k), v as int));
      } catch (e) {
        // ignore
      }
    }
  }

  Future<void> updateAllWins(Map<int, int> newWinsMap) async {
    final newState = Map<int, int>.from(state);
    newWinsMap.forEach((songId, count) {
      if (count > (newState[songId] ?? 0)) {
        newState[songId] = count;
      }
    });
    state = newState;
    final prefs = await SharedPreferences.getInstance();
    final stringMap = newState.map((k, v) => MapEntry(k.toString(), v));
    await prefs.setString('comparison_wins_map', jsonEncode(stringMap));
  }
}

final comparisonWinsProvider =
    StateNotifierProvider<ComparisonWinsNotifier, Map<int, int>>((ref) {
  return ComparisonWinsNotifier();
});

// ---------------------------------------------------------------------------
// PERSISTED RANKING PROVIDER
// Loads the last-saved final songId→position map from SharedPreferences.
// This enables immediate ranking restoration at app startup before initialize()
// is ever called on the TournamentNotifier.
// ---------------------------------------------------------------------------

class _PersistedRankingNotifier extends StateNotifier<Map<int, int>> {
  final _storage = TournamentStorageService();

  _PersistedRankingNotifier() : super(const {}) {
    _load();
  }

  Future<void> _load() async {
    final map = await _storage.loadFinalRanking();
    if (map != null && map.isNotEmpty) {
      state = map;
    }
  }

  void update(Map<int, int> newMap) {
    if (newMap.isEmpty) return;
    state = newMap;
  }
}

final persistedRankingProvider =
    StateNotifierProvider<_PersistedRankingNotifier, Map<int, int>>((ref) {
  return _PersistedRankingNotifier();
});


// ---------------------------------------------------------------------------
// RANKINGS PROVIDER
// Ranked by currentPosition when tournament finished; alphabetical otherwise.
// ---------------------------------------------------------------------------

// Songs in the library that aren't in the current finished ranking.
// Empty when no tournament has completed yet (nothing to compare against).
final unrankedSongsProvider = Provider<List<Song>>((ref) {
  final tournamentState = ref.watch(tournamentProvider);
  final libraryAsync = ref.watch(musicLibraryProvider(null));

  return libraryAsync.maybeWhen(
    data: (songs) {
      if (songs.isEmpty) return <Song>[];
      if (!tournamentState.isFinished || tournamentState.songs.isEmpty) {
        return <Song>[];
      }
      final rankedIds = tournamentState.songs
          .where((s) => !s.isPlaceholder && s.originalSong != null)
          .map((s) => s.originalSong!.id)
          .toSet();
      return songs.where((s) => !rankedIds.contains(s.id)).toList();
    },
    orElse: () => <Song>[],
  );
});

final tournamentRankingsProvider = Provider<List<Song>>((ref) {
  final tournamentState = ref.watch(tournamentProvider);
  final libraryAsync = ref.watch(musicLibraryProvider(null));
  // Persisted ranking map (loaded from SharedPreferences at startup).
  final persistedMap = ref.watch(persistedRankingProvider);

  return libraryAsync.maybeWhen(
    data: (songs) {
      if (songs.isEmpty) return <Song>[];

      // Prefer the live in-memory tournament result when finished.
      if (tournamentState.isFinished && tournamentState.songs.isNotEmpty) {
        final positionMap = <int, int>{};
        for (final ts in tournamentState.songs) {
          if (!ts.isPlaceholder && ts.originalSong != null) {
            positionMap[ts.originalSong!.id] = ts.currentPosition;
          }
        }
        // Sync persisted map so future restarts see the latest result.
        ref.read(persistedRankingProvider.notifier).update(positionMap);
        final sorted = List<Song>.from(songs);
        sorted.sort((a, b) {
          final posA = positionMap[a.id] ?? 999999;
          final posB = positionMap[b.id] ?? 999999;
          return posA.compareTo(posB);
        });
        return sorted;
      }

      // Fallback 1: persisted ranking from a previous session.
      if (persistedMap.isNotEmpty) {
        final sorted = List<Song>.from(songs);
        sorted.sort((a, b) {
          final posA = persistedMap[a.id] ?? 999999;
          final posB = persistedMap[b.id] ?? 999999;
          return posA.compareTo(posB);
        });
        return sorted;
      }

      // Fallback 2: alphabetical (no ranking available yet).
      final sorted = List<Song>.from(songs);
      sorted.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      return sorted;
    },
    orElse: () => [],
  );
});

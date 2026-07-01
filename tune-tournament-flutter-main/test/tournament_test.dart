import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tournament/providers/tournament_provider.dart';
import 'package:tournament/models/song.dart';
import 'package:tournament/models/tournament_song.dart';
import 'package:tournament/providers/music_provider.dart';
import 'package:tournament/services/music_service.dart';

class MockMusicService implements MusicService {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #submitComparison) {
      return Future.value(true);
    }
    return null;
  }
}

void main() {
  test('Simulate Cascade Tournament and reproduce termination bug', () async {
    // Define the 12 songs with their names
    // True ranking order:
    final List<String> trueRankingOrder = [
      'Song 1',
      'Song 2',
      'Song 3',
      'Song 4',
      'Evil Woman',
      'Foolin',
      'Gimme Shelter',
      'Heartache Tonight',
      "I know I'm losing you",
      'Jackie Blue',
      'Mama',
      'King of Pain',
    ];

    int getTrueRank(String title) {
      final index = trueRankingOrder.indexOf(title);
      if (index == -1) return 999;
      return index + 1;
    }

    final songsList = [
      Song(id: 1, title: 'Song 1', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '1', ratingScore: 1200.0, averageRating: 5.0, playCount: 10),
      Song(id: 2, title: 'Song 2', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '2', ratingScore: 1200.0, averageRating: 5.0, playCount: 9),
      Song(id: 3, title: 'Song 3', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '3', ratingScore: 1200.0, averageRating: 5.0, playCount: 8),
      Song(id: 4, title: 'Song 4', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '4', ratingScore: 1200.0, averageRating: 5.0, playCount: 7),
      Song(id: 6, title: 'Foolin', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '6', ratingScore: 1200.0, averageRating: 4.0, playCount: 6),
      Song(id: 5, title: 'Evil Woman', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '5', ratingScore: 1200.0, averageRating: 4.0, playCount: 5),
      Song(id: 8, title: 'Heartache Tonight', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '8', ratingScore: 1200.0, averageRating: 4.0, playCount: 4),
      Song(id: 12, title: 'King of Pain', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '12', ratingScore: 1200.0, averageRating: 4.0, playCount: 3),
      Song(id: 9, title: "I know I'm losing you", artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '9', ratingScore: 1200.0, averageRating: 4.0, playCount: 2),
      Song(id: 11, title: 'Mama', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '11', ratingScore: 1200.0, averageRating: 4.0, playCount: 1),
      Song(id: 10, title: 'Jackie Blue', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '10', ratingScore: 1200.0, averageRating: 4.0, playCount: 0),
      Song(id: 7, title: 'Gimme Shelter', artist: 'Artist', durationMs: 180000, sourcePlatform: 'spotify', externalId: '7', ratingScore: 1200.0, averageRating: 3.0, playCount: 0),
    ];

    final container = ProviderContainer(
      overrides: [
        musicServiceProvider.overrideWithValue(MockMusicService()),
      ],
    );

    final notifier = container.read(tournamentProvider.notifier);

    // Initialize tournament
    await notifier.initialize(songsList, forceRestart: true, transitivityEnabled: true);

    int step = 0;
    while (!container.read(tournamentProvider).isFinished && step < 200) {
      final state = container.read(tournamentProvider);
      final s1 = state.song1;
      final s2 = state.song2;

      if (s1 == null || s2 == null) {
        fail('Tournament is not finished but current compared songs are null');
      }

      // Determine the winner based on true rank
      final s1Rank = getTrueRank(s1.title);
      final s2Rank = getTrueRank(s2.title);

      final winner = s1Rank < s2Rank ? s1 : s2;
      print('Step $step (Round ${state.roundNumber}, Pair ${state.currentPairIndex}): comparing "${s1.title}" (true rank $s1Rank) vs "${s2.title}" (true rank $s2Rank) -> winner: "${winner.title}"');

      notifier.submitComparison(winner);
      step++;
    }

    final finalState = container.read(tournamentProvider);
    print('\nTournament Finished: ${finalState.isFinished} in $step steps.');
    print('Final Song Order:');
    for (int i = 0; i < finalState.songs.length; i++) {
      final song = finalState.songs[i];
      print('${i + 1}. ${song.title} (assigned: ${song.assignedNumber}, pos: ${song.currentPosition})');
    }
  });
}

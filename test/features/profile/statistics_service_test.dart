import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/features/profile/data/services/statistics_service.dart';
import 'package:chkobba_tn/features/profile/domain/models/player_career_stats.dart';

MatchResultRecord _match({
  required String id,
  required String outcome,
  int playerScore = 21,
  int opponentScore = 15,
  int chkobbas = 2,
  int carta = 1,
  int dinari = 1,
  int haya = 1,
  int bermila = 0,
  String mode = '1v1',
  String source = 'offline',
  DateTime? playedAt,
}) {
  return MatchResultRecord(
    matchId: id,
    source: source,
    mode: mode,
    aiDifficulty: source == 'offline' ? 'medium' : null,
    outcome: outcome,
    playerScore: playerScore,
    opponentScore: opponentScore,
    targetScore: 21,
    roundsPlayed: 3,
    cardsCaptured: 22,
    chkobbas: chkobbas,
    hasElHaya: haya > 0,
    cartaPoints: carta,
    dinariPoints: dinari,
    elHayaPoints: haya,
    bermilaPoints: bermila,
    highestRoundScore: playerScore,
    durationSeconds: 180,
    playedAt: playedAt ?? DateTime(2026, 12, 14, 10, 0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StatisticsService Account Isolation, Idempotency & Career Stats', () {
    test(
        'separates guest, user A, and user B stats strictly without cross-leak',
        () async {
      final statsService = StatisticsService(
        remoteFetchResults: (_) async => const [],
        remoteSyncOffline: (_) async {},
      );

      await statsService.syncWithAccount(userId: null, isAnonymous: true);
      await statsService
          .recordMatchResult(_match(id: 'm_guest', outcome: 'win'));
      expect(statsService.stats.matchesPlayed, 1);

      await statsService.syncWithAccount(userId: 'user_A', isAnonymous: false);
      expect(statsService.stats.matchesPlayed, 0);
      await statsService.recordMatchResult(_match(id: 'm_a1', outcome: 'win'));
      await statsService.recordMatchResult(
          _match(id: 'm_a2', outcome: 'loss', playerScore: 14));
      expect(statsService.stats.matchesPlayed, 2);
      expect(statsService.stats.wins, 1);
      expect(statsService.stats.losses, 1);

      await statsService.syncWithAccount(userId: 'user_B', isAnonymous: false);
      expect(statsService.stats.matchesPlayed, 0);
    });

    test(
        'enforces idempotent recording by matchId and supports safe guest migration',
        () async {
      final statsService = StatisticsService(
        remoteFetchResults: (_) async => const [],
        remoteSyncOffline: (_) async {},
      );

      await statsService.syncWithAccount(userId: null, isAnonymous: true);
      final inserted1 = await statsService.recordMatchResult(
        _match(id: 'dup_1', outcome: 'win', mode: '2v2'),
      );
      final inserted2 = await statsService.recordMatchResult(
        _match(id: 'dup_1', outcome: 'win', mode: '2v2'),
      );
      expect(inserted1, isTrue);
      expect(inserted2, isFalse);
      expect(statsService.stats.matchesPlayed, 1);

      await statsService.syncWithAccount(
          userId: 'user_real', isAnonymous: false);
      final migrated = await statsService.migrateGuestToAccount('user_real');
      expect(migrated, 1);
      expect(statsService.stats.matchesPlayed, 1);
      expect(statsService.stats.mode2v2Stats.wins, 1);

      // Repeating migration transfers 0 duplicates
      expect(await statsService.migrateGuestToAccount('user_real'), 0);
    });

    test(
        'PlayerCareerStats accurately computes streaks, abandoned matches, and 5 categories',
        () {
      final agg = PlayerCareerStats.fromRecords([
        _match(id: '1', outcome: 'win', playedAt: DateTime(2026, 1, 1)),
        _match(id: '2', outcome: 'win', playedAt: DateTime(2026, 1, 2)),
        _match(id: '3', outcome: 'loss', playedAt: DateTime(2026, 1, 3)),
        _match(id: '4', outcome: 'win', playedAt: DateTime(2026, 1, 4)),
        _match(id: '5', outcome: 'abandoned', playedAt: DateTime(2026, 1, 5)),
      ]);

      expect(agg.matchesPlayed, 5);
      expect(agg.wins, 3);
      expect(agg.losses, 1);
      expect(agg.abandonedMatches, 1);
      expect(agg.bestWinStreak, 2);
      expect(agg.currentWinStreak, 0);
      expect(agg.totalChkobbas, 10);
      expect(agg.cartaPoints, 5);
      expect(agg.dinariPoints, 5);
      expect(agg.sevenOfDiamondsPoints, 5);
    });
  });
}

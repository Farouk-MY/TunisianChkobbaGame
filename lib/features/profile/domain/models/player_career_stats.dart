import 'package:equatable/equatable.dart';

/// Immutable record of one finished or abandoned Chkobba match belonging to one user/guest.
class MatchResultRecord extends Equatable {
  final String matchId;
  final String source; // 'offline', 'offline_migrated', 'online_authoritative'
  final String mode; // '1v1', '2v2'
  final String?
      aiDifficulty; // 'easy', 'medium', 'hard', 'expert', null for online
  final String outcome; // 'win', 'loss', 'draw', 'abandoned'
  final int playerScore;
  final int opponentScore;
  final int targetScore;
  final int roundsPlayed;
  final int cardsCaptured;
  final int chkobbas;
  final bool hasElHaya;
  final int cartaPoints;
  final int dinariPoints;
  final int elHayaPoints;
  final int bermilaPoints;
  final int highestRoundScore;
  final int durationSeconds;
  final DateTime playedAt;

  const MatchResultRecord({
    required this.matchId,
    required this.source,
    required this.mode,
    this.aiDifficulty,
    required this.outcome,
    required this.playerScore,
    required this.opponentScore,
    required this.targetScore,
    required this.roundsPlayed,
    required this.cardsCaptured,
    required this.chkobbas,
    required this.hasElHaya,
    required this.cartaPoints,
    required this.dinariPoints,
    required this.elHayaPoints,
    required this.bermilaPoints,
    required this.highestRoundScore,
    required this.durationSeconds,
    required this.playedAt,
  });

  bool get isWin => outcome == 'win';
  bool get isLoss => outcome == 'loss';
  bool get isDraw => outcome == 'draw';
  bool get isAbandoned => outcome == 'abandoned';
  bool get isOnline => source == 'online_authoritative';

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'source': source,
        'mode': mode,
        'aiDifficulty': aiDifficulty,
        'outcome': outcome,
        'playerScore': playerScore,
        'opponentScore': opponentScore,
        'targetScore': targetScore,
        'roundsPlayed': roundsPlayed,
        'cardsCaptured': cardsCaptured,
        'chkobbas': chkobbas,
        'hasElHaya': hasElHaya,
        'cartaPoints': cartaPoints,
        'dinariPoints': dinariPoints,
        'elHayaPoints': elHayaPoints,
        'bermilaPoints': bermilaPoints,
        'highestRoundScore': highestRoundScore,
        'durationSeconds': durationSeconds,
        'playedAt': playedAt.toIso8601String(),
      };

  factory MatchResultRecord.fromJson(Map<String, dynamic> json) {
    return MatchResultRecord(
      matchId: json['matchId'] as String? ??
          json['match_id'] as String? ??
          'legacy_${json['playedAt'] ?? json['played_at'] ?? ''}',
      source: json['source'] as String? ?? 'offline',
      mode: json['mode'] as String? ?? '1v1',
      aiDifficulty:
          json['aiDifficulty'] as String? ?? json['ai_difficulty'] as String?,
      outcome: json['outcome'] as String? ?? 'loss',
      playerScore:
          json['playerScore'] as int? ?? json['player_score'] as int? ?? 0,
      opponentScore:
          json['opponentScore'] as int? ?? json['opponent_score'] as int? ?? 0,
      targetScore:
          json['targetScore'] as int? ?? json['target_score'] as int? ?? 21,
      roundsPlayed:
          json['roundsPlayed'] as int? ?? json['rounds_played'] as int? ?? 0,
      cardsCaptured:
          json['cardsCaptured'] as int? ?? json['cards_captured'] as int? ?? 0,
      chkobbas: json['chkobbas'] as int? ?? 0,
      hasElHaya:
          json['hasElHaya'] as bool? ?? json['has_el_haya'] as bool? ?? false,
      cartaPoints:
          json['cartaPoints'] as int? ?? json['carta_points'] as int? ?? 0,
      dinariPoints:
          json['dinariPoints'] as int? ?? json['dinari_points'] as int? ?? 0,
      elHayaPoints:
          json['elHayaPoints'] as int? ?? json['el_haya_points'] as int? ?? 0,
      bermilaPoints:
          json['bermilaPoints'] as int? ?? json['bermila_points'] as int? ?? 0,
      highestRoundScore: json['highestRoundScore'] as int? ??
          json['highest_round_score'] as int? ??
          0,
      durationSeconds: json['durationSeconds'] as int? ??
          json['duration_seconds'] as int? ??
          0,
      playedAt: DateTime.tryParse(
            (json['playedAt'] ?? json['played_at'] ?? '').toString(),
          ) ??
          DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
        matchId,
        source,
        mode,
        aiDifficulty,
        outcome,
        playerScore,
        opponentScore,
        targetScore,
        roundsPlayed,
        cardsCaptured,
        chkobbas,
        hasElHaya,
        cartaPoints,
        dinariPoints,
        elHayaPoints,
        bermilaPoints,
        highestRoundScore,
        durationSeconds,
        playedAt,
      ];
}

class ModeStatsBucket extends Equatable {
  final int played;
  final int wins;
  final int losses;
  final int draws;
  final int abandoned;

  const ModeStatsBucket({
    this.played = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.abandoned = 0,
  });

  double get winRate => played > 0 ? (wins / played * 100.0) : 0.0;

  ModeStatsBucket add(MatchResultRecord r) {
    return ModeStatsBucket(
      played: played + 1,
      wins: wins + (r.isWin ? 1 : 0),
      losses: losses + (r.isLoss ? 1 : 0),
      draws: draws + (r.isDraw ? 1 : 0),
      abandoned: abandoned + (r.isAbandoned ? 1 : 0),
    );
  }

  @override
  List<Object?> get props => [played, wins, losses, draws, abandoned];
}

/// Complete aggregated career statistics computed deterministically from deduplicated match results.
class PlayerCareerStats extends Equatable {
  final int matchesPlayed;
  final int wins;
  final int losses;
  final int draws;
  final int abandonedMatches;
  final int totalRounds;
  final int totalCardsCaptured;
  final int totalChkobbas;
  final int elHayaCount;
  final int cartaPoints;
  final int dinariPoints;
  final int sevenOfDiamondsPoints;
  final int bermilaPoints;
  final int highestMatchScore;
  final int highestRoundScore;
  final int currentWinStreak;
  final int bestWinStreak;
  final int totalPlayTimeSeconds;
  final ModeStatsBucket offlineStats;
  final ModeStatsBucket onlineStats;
  final ModeStatsBucket mode1v1Stats;
  final ModeStatsBucket mode2v2Stats;
  final Map<String, ModeStatsBucket> aiDifficultyStats;

  const PlayerCareerStats({
    this.matchesPlayed = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.abandonedMatches = 0,
    this.totalRounds = 0,
    this.totalCardsCaptured = 0,
    this.totalChkobbas = 0,
    this.elHayaCount = 0,
    this.cartaPoints = 0,
    this.dinariPoints = 0,
    this.sevenOfDiamondsPoints = 0,
    this.bermilaPoints = 0,
    this.highestMatchScore = 0,
    this.highestRoundScore = 0,
    this.currentWinStreak = 0,
    this.bestWinStreak = 0,
    this.totalPlayTimeSeconds = 0,
    this.offlineStats = const ModeStatsBucket(),
    this.onlineStats = const ModeStatsBucket(),
    this.mode1v1Stats = const ModeStatsBucket(),
    this.mode2v2Stats = const ModeStatsBucket(),
    this.aiDifficultyStats = const {},
  });

  double get winRate =>
      matchesPlayed > 0 ? (wins / matchesPlayed * 100.0) : 0.0;

  factory PlayerCareerStats.fromRecords(List<MatchResultRecord> rawRecords) {
    if (rawRecords.isEmpty) return const PlayerCareerStats();

    // Sort chronologically ascending to compute accurate win streaks.
    final records = List<MatchResultRecord>.from(rawRecords)
      ..sort((a, b) => a.playedAt.compareTo(b.playedAt));

    var played = 0;
    var wins = 0;
    var losses = 0;
    var draws = 0;
    var abandoned = 0;
    var rounds = 0;
    var cards = 0;
    var chk = 0;
    var haya = 0;
    var cartaPts = 0;
    var dinariPts = 0;
    var hayaPts = 0;
    var bermilaPts = 0;
    var maxMatch = 0;
    var maxRound = 0;
    var curStreak = 0;
    var bestStreak = 0;
    var durationSec = 0;

    var offBucket = const ModeStatsBucket();
    var onBucket = const ModeStatsBucket();
    var bucket1v1 = const ModeStatsBucket();
    var bucket2v2 = const ModeStatsBucket();
    final diffMap = <String, ModeStatsBucket>{};

    for (final r in records) {
      played += 1;
      if (r.isWin) {
        wins += 1;
        curStreak += 1;
        if (curStreak > bestStreak) bestStreak = curStreak;
      } else {
        curStreak = 0;
        if (r.isLoss) losses += 1;
        if (r.isDraw) draws += 1;
        if (r.isAbandoned) abandoned += 1;
      }

      rounds += r.roundsPlayed;
      cards += r.cardsCaptured;
      chk += r.chkobbas;
      if (r.hasElHaya || r.elHayaPoints > 0) haya += 1;
      cartaPts += r.cartaPoints;
      dinariPts += r.dinariPoints;
      hayaPts += r.elHayaPoints;
      bermilaPts += r.bermilaPoints;
      if (r.playerScore > maxMatch) maxMatch = r.playerScore;
      if (r.highestRoundScore > maxRound) maxRound = r.highestRoundScore;
      durationSec += r.durationSeconds;

      if (r.isOnline) {
        onBucket = onBucket.add(r);
      } else {
        offBucket = offBucket.add(r);
      }

      if (r.mode == '2v2') {
        bucket2v2 = bucket2v2.add(r);
      } else {
        bucket1v1 = bucket1v1.add(r);
      }

      if (r.aiDifficulty != null && r.aiDifficulty!.isNotEmpty) {
        final key = r.aiDifficulty!;
        diffMap[key] = (diffMap[key] ?? const ModeStatsBucket()).add(r);
      }
    }

    return PlayerCareerStats(
      matchesPlayed: played,
      wins: wins,
      losses: losses,
      draws: draws,
      abandonedMatches: abandoned,
      totalRounds: rounds,
      totalCardsCaptured: cards,
      totalChkobbas: chk,
      elHayaCount: haya,
      cartaPoints: cartaPts,
      dinariPoints: dinariPts,
      sevenOfDiamondsPoints: hayaPts,
      bermilaPoints: bermilaPts,
      highestMatchScore: maxMatch,
      highestRoundScore: maxRound,
      currentWinStreak: curStreak,
      bestWinStreak: bestStreak,
      totalPlayTimeSeconds: durationSec,
      offlineStats: offBucket,
      onlineStats: onBucket,
      mode1v1Stats: bucket1v1,
      mode2v2Stats: bucket2v2,
      aiDifficultyStats: Map.unmodifiable(diffMap),
    );
  }

  @override
  List<Object?> get props => [
        matchesPlayed,
        wins,
        losses,
        draws,
        abandonedMatches,
        totalRounds,
        totalCardsCaptured,
        totalChkobbas,
        elHayaCount,
        cartaPoints,
        dinariPoints,
        sevenOfDiamondsPoints,
        bermilaPoints,
        highestMatchScore,
        highestRoundScore,
        currentWinStreak,
        bestWinStreak,
        totalPlayTimeSeconds,
        offlineStats,
        onlineStats,
        mode1v1Stats,
        mode2v2Stats,
        aiDifficultyStats,
      ];
}

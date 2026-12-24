import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/services/game_history_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../domain/models/player_career_stats.dart';

typedef RemoteFetchMatchResultsFn = Future<List<Map<String, dynamic>>> Function(
  String userId,
);
typedef RemoteSyncOfflineResultFn = Future<void> Function(
  MatchResultRecord record,
);

/// User-scoped career statistics & match history repository.
///
/// Guarantees:
/// - Authenticated users and offline guests have strictly isolated storage keys.
/// - Legacy unscoped `GameHistoryService` entries import safely once into the local guest bucket.
/// - `recordMatchResult` is idempotent by `(matchId, ownerKey)`.
/// - Guest-to-account migration transfers local guest history cleanly without duplicates.
class StatisticsService extends ChangeNotifier {
  StatisticsService({
    RemoteFetchMatchResultsFn? remoteFetchResults,
    RemoteSyncOfflineResultFn? remoteSyncOffline,
  })  : _remoteFetchResults = remoteFetchResults ?? _defaultRemoteFetchResults,
        _remoteSyncOffline = remoteSyncOffline ?? _defaultRemoteSyncOffline;

  static const String _guestIdPrefKey = 'stable_local_guest_id_v2';
  static const String _legacyMigratedKey = 'legacy_history_migrated_v2';
  static const String _resultsPrefix = 'career_match_results_v2_';

  final RemoteFetchMatchResultsFn _remoteFetchResults;
  final RemoteSyncOfflineResultFn _remoteSyncOffline;

  String? _ownerKey;
  String? _guestKey;
  bool _isAuthenticatedAccount = false;
  bool _isLoading = false;
  String? _error;
  List<MatchResultRecord> _records = const [];
  PlayerCareerStats _stats = const PlayerCareerStats();
  int _syncEpoch = 0;

  String? get ownerKey => _ownerKey;
  String? get guestKey => _guestKey;
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<MatchResultRecord> get records => List.unmodifiable(_records);
  PlayerCareerStats get stats => _stats;

  static Future<List<Map<String, dynamic>>> _defaultRemoteFetchResults(
    String userId,
  ) async {
    final rows = await SupabaseService.client
        .from('player_match_results')
        .select()
        .eq('player_id', userId)
        .order('played_at', ascending: false)
        .limit(200);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  static Future<void> _defaultRemoteSyncOffline(
    MatchResultRecord record,
  ) async {
    await SupabaseService.client.rpc(
      'rpc_sync_offline_match_result',
      params: {
        'p_match_id': record.matchId,
        'p_source':
            record.source == 'offline' ? 'offline_synced' : record.source,
        'p_mode': record.mode,
        'p_ai_difficulty': record.aiDifficulty,
        'p_outcome': record.outcome,
        'p_player_score': record.playerScore,
        'p_opponent_score': record.opponentScore,
        'p_rounds_played': record.roundsPlayed,
        'p_cards_captured': record.cardsCaptured,
        'p_chkobbas': record.chkobbas,
        'p_has_el_haya': record.hasElHaya,
        'p_carta_points': record.cartaPoints,
        'p_dinari_points': record.dinariPoints,
        'p_el_haya_points': record.elHayaPoints,
        'p_bermila_points': record.bermilaPoints,
        'p_highest_round_score': record.highestRoundScore,
        'p_duration_seconds': record.durationSeconds,
        'p_played_at': record.playedAt.toIso8601String(),
      },
    );
  }

  Future<String> _ensureGuestKey(SharedPreferences prefs) async {
    var existing = prefs.getString(_guestIdPrefKey);
    if (existing == null || existing.isEmpty) {
      final rng = Random.secure();
      final suffix = List.generate(
        8,
        (_) => rng.nextInt(36).toRadixString(36),
      ).join();
      existing = 'guest_$suffix';
      await prefs.setString(_guestIdPrefKey, existing);
    }
    _guestKey = existing;
    return existing;
  }

  /// Synchronizes active owner identity (`user_<id>` or stable `guest_<id>`).
  Future<void> syncWithAccount({
    required String? userId,
    required bool isAnonymous,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final guestKey = await _ensureGuestKey(prefs);
    await _importLegacyHistoryIntoGuestOnce(prefs, guestKey);

    final isFullAccount = userId != null && !isAnonymous;
    final nextKey = isFullAccount ? 'user_$userId' : guestKey;
    if (_ownerKey == nextKey && _syncEpoch > 0) return;

    final epoch = ++_syncEpoch;
    _ownerKey = nextKey;
    _isAuthenticatedAccount = isFullAccount;
    _isLoading = true;
    _error = null;
    notifyListeners();

    final localRecords = _readRecordsFromPrefs(prefs, nextKey);
    if (epoch != _syncEpoch) return;

    _records = localRecords;
    _stats = PlayerCareerStats.fromRecords(localRecords);
    _isLoading = false;
    notifyListeners();

    if (isFullAccount) {
      await _refreshFromServer(userId, nextKey, epoch, prefs);
    }
  }

  Future<void> _importLegacyHistoryIntoGuestOnce(
    SharedPreferences prefs,
    String guestKey,
  ) async {
    if (prefs.getBool(_legacyMigratedKey) == true) return;
    try {
      final legacy = await GameHistoryService.getGameHistory();
      if (legacy.isNotEmpty) {
        final existing = _readRecordsFromPrefs(prefs, guestKey);
        final byId = {for (final r in existing) r.matchId: r};
        for (final item in legacy) {
          final id =
              'legacy_${item.date.toUtc().millisecondsSinceEpoch}_${item.humanScore}_${item.aiScore}';
          byId.putIfAbsent(
            id,
            () => MatchResultRecord(
              matchId: id,
              source: 'offline_migrated',
              mode: '1v1',
              aiDifficulty: item.aiDifficulty,
              outcome: item.isHumanWinner ? 'win' : 'loss',
              playerScore: item.humanScore,
              opponentScore: item.aiScore,
              targetScore: item.targetScore,
              roundsPlayed: item.roundsPlayed,
              cardsCaptured: 0,
              chkobbas: item.humanChkobbas,
              hasElHaya: false,
              cartaPoints: 0,
              dinariPoints: 0,
              elHayaPoints: 0,
              bermilaPoints: 0,
              highestRoundScore: item.humanScore,
              durationSeconds: 0,
              playedAt: item.date,
            ),
          );
        }
        final merged = byId.values.toList()
          ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
        await _writeRecordsToPrefs(prefs, guestKey, merged);
      }
      await prefs.setBool(_legacyMigratedKey, true);
    } catch (e) {
      debugPrint('[StatisticsService] Legacy migration warning: $e');
    }
  }

  Future<void> refresh() async {
    final key = _ownerKey;
    if (key == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (_isAuthenticatedAccount && key.startsWith('user_')) {
      final userId = key.substring(5);
      await _refreshFromServer(userId, key, _syncEpoch, prefs);
    } else {
      final local = _readRecordsFromPrefs(prefs, key);
      _records = local;
      _stats = PlayerCareerStats.fromRecords(local);
      notifyListeners();
    }
  }

  Future<void> _refreshFromServer(
    String userId,
    String ownerKey,
    int epoch,
    SharedPreferences prefs,
  ) async {
    try {
      final remoteRows = await _remoteFetchResults(userId);
      if (epoch != _syncEpoch || _ownerKey != ownerKey) return;

      final mergedById = <String, MatchResultRecord>{
        for (final r in _readRecordsFromPrefs(prefs, ownerKey)) r.matchId: r,
      };
      for (final row in remoteRows) {
        final rec = MatchResultRecord.fromJson(row);
        mergedById[rec.matchId] = rec;
      }
      final merged = mergedById.values.toList()
        ..sort((a, b) => b.playedAt.compareTo(a.playedAt));

      await _writeRecordsToPrefs(prefs, ownerKey, merged);
      if (epoch != _syncEpoch || _ownerKey != ownerKey) return;
      _records = merged;
      _stats = PlayerCareerStats.fromRecords(merged);
      _error = null;
      notifyListeners();
    } catch (e) {
      debugPrint('[StatisticsService] Remote sync unavailable: $e');
      if (epoch == _syncEpoch) {
        _error = null; // Retain cached local stats silently when offline
        notifyListeners();
      }
    }
  }

  /// Idempotently records a match result under the current owner's scoped storage.
  Future<bool> recordMatchResult(MatchResultRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _ownerKey ?? await _ensureGuestKey(prefs);
    final current = _readRecordsFromPrefs(prefs, key);
    if (current.any((r) => r.matchId == record.matchId)) {
      return false; // Idempotent guard: already recorded
    }

    final updated = [record, ...current]
      ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
    if (updated.length > 200) {
      updated.removeRange(200, updated.length);
    }

    await _writeRecordsToPrefs(prefs, key, updated);
    if (_ownerKey == null || _ownerKey == key) {
      _ownerKey = key;
      _records = updated;
      _stats = PlayerCareerStats.fromRecords(updated);
      notifyListeners();
    }

    if (_isAuthenticatedAccount && !record.isOnline) {
      try {
        await _remoteSyncOffline(record);
      } catch (e) {
        debugPrint(
            '[StatisticsService] Offline result remote sync deferred: $e');
      }
    }
    return true;
  }

  /// Migrates eligible local guest matches into [targetUserId] cleanly without
  /// duplicating existing records or inflating online ELO / wallet coins.
  Future<int> migrateGuestToAccount(String targetUserId) async {
    final prefs = await SharedPreferences.getInstance();
    final guestKey = await _ensureGuestKey(prefs);
    final guestRecords = _readRecordsFromPrefs(prefs, guestKey);
    if (guestRecords.isEmpty) return 0;

    final targetKey = 'user_$targetUserId';
    final existingTarget = _readRecordsFromPrefs(prefs, targetKey);
    final byId = {for (final r in existingTarget) r.matchId: r};

    var migratedCount = 0;
    for (final r in guestRecords) {
      if (byId.containsKey(r.matchId)) continue;
      final copy = MatchResultRecord(
        matchId: r.matchId,
        source: 'offline_migrated',
        mode: r.mode,
        aiDifficulty: r.aiDifficulty,
        outcome: r.outcome,
        playerScore: r.playerScore,
        opponentScore: r.opponentScore,
        targetScore: r.targetScore,
        roundsPlayed: r.roundsPlayed,
        cardsCaptured: r.cardsCaptured,
        chkobbas: r.chkobbas,
        hasElHaya: r.hasElHaya,
        cartaPoints: r.cartaPoints,
        dinariPoints: r.dinariPoints,
        elHayaPoints: r.elHayaPoints,
        bermilaPoints: r.bermilaPoints,
        highestRoundScore: r.highestRoundScore,
        durationSeconds: r.durationSeconds,
        playedAt: r.playedAt,
      );
      byId[copy.matchId] = copy;
      migratedCount++;
      try {
        await _remoteSyncOffline(copy);
      } catch (e) {
        debugPrint('[StatisticsService] Guest migration sync warning: $e');
      }
    }

    if (migratedCount > 0) {
      final merged = byId.values.toList()
        ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
      await _writeRecordsToPrefs(prefs, targetKey, merged);
      // Clear guest bucket once safely transferred
      await prefs.remove('$_resultsPrefix$guestKey');
      if (_ownerKey == targetKey) {
        _records = merged;
        _stats = PlayerCareerStats.fromRecords(merged);
        notifyListeners();
      }
    }
    return migratedCount;
  }

  /// Clears all locally cached statistics for the current account or guest bucket.
  Future<void> clearCurrentBucket() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _ownerKey ?? await _ensureGuestKey(prefs);
    await prefs.remove('$_resultsPrefix$key');
    _records = const [];
    _stats = const PlayerCareerStats();
    notifyListeners();
  }

  List<MatchResultRecord> _readRecordsFromPrefs(
    SharedPreferences prefs,
    String ownerKey,
  ) {
    final raw = prefs.getString('$_resultsPrefix$ownerKey');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => MatchResultRecord.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeRecordsToPrefs(
    SharedPreferences prefs,
    String ownerKey,
    List<MatchResultRecord> items,
  ) async {
    final encoded = jsonEncode([for (final item in items) item.toJson()]);
    await prefs.setString('$_resultsPrefix$ownerKey', encoded);
  }
}

// lib/features/multiplayer/presentation/providers/online_game_provider.dart

import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../../game/domain/entities/game_state.dart';
import '../../../game/domain/entities/card.dart';
import '../../../game/domain/entities/player.dart';
import '../../../game/domain/usecases/initialize_game_usecase.dart';
import '../../../game/domain/usecases/play_card_usecase.dart';
import '../../../game/domain/usecases/validate_capture_usecase.dart';
import '../../data/services/matchmaking_service.dart';
import '../../data/services/online_game_service.dart';
import '../../../../core/services/supabase_service.dart';

enum ConnectionStatus { connecting, connected, reconnecting, disconnected }

/// Server-authoritative online multiplayer provider supporting 1v1 and 2v2 matches.
///
/// Security & synchronization invariants:
/// - Client never holds or sees unrevealed deck cards or opponent hands.
/// - Every move sends a unique `actionId` + `expectedVersion` to `chkobba-engine`.
/// - Local optimistic preview immediately rolls back to server `projected_state`
///   whenever `chkobba-engine` rejects or updates state.
class OnlineGameProvider extends ChangeNotifier {
  final PlayCardUseCase _playCard;
  final ValidateCaptureUseCase _validateCapture;
  final OnlineGameService _gameService = OnlineGameService();
  final ChkobbaEngineGateway? _engineOverride;
  final String? Function() _currentUserIdProvider;

  OnlineGameProvider({
    required InitializeGameUseCase initializeGameUseCase,
    required PlayCardUseCase playCardUseCase,
    required ValidateCaptureUseCase validateCaptureUseCase,
    ChkobbaEngineGateway? engineGateway,
    String? Function()? currentUserIdProvider,
  })  : _playCard = playCardUseCase,
        _validateCapture = validateCaptureUseCase,
        _engineOverride = engineGateway,
        _currentUserIdProvider =
            currentUserIdProvider ?? (() => SupabaseService.currentUserId);

  Future<Map<String, dynamic>> _callEngine(Map<String, dynamic> body) {
    final override = _engineOverride;
    if (override != null) return override.invoke(body);
    return MatchmakingService.instance.invokeEngine(body);
  }

  // ─── State ─────────────────────────────────────────────────────────────────
  GameState? _gameState;
  MatchData? _matchData;
  int _stateVersion = 0;
  DateTime? _turnDeadlineAt;
  ConnectionStatus _connectionStatus = ConnectionStatus.disconnected;
  List<Card> _selectedCards = [];
  bool _isProcessing = false;
  String? _errorMessage;
  int _turnTimeRemaining = 35;
  Timer? _turnTimer;
  DateTime? _lastOpponentHeartbeat;
  Timer? _presenceCheckTimer;
  bool _timeoutCheckInFlight = false;

  // Rematch
  bool _rematchRequested = false;
  bool _opponentRequestedRematch = false;
  bool _opponentForfeited = false;

  StreamSubscription? _projectedStateSub;
  StreamSubscription? _eventSub;
  StreamSubscription? _presenceSub;
  StreamSubscription? _reactionSub;
  StreamSubscription? _quickMessageSub;
  final _incomingReactionController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _incomingQuickMessageController =
      StreamController<Map<String, dynamic>>.broadcast();

  // ─── Getters ───────────────────────────────────────────────────────────────
  GameState? get gameState => _gameState;
  MatchData? get matchData => _matchData;
  int get stateVersion => _stateVersion;
  bool get isHost => _matchData?.hostId == myId;
  bool get hasGame => _gameState != null;
  ConnectionStatus get connectionStatus => _connectionStatus;
  List<Card> get selectedCards => _selectedCards;
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  int get turnTimeRemaining => _turnTimeRemaining;
  bool get rematchRequested => _rematchRequested;
  bool get opponentRequestedRematch => _opponentRequestedRematch;
  bool get opponentForfeited => _opponentForfeited;
  String get matchCode => _matchData?.matchCode ?? '';
  String get myId => _currentUserIdProvider() ?? '';
  Stream<Map<String, dynamic>> get onIncomingReaction =>
      _incomingReactionController.stream;
  Stream<Map<String, dynamic>> get onIncomingQuickMessage =>
      _incomingQuickMessageController.stream;

  bool get isMyTurn =>
      _gameState != null &&
      _gameState!.isPlaying &&
      _gameState!.currentPlayer.id == myId;

  Player? get myPlayer {
    if (_gameState == null) return null;
    for (final p in _gameState!.players) {
      if (p.id == myId) return p;
    }
    return null;
  }

  Player? get opponentPlayer {
    if (_gameState == null) return null;
    for (final p in _gameState!.players) {
      if (p.id != myId) return p;
    }
    return null;
  }

  // ─── Lifecycle Entrypoints ─────────────────────────────────────────────────

  Future<void> enterMatch({required MatchData match}) async {
    _matchData = match;
    _connectionStatus = ConnectionStatus.connecting;
    _opponentForfeited = false;
    _rematchRequested = false;
    _opponentRequestedRematch = false;
    notifyListeners();

    await _gameService.joinChannel(match.id);
    _subscribeToStreams();
    await syncFromServer(match.id);

    _connectionStatus = ConnectionStatus.connected;
    _startPresenceCheck();
    _startTurnTicker();
    notifyListeners();
  }

  Future<bool> joinMatchById(String matchId) async {
    try {
      final match = await MatchmakingService.instance.joinById(matchId);
      await enterMatch(match: match);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> syncFromServer(String matchId) async {
    try {
      final res = await _callEngine({
        'action': 'get_state',
        'matchId': matchId,
      });
      if (res['match'] is Map) {
        _matchData = MatchData.fromMap(
          Map<String, dynamic>.from(res['match'] as Map),
        );
      }
      final projected = res['projectedState'];
      if (projected is Map) {
        _applyServerProjectedState(Map<String, dynamic>.from(projected));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[OnlineGame] syncFromServer warning: $e');
    }
  }

  void _subscribeToStreams() {
    _projectedStateSub?.cancel();
    _eventSub?.cancel();
    _presenceSub?.cancel();
    _reactionSub?.cancel();
    _quickMessageSub?.cancel();

    _projectedStateSub = _gameService.onProjectedState.listen((payload) {
      _applyServerProjectedState(payload);
      notifyListeners();
    });

    _reactionSub = _gameService.onReaction.listen((payload) {
      _incomingReactionController.add(payload);
    });

    _quickMessageSub = _gameService.onQuickMessage.listen((payload) {
      _incomingQuickMessageController.add(payload);
    });

    _eventSub = _gameService.onEvent.listen((payload) {
      final type = payload['type'] as String?;
      if (type == GameEvent.rematchRequest && payload['playerId'] != myId) {
        _opponentRequestedRematch = true;
        notifyListeners();
      } else if (type == GameEvent.rematchChildReady) {
        final childId = payload['childMatchId'] as String?;
        if (childId != null) {
          unawaited(_switchToChildMatch(childId));
        }
      }
    });

    _presenceSub = _gameService.onPresence.listen((payload) {
      final senderId = payload['userId'] as String?;
      if (senderId != null && senderId != myId) {
        _lastOpponentHeartbeat = DateTime.now();
        if (_connectionStatus != ConnectionStatus.connected) {
          _connectionStatus = ConnectionStatus.connected;
          notifyListeners();
        }
      }
    });
  }

  void _applyServerProjectedState(Map<String, dynamic> map) {
    try {
      final version = map['stateVersion'] as int? ?? _stateVersion;
      if (version < _stateVersion) return;

      final prevGame = _gameState;
      _gameState = GameState.fromMap(map);
      _stateVersion = version;
      _turnDeadlineAt = map['turnDeadlineAt'] != null
          ? DateTime.tryParse(map['turnDeadlineAt'].toString())
          : null;
      _selectedCards = [];
      _errorMessage = null;

      if (_gameState!.isGameOver &&
          prevGame != null &&
          !prevGame.isGameOver &&
          _gameState!.winnerPlayerId == myId &&
          _gameState!.roundNumber == 1) {
        // Check if match ended by forfeit while round wasn't naturally finished
      }
    } catch (e) {
      debugPrint('[OnlineGame] Failed applying projected state: $e');
    }
  }

  // ─── Player Actions (Authoritative Edge Function + Rollback) ────────────────

  String _generateActionId() {
    final rng = Random.secure();
    final r = List.generate(8, (_) => rng.nextInt(36).toRadixString(36)).join();
    return '${DateTime.now().microsecondsSinceEpoch}_$r';
  }

  Future<void> playCard(Card card) async {
    if (_gameState == null || _matchData == null || _isProcessing) return;
    if (!isMyTurn) return;

    final selectedSnapshot = List<Card>.from(_selectedCards);
    if (!_validateCapture.isValidCapture(
      playedCard: card,
      selectedCards: selectedSnapshot,
      tableCards: _gameState!.tableCards,
      playerHand: _gameState!.currentPlayer.hand,
    )) {
      _errorMessage = 'Invalid capture selection';
      notifyListeners();
      return;
    }

    final snapshotState = _gameState!;
    final expectedVer = _stateVersion;
    final actionId = _generateActionId();

    _isProcessing = true;
    _selectedCards = [];
    // Optimistic local visual feedback
    try {
      _gameState = _playCard.execute(
        gameState: snapshotState,
        playedCard: card,
        selectedCards: selectedSnapshot,
      );
    } catch (_) {}
    notifyListeners();

    try {
      final res = await _callEngine({
        'action': 'play_card',
        'matchId': _matchData!.id,
        'actionId': actionId,
        'expectedVersion': expectedVer,
        'playedCardId': card.id,
        'selectedCardIds': [for (final c in selectedSnapshot) c.id],
      });
      if (res['projectedState'] is Map) {
        _applyServerProjectedState(
          Map<String, dynamic>.from(res['projectedState'] as Map),
        );
      }
    } catch (e) {
      // Rollback cleanly to pre-optimistic snapshot or resync from server
      _gameState = snapshotState;
      _errorMessage = e.toString();
      await syncFromServer(_matchData!.id);
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<void> startNextRound() async {
    if (_gameState == null || !_gameState!.isRoundOver || _matchData == null) {
      return;
    }
    try {
      final res = await _callEngine({
        'action': 'start_next_round',
        'matchId': _matchData!.id,
      });
      if (res['projectedState'] is Map) {
        _applyServerProjectedState(
          Map<String, dynamic>.from(res['projectedState'] as Map),
        );
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[OnlineGame] startNextRound warning: $e');
    }
  }

  Future<void> sendReactionBroadcast(Map<String, dynamic> payload) =>
      _gameService.broadcastReaction(payload);

  Future<void> sendQuickMessageBroadcast(Map<String, dynamic> payload) =>
      _gameService.broadcastQuickMessage(payload);

  Future<void> forfeit() async {
    if (_matchData == null) return;
    try {
      await _callEngine({
        'action': 'forfeit_match',
        'matchId': _matchData!.id,
      });
      await syncFromServer(_matchData!.id);
    } catch (e) {
      debugPrint('[OnlineGame] forfeit error: $e');
    }
  }

  Future<void> requestRematch() async {
    if (_matchData == null) return;
    _rematchRequested = true;
    notifyListeners();

    await _gameService.broadcastEvent(GameEvent.rematchRequest, {
      'playerId': myId,
    });

    try {
      final res = await _callEngine({
        'action': 'request_rematch',
        'matchId': _matchData!.id,
        'accept': true,
      });
      if (res['status'] == 'created' && res['match'] is Map) {
        final child = MatchData.fromMap(
          Map<String, dynamic>.from(res['match'] as Map),
        );
        await _gameService.broadcastEvent(GameEvent.rematchChildReady, {
          'childMatchId': child.id,
        });
        await _switchToChildMatch(child.id);
      }
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> _switchToChildMatch(String childMatchId) async {
    final child = await MatchmakingService.instance.getMatch(childMatchId);
    if (child == null) return;
    await enterMatch(match: child);
  }

  // ─── Selection & Validation ────────────────────────────────────────────────

  void toggleCardSelection(Card card) {
    if (_gameState == null || !_gameState!.isPlaying || !isMyTurn) return;
    if (_selectedCards.contains(card)) {
      _selectedCards.remove(card);
    } else {
      _selectedCards.add(card);
    }
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedCards.isEmpty) return;
    _selectedCards = [];
    notifyListeners();
  }

  CaptureOptions? getPossibleCaptures(Card card) {
    if (_gameState == null) return null;
    return _validateCapture.findPossibleCaptures(
      playedCard: card,
      tableCards: _gameState!.tableCards,
      isFinalMove: _gameState!.isFinalMoveForCurrentPlay,
    );
  }

  bool validateCapture({
    required Card playedCard,
    required List<Card> selectedCards,
    required List<Card> tableCards,
  }) {
    return _validateCapture.isValidCapture(
      playedCard: playedCard,
      selectedCards: selectedCards,
      tableCards: tableCards,
    );
  }

  // ─── Server Turn Deadline Ticker & Presence ────────────────────────────────

  void _startTurnTicker() {
    _turnTimer?.cancel();
    _turnTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final deadline = _turnDeadlineAt;
      if (deadline == null || _gameState == null || !_gameState!.isPlaying) {
        return;
      }
      final diff = deadline.difference(DateTime.now()).inSeconds;
      _turnTimeRemaining = diff < 0 ? 0 : diff;
      if (diff <= -1 && !_timeoutCheckInFlight && _matchData != null) {
        _timeoutCheckInFlight = true;
        unawaited(
          _callEngine({
            'action': 'check_timeout',
            'matchId': _matchData!.id,
          }).then((res) {
            if (res['projectedState'] is Map) {
              _applyServerProjectedState(
                Map<String, dynamic>.from(res['projectedState'] as Map),
              );
            }
          }, onError: (_) {}).whenComplete(() => _timeoutCheckInFlight = false),
        );
      }
      notifyListeners();
    });
  }

  void _startPresenceCheck() {
    _presenceCheckTimer?.cancel();
    _lastOpponentHeartbeat = DateTime.now();
    _presenceCheckTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_lastOpponentHeartbeat == null) return;
      final elapsed = DateTime.now().difference(_lastOpponentHeartbeat!);
      if (elapsed.inSeconds > 40) {
        if (_connectionStatus != ConnectionStatus.disconnected) {
          _connectionStatus = ConnectionStatus.disconnected;
          notifyListeners();
        }
      } else if (elapsed.inSeconds > 15) {
        if (_connectionStatus != ConnectionStatus.reconnecting) {
          _connectionStatus = ConnectionStatus.reconnecting;
          notifyListeners();
        }
      }
    });
  }

  Future<void> leaveGame() async {
    _turnTimer?.cancel();
    _turnTimer = null;
    _presenceCheckTimer?.cancel();
    _presenceCheckTimer = null;
    await _projectedStateSub?.cancel();
    await _eventSub?.cancel();
    await _presenceSub?.cancel();
    await _reactionSub?.cancel();
    await _quickMessageSub?.cancel();
    _projectedStateSub = null;
    _eventSub = null;
    _presenceSub = null;
    _reactionSub = null;
    _quickMessageSub = null;
    await _gameService.leaveChannel();

    _gameState = null;
    _matchData = null;
    _stateVersion = 0;
    _turnDeadlineAt = null;
    _connectionStatus = ConnectionStatus.disconnected;
    _selectedCards = [];
    _isProcessing = false;
    _errorMessage = null;
    _rematchRequested = false;
    _opponentRequestedRematch = false;
    _opponentForfeited = false;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(leaveGame());
    _incomingReactionController.close();
    _incomingQuickMessageController.close();
    _gameService.dispose();
    super.dispose();
  }
}

extension MatchDataCopy on MatchData {
  MatchData copyWith({
    String? id,
    String? matchCode,
    String? hostId,
    String? hostName,
    String? hostAvatar,
    String? guestId,
    String? guestName,
    String? guestAvatar,
    String? status,
    int? targetScore,
    String? mode,
    int? stakeCoins,
    bool? isPrivate,
    int? stateVersion,
    DateTime? turnDeadlineAt,
    String? winnerId,
    int? winningTeam,
    int? hostScore,
    int? guestScore,
    DateTime? createdAt,
  }) {
    return MatchData(
      id: id ?? this.id,
      matchCode: matchCode ?? this.matchCode,
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      hostAvatar: hostAvatar ?? this.hostAvatar,
      guestId: guestId ?? this.guestId,
      guestName: guestName ?? this.guestName,
      guestAvatar: guestAvatar ?? this.guestAvatar,
      status: status ?? this.status,
      targetScore: targetScore ?? this.targetScore,
      mode: mode ?? this.mode,
      stakeCoins: stakeCoins ?? this.stakeCoins,
      isPrivate: isPrivate ?? this.isPrivate,
      stateVersion: stateVersion ?? this.stateVersion,
      turnDeadlineAt: turnDeadlineAt ?? this.turnDeadlineAt,
      winnerId: winnerId ?? this.winnerId,
      winningTeam: winningTeam ?? this.winningTeam,
      hostScore: hostScore ?? this.hostScore,
      guestScore: guestScore ?? this.guestScore,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

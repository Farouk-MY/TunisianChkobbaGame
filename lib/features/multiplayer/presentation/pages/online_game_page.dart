// lib/features/multiplayer/presentation/pages/online_game_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/profile_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../profile/data/services/statistics_service.dart';
import '../../../reactions/data/quick_message_service.dart';
import '../../../reactions/data/reaction_service.dart';
import '../../../reactions/domain/quick_message_models.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../../../social/data/social_provider.dart';
import '../../../wallet/data/wallet_provider.dart';
import '../providers/online_game_provider.dart';
import '../widgets/match_chat_sheet.dart';
import '../../../game/domain/entities/card.dart' as game_card;
import '../../../game/domain/entities/game_state.dart';
import '../../../game/domain/entities/team.dart';
import '../../../game/domain/usecases/calculate_score_usecase.dart';
import '../../../game/presentation/celebrations/special_event_controllers.dart';
import '../../../game/presentation/widgets/card_dealing_animation.dart';
import '../../../game/presentation/widgets/chkobba_celebration_animation.dart';
import '../../../game/presentation/widgets/gameplay_landscape_metrics.dart';
import '../../../game/presentation/widgets/gameplay_seat_widgets.dart';
import '../../../game/presentation/widgets/gameplay_table_surface.dart';
import '../../../game/presentation/widgets/hayya_snake_animation.dart';
import '../../../game/presentation/widgets/live_score_hud.dart';
import '../../../game/presentation/widgets/playing_card_widget.dart';
import '../../../game/presentation/widgets/round_score_board.dart';
import '../../../game/presentation/widgets/seat_communication_overlays.dart';

class OnlineGamePage extends StatefulWidget {
  const OnlineGamePage({super.key});

  @override
  State<OnlineGamePage> createState() => _OnlineGamePageState();
}

class _OnlineGamePageState extends State<OnlineGamePage>
    with TickerProviderStateMixin {
  // ── Table & Continuous Drag State ───────────────────────────────────────────
  final GlobalKey _tableZoneKey = GlobalKey();
  final Map<String, GlobalKey> _tableCardKeys = <String, GlobalKey>{};
  final ValueNotifier<Color?> _dragGlowColor = ValueNotifier<Color?>(null);
  final SeatAnchorRegistry _seatAnchors = SeatAnchorRegistry();

  game_card.Card? _draggingCard;
  final List<game_card.Card> _dragSelectedTargets = <game_card.Card>[];
  String? _lastHoveredCardId;
  bool _isDraggingOverTable = false;

  final Set<game_card.Card> _selectedTableCards = {};
  bool _showDealingAnimation = false;
  bool _isRedeal = false;
  int _lastHandCount = 0;

  // Synchronized Chkobba & Hayya audiovisual coordinator
  late final GameplaySpecialEventCoordinator _specialEvents;
  bool _initializedCaptureBaseline = false;
  int _lastObservedRound = -1;
  int _lastObservedCaptureCount = 0;
  final Map<String, MascotCharacter> _remoteMascotByPlayerId = {};

  // Reconnecting banner pulse
  late final AnimationController _pulseCtrl;

  // Score board & HUD history guard
  bool _showingScoreBoard = false;
  bool _roundEndScheduled = false;
  bool _gameEndScheduled = false;
  bool _redealScheduled = false;
  final CalculateScoreUseCase _scoreCalc = CalculateScoreUseCase();
  final List<ProvisionalRoundBreakdown> _completedRoundsHistory = [];
  int _lastRoundBreakdownRecorded = 0;

  // Comms, Reactions, Quick Messages & Unread Chat tracking
  StreamSubscription<Map<String, dynamic>>? _reactionStreamSub;
  StreamSubscription<Map<String, dynamic>>? _quickMessageStreamSub;
  RealtimeChannel? _unreadChatChannel;
  String? _subscribedUnreadMatchId;
  int _unreadChatCount = 0;
  bool _chatSheetOpen = false;
  CommsPopoverTab _activeCommsTab = CommsPopoverTab.none;
  ReactionService? _fallbackReactionService;
  QuickMessageService? _fallbackQuickMessageService;

  // Opponent left dialog guard
  bool _showingOpponentLeft = false;

  final AudioService _audioService = AudioService();

  // ── Init & Dispose ──────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _specialEvents = GameplaySpecialEventCoordinator(
      vsync: this,
      audioService: _audioService,
      onAllSequencesIdle: () {
        if (mounted) setState(() {});
      },
    );
    unawaited(_specialEvents.preloadAll());

    _audioService.initialize().then((_) => _audioService.startGameMusic());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<OnlineGameProvider>();
      final reactionService = _resolveReactionService(context);
      final quickMessageService = _resolveQuickMessageService(context);

      unawaited(reactionService.precacheAll(context));

      _reactionStreamSub = provider.onIncomingReaction.listen((payload) {
        if (!mounted) return;
        final senderId = payload['senderId'] as String?;
        final charRaw = payload['character'] as String?;
        if (senderId != null && senderId.isNotEmpty && charRaw != null) {
          _remoteMascotByPlayerId[senderId] = MascotCharacter.fromId(charRaw);
        }
        AppSettingsProvider? settings;
        SocialProvider? social;
        try {
          settings = context.read<AppSettingsProvider>();
        } catch (_) {}
        try {
          social = context.read<SocialProvider>();
        } catch (_) {}
        reactionService.handleRemotePayload(
          payload,
          reactionsEnabled: settings?.reactionsEnabled ?? true,
          blockedUserIds: social?.blockedUserIds ?? const {},
        );
      });

      _quickMessageStreamSub =
          provider.onIncomingQuickMessage.listen((payload) {
        if (!mounted) return;
        AppSettingsProvider? settings;
        SocialProvider? social;
        try {
          settings = context.read<AppSettingsProvider>();
        } catch (_) {}
        try {
          social = context.read<SocialProvider>();
        } catch (_) {}
        final localeCode =
            Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';
        quickMessageService.handleRemotePayload(
          payload,
          fallbackLanguageCode: localeCode,
          chatMuted: settings?.chatMuted ?? false,
          blockedUserIds: social?.blockedUserIds ?? const {},
        );
      });

      if (provider.matchData != null) {
        _ensureUnreadChatSubscription(provider.matchData!.id, provider.myId);
      }

      if (provider.gameState != null && mounted) {
        setState(() => _showDealingAnimation = true);
      }
    });
  }

  ReactionService _resolveReactionService(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return listen
          ? context.watch<ReactionService>()
          : context.read<ReactionService>();
    } catch (_) {
      return _fallbackReactionService ??= ReactionService();
    }
  }

  QuickMessageService _resolveQuickMessageService(
    BuildContext context, {
    bool listen = false,
  }) {
    try {
      return listen
          ? context.watch<QuickMessageService>()
          : context.read<QuickMessageService>();
    } catch (_) {
      return _fallbackQuickMessageService ??= QuickMessageService();
    }
  }

  void _ensureUnreadChatSubscription(String matchId, String myId) {
    if (_subscribedUnreadMatchId == matchId) return;
    unawaited(_unreadChatChannel?.unsubscribe());
    _unreadChatChannel = null;
    _subscribedUnreadMatchId = matchId;
    _unreadChatCount = 0;

    try {
      _unreadChatChannel = SupabaseService.client
          .channel('unread-chat-$matchId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'match_chat_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: matchId,
            ),
            callback: (payload) {
              if (!mounted || _chatSheetOpen) return;
              final senderId = payload.newRecord['sender_id'] as String?;
              if (senderId == null || senderId == myId) return;
              AppSettingsProvider? settings;
              SocialProvider? social;
              try {
                settings = context.read<AppSettingsProvider>();
              } catch (_) {}
              try {
                social = context.read<SocialProvider>();
              } catch (_) {}
              if (settings?.chatMuted == true) return;
              if (social?.blockedUserIds.contains(senderId) == true) return;
              setState(() => _unreadChatCount++);
            },
          )
          .subscribe();
    } catch (_) {
      // Headless widget tests without Supabase initialization skip Realtime.
    }
  }

  void _clearMatchComms() {
    _unreadChatCount = 0;
    _activeCommsTab = CommsPopoverTab.none;
    _fallbackReactionService?.clearAll();
    _fallbackQuickMessageService?.clearAll();
    if (mounted) {
      try {
        context.read<ReactionService>().clearAll();
      } catch (_) {}
      try {
        context.read<QuickMessageService>().clearAll();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _dragGlowColor.dispose();
    _specialEvents.dispose();
    _reactionStreamSub?.cancel();
    _quickMessageStreamSub?.cancel();
    unawaited(_unreadChatChannel?.unsubscribe());
    _fallbackReactionService?.dispose();
    _fallbackQuickMessageService?.dispose();
    try {
      context.read<ReactionService>().clearAll();
    } catch (_) {}
    try {
      context.read<QuickMessageService>().clearAll();
    } catch (_) {}
    _audioService.startLobbyMusic();
    super.dispose();
  }

  MascotCharacter _localMascot() {
    AppSettingsProvider? settings;
    ProfileService? profile;
    try {
      settings = context.read<AppSettingsProvider>();
    } catch (_) {}
    try {
      profile = context.read<ProfileService>();
    } catch (_) {}
    return MascotCharacter.fromId(
      settings?.preferredMascot,
      genderFallback: profile?.gender ?? _audioService.voiceGender,
    );
  }

  MascotCharacter _mascotForOnlinePlayer(
    String playerId,
    OnlineGameProvider provider,
  ) {
    final mine = _localMascot();
    if (playerId == provider.myId) return mine;
    return _remoteMascotByPlayerId[playerId] ?? mine.opposite;
  }

  // ── Provider Change Listener ────────────────────────────────────────────────

  void _onProviderChange(OnlineGameProvider provider) {
    final gs = provider.gameState;
    if (gs == null) return;

    if (provider.matchData != null &&
        _subscribedUnreadMatchId != provider.matchData!.id) {
      _ensureUnreadChatSubscription(provider.matchData!.id, provider.myId);
    }

    // Opponent left
    if (provider.opponentForfeited && !_showingOpponentLeft) {
      _showingOpponentLeft = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showOpponentLeftDialog(provider);
      });
      return;
    }

    // Authoritative Chkobba & Hayya (7♦) detection from captureHistory diff
    if (!_initializedCaptureBaseline) {
      _initializedCaptureBaseline = true;
      _lastObservedRound = gs.roundNumber;
      _lastObservedCaptureCount = gs.captureHistory.length;
    } else {
      if (gs.roundNumber != _lastObservedRound) {
        _lastObservedRound = gs.roundNumber;
        _lastObservedCaptureCount = 0;
      }
      if (gs.captureHistory.length < _lastObservedCaptureCount) {
        _lastObservedCaptureCount = gs.captureHistory.length;
      } else if (gs.captureHistory.length > _lastObservedCaptureCount) {
        final startIdx = _lastObservedCaptureCount;
        _lastObservedCaptureCount = gs.captureHistory.length;
        for (var i = startIdx; i < gs.captureHistory.length; i++) {
          final cap = gs.captureHistory[i];
          final isChkobba = cap.isChkobba;
          final isHayya =
              cap.isCaptureSuccessful && cap.includesSevenOfDiamonds();
          if (!isChkobba && !isHayya) continue;

          final actor = gs.getPlayerById(cap.playerId);
          final actorName = actor?.name ??
              (cap.playerId == provider.myId
                  ? (provider.myPlayer?.name ?? 'Joueur')
                  : (provider.opponentPlayer?.name ?? 'Adversaire'));
          final character = _mascotForOnlinePlayer(cap.playerId, provider);
          final isPositiveForLocal = cap.playerId == provider.myId ||
              (gs.isTeamMode &&
                  gs.getTeamForPlayer(cap.playerId)?.id ==
                      gs.getTeamForPlayer(provider.myId)?.id);
          final baseEventId =
              'online_${provider.matchCode}_r${gs.roundNumber}_c${i + 1}_${cap.playerId}_${cap.playedCard.id}';

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (isChkobba) {
              _specialEvents.enqueue(
                SpecialEventPayload(
                  eventId: '${baseEventId}_chkobba',
                  kind: SpecialEventKind.chkobba,
                  character: character,
                  isPositiveForLocal: isPositiveForLocal,
                  actorName: actorName,
                  playedCard: cap.playedCard,
                  capturedCards: cap.capturedCards,
                ),
              );
            }
            if (isHayya) {
              _specialEvents.enqueue(
                SpecialEventPayload(
                  eventId: '${baseEventId}_hayya',
                  kind: SpecialEventKind.hayya,
                  character: character,
                  isPositiveForLocal: isPositiveForLocal,
                  actorName: actorName,
                  playedCard: cap.playedCard,
                  capturedCards: cap.capturedCards,
                ),
              );
            }
          });
        }
      }
    }

    // Round end (wait until any active celebration finishes)
    if (gs.isRoundOver &&
        !_showingScoreBoard &&
        !_roundEndScheduled &&
        !_specialEvents.isPlaying) {
      _roundEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _roundEndScheduled = false;
        if (mounted && !_showingScoreBoard && !_specialEvents.isPlaying) {
          _showRoundEndScore(provider);
        }
      });
    }

    // Game end (wait until any active celebration finishes)
    if (gs.isGameOver &&
        !_showingScoreBoard &&
        !_gameEndScheduled &&
        !_specialEvents.isPlaying) {
      _gameEndScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _gameEndScheduled = false;
        if (mounted && !_showingScoreBoard && !_specialEvents.isPlaying) {
          _showGameEndScore(provider);
        }
      });
    }

    // Mid-round redeal: hand went from 0 -> cards
    final myHandCount = provider.myPlayer?.hand.length ?? 0;
    if (_lastHandCount == 0 &&
        myHandCount > 0 &&
        !_showDealingAnimation &&
        !_showingScoreBoard &&
        gs.isPlaying &&
        !_redealScheduled) {
      _redealScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _redealScheduled = false;
        if (mounted && !_showDealingAnimation) {
          setState(() {
            _isRedeal = true;
            _showDealingAnimation = true;
          });
        }
      });
    }
    _lastHandCount = myHandCount;
  }

  // ── Continuous Drag & Table Card Tracking ───────────────────────────────────

  GlobalKey _keyForTableCard(String cardId) =>
      _tableCardKeys.putIfAbsent(cardId, GlobalKey.new);

  void _syncTableCardKeys(List<game_card.Card> tableCards) {
    final activeIds = tableCards.map((c) => c.id).toSet();
    _tableCardKeys.removeWhere((id, _) => !activeIds.contains(id));
  }

  void _onDragStarted(game_card.Card card, OnlineGameProvider provider) {
    if (!provider.isMyTurn || provider.isProcessing) return;
    setState(() {
      _draggingCard = card;
      _dragSelectedTargets.clear();
      _selectedTableCards.clear();
      _lastHoveredCardId = null;
      _isDraggingOverTable = false;
    });
    provider.clearSelection();
    _refreshDragGlow(card, provider);
  }

  void _onDragUpdate(
    game_card.Card handCard,
    Offset globalPosition,
    OnlineGameProvider provider,
  ) {
    final gs = provider.gameState;
    if (_draggingCard != handCard || gs == null) return;

    final tableBox =
        _tableZoneKey.currentContext?.findRenderObject() as RenderBox?;
    var insideTable = false;
    if (tableBox != null && tableBox.hasSize) {
      final topLeft = tableBox.localToGlobal(Offset.zero);
      insideTable = (topLeft & tableBox.size).inflate(12.0).contains(globalPosition);
    }

    game_card.Card? hoveredCard;
    if (insideTable) {
      for (final tableCard in gs.tableCards) {
        final box =
            _tableCardKeys[tableCard.id]?.currentContext?.findRenderObject()
                as RenderBox?;
        if (box == null || !box.hasSize) continue;
        final pos = box.localToGlobal(Offset.zero);
        if ((pos & box.size).inflate(6.0).contains(globalPosition)) {
          hoveredCard = tableCard;
          break;
        }
      }
    }

    var selectionChanged = false;
    if (hoveredCard != null && hoveredCard.id != _lastHoveredCardId) {
      _lastHoveredCardId = hoveredCard.id;
      if (_dragSelectedTargets.contains(hoveredCard)) {
        _dragSelectedTargets.remove(hoveredCard);
        _selectedTableCards.remove(hoveredCard);
      } else {
        _dragSelectedTargets.add(hoveredCard);
        _selectedTableCards.add(hoveredCard);
      }
      provider.toggleCardSelection(hoveredCard);
      unawaited(HapticFeedback.selectionClick());
      selectionChanged = true;
    } else if (hoveredCard == null) {
      _lastHoveredCardId = null;
    }

    if (selectionChanged || insideTable != _isDraggingOverTable) {
      setState(() => _isDraggingOverTable = insideTable);
      _refreshDragGlow(handCard, provider);
    }
  }

  void _refreshDragGlow(game_card.Card handCard, OnlineGameProvider provider) {
    final gs = provider.gameState;
    if (gs == null) return;
    final isLegal = provider.validateCapture(
      playedCard: handCard,
      selectedCards: _dragSelectedTargets,
      tableCards: gs.tableCards,
    );
    if (isLegal) {
      _dragGlowColor.value = const Color(0xFF2ECC71);
    } else if (_dragSelectedTargets.isEmpty) {
      _dragGlowColor.value = AppColors.gold;
    } else {
      final sum = _dragSelectedTargets.fold<int>(0, (s, c) => s + c.value);
      _dragGlowColor.value =
          sum < handCard.value ? const Color(0xFFFFB300) : const Color(0xFFE53935);
    }
  }

  void _onDragEndOrCanceled(OnlineGameProvider provider) {
    if (_draggingCard == null) return;
    _dragGlowColor.value = null;
    provider.clearSelection();
    if (mounted) {
      setState(() {
        _draggingCard = null;
        _dragSelectedTargets.clear();
        _selectedTableCards.clear();
        _lastHoveredCardId = null;
        _isDraggingOverTable = false;
      });
    }
  }

  void _handleDragDroppedOnTable(
    game_card.Card card,
    OnlineGameProvider provider,
  ) {
    _dragGlowColor.value = null;
    setState(() {
      _draggingCard = null;
      _dragSelectedTargets.clear();
      _lastHoveredCardId = null;
      _isDraggingOverTable = false;
    });
    _playCard(card, provider);
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isRed = context.watch<ThemeProvider>().isRedTheme;
    return Consumer<OnlineGameProvider>(
      builder: (context, provider, _) {
        _onProviderChange(provider);

        if (provider.connectionStatus == ConnectionStatus.connecting &&
            !provider.hasGame) {
          return Scaffold(body: _buildConnectingScreen(isRed));
        }

        final gs = provider.gameState;
        if (gs == null) {
          return Scaffold(body: _buildConnectingScreen(isRed));
        }

        _syncTableCardKeys(gs.tableCards);

        final localId = provider.myId.isNotEmpty
            ? provider.myId
            : (gs.players.isNotEmpty ? gs.players[0].id : '');
        final seats = SeatLayoutResolver.resolve(
          gameState: gs,
          localPlayerId: localId,
        );
        final bottomSeat = seats[TableSeatPosition.bottom]!;
        final topSeat = seats[TableSeatPosition.top];
        final leftSeat = seats[TableSeatPosition.left];
        final rightSeat = seats[TableSeatPosition.right];

        final reactionService = _resolveReactionService(context);
        final quickMessageService = _resolveQuickMessageService(context);

        AppSettingsProvider? settings;
        SocialProvider? social;
        try {
          settings = context.watch<AppSettingsProvider>();
        } catch (_) {}
        try {
          social = context.watch<SocialProvider>();
        } catch (_) {}

        final reactionsEnabled = settings?.reactionsEnabled ?? true;
        final reducedMotion = settings?.reducedMotion ?? false;
        final chatMuted = settings?.chatMuted ?? false;
        final blockedIds = social?.blockedUserIds ?? const <String>{};
        final activeLocaleCode =
            Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';

        List<game_card.Card> hiddenHand(int count) => List.generate(
              count,
              (_) => const game_card.Card(rank: 0, suit: 'hidden', id: 'hidden'),
            );

        return Scaffold(
          body: Stack(
            children: [
              // Edge-to-edge Red or White background
              _buildBackground(isRed),

              // Responsive landscape safe-area board
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final metrics = GameplayLandscapeMetrics.compute(
                      maxWidth: constraints.maxWidth,
                      maxHeight: constraints.maxHeight,
                      isTeamMode: gs.isTeamMode,
                      tableCardCount: gs.tableCards.length,
                      handCardCount: bottomSeat.player.hand.length,
                    );

                    return Stack(
                      key: _seatAnchors.boardStackKey,
                      clipBehavior: Clip.none,
                      children: [
                        Column(
                          children: [
                            _buildTopBar(
                              gs: gs,
                              provider: provider,
                              topSeat: topSeat,
                              localId: localId,
                              isRed: isRed,
                              metrics: metrics,
                            ),
                            Expanded(
                              child: Row(
                                children: [
                                  if (gs.isTeamMode && leftSeat != null)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        left: metrics.isUltraCompact ? 3 : 6,
                                      ),
                                      child: SideOpponentSeatPanel(
                                        key: _seatAnchors
                                            .keyFor(TableSeatPosition.left),
                                        seat: leftSeat,
                                        isRedTheme: isRed,
                                        metrics: metrics,
                                      ),
                                    ),
                                  Expanded(
                                    child: _buildGameTable(
                                      gs: gs,
                                      provider: provider,
                                      isRed: isRed,
                                      metrics: metrics,
                                      hideTableCards: _showDealingAnimation,
                                    ),
                                  ),
                                  if (gs.isTeamMode && rightSeat != null)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        right: metrics.isUltraCompact ? 3 : 6,
                                      ),
                                      child: SideOpponentSeatPanel(
                                        key: _seatAnchors
                                            .keyFor(TableSeatPosition.right),
                                        seat: rightSeat,
                                        isRedTheme: isRed,
                                        metrics: metrics,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _buildBottomBar(
                              gs: gs,
                              provider: provider,
                              bottomSeat: bottomSeat,
                              isRed: isRed,
                              metrics: metrics,
                              reactionsEnabled: reactionsEnabled,
                              chatMuted: chatMuted,
                              blockedUserIds: blockedIds,
                              hideCards: _showDealingAnimation,
                            ),
                          ],
                        ),

                        // Seat-originated animated mascot reactions
                        SeatOriginatedReactionLayer(
                          gameState: gs,
                          localPlayerId: localId,
                          reactionService: reactionService,
                          seatAnchors: _seatAnchors,
                          metrics: metrics,
                          isRedTheme: isRed,
                          reducedMotion: reducedMotion,
                        ),

                        // Seat-originated quick speech bubbles
                        SeatQuickSpeechBubbleLayer(
                          gameState: gs,
                          localPlayerId: localId,
                          quickMessageService: quickMessageService,
                          reactionService: reactionService,
                          seatAnchors: _seatAnchors,
                          metrics: metrics,
                          isRedTheme: isRed,
                          reducedMotion: reducedMotion,
                        ),

                        // Non-blocking floating Reactions / Quick Phrases popover
                        if (_activeCommsTab != CommsPopoverTab.none)
                          GameplayCommsPopover(
                            activeTab: _activeCommsTab,
                            character: _localMascot(),
                            isRedTheme: isRed,
                            reducedMotion: reducedMotion,
                            metrics: metrics,
                            activeLocaleCode: activeLocaleCode,
                            reactionCooldownMs:
                                reactionService.remainingCooldownMs(localId),
                            quickMessageCooldownMs: quickMessageService
                                .remainingCooldownMs(localId),
                            onSelectReaction: (id) {
                              _sendOnlineReaction(
                                provider: provider,
                                reactionId: id,
                                reactionsEnabled: reactionsEnabled,
                              );
                            },
                            onSelectQuickPhrase: (phraseId, langCode) {
                              _sendOnlineQuickPhrase(
                                provider: provider,
                                phraseId: phraseId,
                                languageCode: langCode,
                              );
                            },
                            onDismiss: () {
                              setState(
                                () => _activeCommsTab = CommsPopoverTab.none,
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ),

              // Dealing animation overlay (1v1 & 2v2)
              if (_showDealingAnimation)
                Positioned.fill(
                  child: CardDealingAnimation(
                    playerCards: bottomSeat.player.hand,
                    aiCards: hiddenHand(topSeat?.player.handSize ?? 0),
                    leftOpponentCards:
                        hiddenHand(leftSeat?.player.handSize ?? 0),
                    rightOpponentCards:
                        hiddenHand(rightSeat?.player.handSize ?? 0),
                    tableCards: _isRedeal ? const [] : gs.tableCards,
                    onComplete: _onDealingComplete,
                    isRedTheme: isRed,
                    isRedeal: _isRedeal,
                  ),
                ),

              // Synchronized Chkobba & Hayya audiovisual overlays
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: _specialEvents,
                  builder: (context, _) {
                    final event = _specialEvents.activeEvent;
                    final anim = _specialEvents.activeAnimation;
                    if (event == null || anim == null) {
                      return const SizedBox.shrink();
                    }
                    if (event.kind == SpecialEventKind.chkobba) {
                      return ChkobbaCelebrationAnimation(
                        progress: anim,
                        payload: event,
                        reducedMotion: reducedMotion,
                        isRedTheme: isRed,
                      );
                    }
                    return HayyaSnakeAnimation(
                      progress: anim,
                      payload: event,
                      reducedMotion: reducedMotion,
                      isRedTheme: isRed,
                    );
                  },
                ),
              ),

              // Reconnecting banner
              if (provider.connectionStatus == ConnectionStatus.reconnecting)
                _buildReconnectingBanner(),

              // Disconnected overlay
              if (provider.connectionStatus == ConnectionStatus.disconnected &&
                  !provider.opponentForfeited)
                _buildDisconnectedOverlay(provider),
            ],
          ),
        );
      },
    );
  }

  // ── Comms Actions ───────────────────────────────────────────────────────────

  void _toggleCommsTab(CommsPopoverTab tab) {
    _audioService.playButtonTap();
    setState(() {
      _activeCommsTab = _activeCommsTab == tab ? CommsPopoverTab.none : tab;
    });
  }

  void _sendOnlineReaction({
    required OnlineGameProvider provider,
    required ReactionId reactionId,
    required bool reactionsEnabled,
  }) {
    final myPlayer = provider.myPlayer;
    if (myPlayer == null) return;
    final reactionService = _resolveReactionService(context);
    final payload = reactionService.triggerLocalReaction(
      senderId: myPlayer.id,
      senderName: myPlayer.name,
      reactionId: reactionId,
      character: _localMascot(),
      reactionsEnabled: reactionsEnabled,
    );
    if (payload != null) {
      unawaited(provider.sendReactionBroadcast(payload));
    }
    setState(() => _activeCommsTab = CommsPopoverTab.none);
  }

  void _sendOnlineQuickPhrase({
    required OnlineGameProvider provider,
    required QuickPhraseId phraseId,
    required String languageCode,
  }) {
    final myPlayer = provider.myPlayer;
    if (myPlayer == null) return;
    final quickService = _resolveQuickMessageService(context);
    final payload = quickService.triggerLocalQuickMessage(
      senderId: myPlayer.id,
      senderName: myPlayer.name,
      phraseId: phraseId,
      languageCode: languageCode,
    );
    if (payload != null) {
      unawaited(provider.sendQuickMessageBroadcast(payload));
    }
    setState(() => _activeCommsTab = CommsPopoverTab.none);
  }

  void _openOnlineMatchChat({
    required OnlineGameProvider provider,
    required bool isRed,
    required bool chatMuted,
    required Set<String> blockedUserIds,
  }) {
    final matchId = provider.matchData?.id;
    if (matchId == null) return;
    _audioService.playButtonTap();
    setState(() {
      _activeCommsTab = CommsPopoverTab.none;
      _chatSheetOpen = true;
      _unreadChatCount = 0;
    });
    unawaited(
      MatchChatSheet.show(
        context: context,
        matchId: matchId,
        currentUserId: provider.myId,
        currentUserName: provider.myPlayer?.name ?? 'Joueur',
        isRedTheme: isRed,
        chatMuted: chatMuted,
        blockedUserIds: blockedUserIds,
        onClosed: () {
          if (mounted) setState(() => _chatSheetOpen = false);
        },
      ),
    );
  }

  // ── Background ───────────────────────────────────────────────────────────────

  Widget _buildBackground(bool isRed) {
    return Container(
      decoration: BoxDecoration(
        gradient: isRed
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF8B1538),
                  Color(0xFF5D0F28),
                  Color(0xFF3D0A1A),
                ],
              )
            : AppColors.whiteGradient,
      ),
    );
  }

  void _onDealingComplete() {
    setState(() {
      _showDealingAnimation = false;
      _isRedeal = false;
    });
  }

  // ── Top Bar ──────────────────────────────────────────────────────────────────

  Widget _buildTopBar({
    required GameState gs,
    required OnlineGameProvider provider,
    required ResolvedTableSeat? topSeat,
    required String localId,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
  }) {
    final l10n = context.l10n;
    final isMyTurn = provider.isMyTurn;
    final hudBg =
        isRed ? Colors.black.withAlpha(82) : Colors.white.withAlpha(232);
    final hudText = isRed ? Colors.white : const Color(0xFF1E1016);
    final hudBorder =
        isRed ? Colors.white12 : AppColors.primaryRed.withAlpha(42);
    final actionSize = metrics.isUltraCompact ? 28.0 : 32.0;

    return SizedBox(
      height: metrics.topBarHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: metrics.isUltraCompact ? 6 : 10,
        ),
        child: Row(
          children: [
            // Active turn indicator pill
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              constraints: BoxConstraints(
                maxWidth: metrics.isUltraCompact ? 82 : 128,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: metrics.isUltraCompact ? 7 : 10,
                vertical: metrics.isUltraCompact ? 3.5 : 4.5,
              ),
              decoration: BoxDecoration(
                gradient: isMyTurn
                    ? LinearGradient(
                        colors: isRed
                            ? const [Color(0xFFE85D04), Color(0xFFDC2F02)]
                            : [AppColors.primaryRed, AppColors.secondaryRed],
                      )
                    : null,
                color: isMyTurn ? null : hudBg,
                borderRadius: BorderRadius.circular(15),
                border: isMyTurn ? null : Border.all(color: hudBorder),
              ),
              child: Text(
                isMyTurn
                    ? l10n.gameYourTurn
                    : (gs.isTeamMode
                        ? gs.currentPlayer.name
                        : l10n.gameOpponentTurn),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isMyTurn ? Colors.white : hudText,
                  fontWeight: FontWeight.w800,
                  fontSize: metrics.isUltraCompact ? 10.0 : 11.0,
                ),
              ),
            ),

            SizedBox(width: metrics.isUltraCompact ? 4 : 8),

            // Top seat (Opponent in 1v1, Teammate in 2v2)
            if (topSeat != null)
              Flexible(
                flex: 3,
                fit: FlexFit.loose,
                child: Align(
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TopPlayerSeatCapsule(
                      key: _seatAnchors.keyFor(TableSeatPosition.top),
                      seat: topSeat,
                      isTeamMode: gs.isTeamMode,
                      isRedTheme: isRed,
                      metrics: metrics,
                      partnerTagLabel:
                          gs.isTeamMode ? l10n.gamePartnerLabel : null,
                    ),
                  ),
                ),
              ),

            SizedBox(width: metrics.isUltraCompact ? 4 : 8),

            // Tappable Live Score HUD
            Flexible(
              flex: 3,
              fit: FlexFit.loose,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: LiveScoreHud(
                    gameState: gs,
                    isRedTheme: isRed,
                    localPlayerId: localId,
                    completedRoundsHistory: _completedRoundsHistory,
                  ),
                ),
              ),
            ),

            const SizedBox(width: 4),
            SizedBox(
              width: actionSize,
              height: actionSize,
              child: IconButton(
                key: const ValueKey('online_exit_game_button'),
                onPressed: _showExitDialog,
                icon: Icon(
                  Icons.close_rounded,
                  color: hudText,
                  size: metrics.isUltraCompact ? 18 : 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Game Table (DragTarget + PolishedChkobbaTableSurface) ───────────────────

  Widget _buildGameTable({
    required GameState gs,
    required OnlineGameProvider provider,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
    required bool hideTableCards,
  }) {
    final tableCards = gs.tableCards;
    final isMyTurn = provider.isMyTurn;
    final dragged = _draggingCard;

    final Color borderColor;
    if (dragged != null && _isDraggingOverTable) {
      borderColor = _dragGlowColor.value ?? AppColors.gold;
    } else if (!isRed) {
      borderColor = const Color(0xFF6B3E26);
    } else {
      borderColor = const Color(0xFF8B4513);
    }

    return DragTarget<game_card.Card>(
      onWillAcceptWithDetails: (_) => isMyTurn && !provider.isProcessing,
      onAcceptWithDetails: (details) =>
          _handleDragDroppedOnTable(details.data, provider),
      builder: (context, candidateData, _) {
        final isDragOver = candidateData.isNotEmpty || _isDraggingOverTable;

        return PolishedChkobbaTableSurface(
          tableKey: _tableZoneKey,
          isRedTheme: isRed,
          borderColor: isDragOver ? (borderColor) : borderColor,
          isDragHighlighted: isDragOver,
          marginH: metrics.tableMarginH,
          marginV: metrics.tableMarginV,
          deckCount: gs.deck.length,
          isCompact: metrics.isUltraCompact || metrics.isCompact,
          bottomBanner: isDragOver && tableCards.isNotEmpty
              ? Positioned(
                  bottom: 6,
                  left: 10,
                  right: 10,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(165),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.gold.withAlpha(140),
                        ),
                      ),
                      child: Text(
                        _selectedTableCards.isEmpty
                            ? 'Déposer = jeu sans capture'
                            : 'Déposer = capturer ${_selectedTableCards.length} carte(s)',
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          child: Center(
            child: Opacity(
              opacity: hideTableCards ? 0.0 : 1.0,
              child: tableCards.isEmpty
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.touch_app,
                          size: 32,
                          color: Colors.white.withAlpha(45),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isDragOver
                              ? 'Déposer pour jouer'
                              : 'Table vide — glissez une carte',
                          style: TextStyle(
                            color: isDragOver
                                ? AppColors.gold
                                : Colors.white.withAlpha(85),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.isUltraCompact ? 6 : 10,
                        vertical: metrics.isUltraCompact ? 4 : 6,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: (metrics.tableCardWidth *
                                        (tableCards.length > 5
                                            ? ((tableCards.length + 1) ~/ 2)
                                            : tableCards.length.clamp(4, 5))) +
                                    (metrics.tableCardSpacing * 6) +
                                    8,
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: metrics.tableCardSpacing,
                            runSpacing: metrics.tableCardSpacing,
                            children: tableCards.map((card) {
                              final isSelected =
                                  _selectedTableCards.contains(card);
                              return GestureDetector(
                                onTap: hideTableCards
                                    ? null
                                    : () {
                                        _audioService.playButtonTap();
                                        setState(() {
                                          if (_selectedTableCards
                                              .contains(card)) {
                                            _selectedTableCards.remove(card);
                                            provider.toggleCardSelection(card);
                                          } else {
                                            _selectedTableCards.add(card);
                                            provider.toggleCardSelection(card);
                                          }
                                        });
                                      },
                                child: AnimatedContainer(
                                  key: _keyForTableCard(card.id),
                                  duration: const Duration(milliseconds: 140),
                                  transform: Matrix4.translationValues(
                                    0.0,
                                    isSelected ? -6.0 : 0.0,
                                    0.0,
                                  ),
                                  child: PlayingCardWidget(
                                    card: card,
                                    isSelectable: true,
                                    isSelected: isSelected,
                                    width: metrics.tableCardWidth,
                                    height: metrics.tableCardHeight,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  // ── Bottom Bar (User Seat + Adaptive Fanned Hand + 3-Option Comms) ──────────

  Widget _buildBottomBar({
    required GameState gs,
    required OnlineGameProvider provider,
    required ResolvedTableSeat bottomSeat,
    required bool isRed,
    required GameplayLandscapeMetrics metrics,
    required bool reactionsEnabled,
    required bool chatMuted,
    required Set<String> blockedUserIds,
    required bool hideCards,
  }) {
    final isMyTurn = provider.isMyTurn;
    final canPlay = isMyTurn && !provider.isProcessing;

    return Container(
      height: metrics.bottomBarHeight,
      padding: EdgeInsets.symmetric(
        horizontal: metrics.isUltraCompact ? 5 : 10,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isRed
              ? [Colors.black.withAlpha(0), Colors.black.withAlpha(115)]
              : [Colors.black.withAlpha(0), Colors.black.withAlpha(24)],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: BottomPlayerSeatCapsule(
              key: _seatAnchors.keyFor(TableSeatPosition.bottom),
              seat: bottomSeat,
              isTeamMode: gs.isTeamMode,
              isRedTheme: isRed,
              metrics: metrics,
              isTimerEnabled: true,
              isTimerPaused: !isMyTurn,
              remainingSeconds: provider.turnTimeRemaining,
            ),
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomCenter,
                child: AdaptiveFannedHand(
                  cards: bottomSeat.player.hand,
                  canPlay: canPlay,
                  hideCards: hideCards,
                  metrics: metrics,
                  feedbackGlowColor: _dragGlowColor,
                  onCardTap: (card) => _playCard(card, provider),
                  onDragStartCard: (c) => _onDragStarted(c, provider),
                  onDragUpdateCard: (c, pos) => _onDragUpdate(c, pos, provider),
                  onDragEndOrCanceled: () => _onDragEndOrCanceled(provider),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: GameplayCommsLauncher(
              activeTab: _activeCommsTab,
              isRedTheme: isRed,
              metrics: metrics,
              reactionsEnabled: reactionsEnabled,
              unreadChatCount: _unreadChatCount,
              onToggleReactions: () =>
                  _toggleCommsTab(CommsPopoverTab.reactions),
              onToggleQuickPhrases: () =>
                  _toggleCommsTab(CommsPopoverTab.quickPhrases),
              onOpenMatchChat: () => _openOnlineMatchChat(
                provider: provider,
                isRed: isRed,
                chatMuted: chatMuted,
                blockedUserIds: blockedUserIds,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Play Card Logic ───────────────────────────────────────────────────────────

  void _playCard(game_card.Card card, OnlineGameProvider provider) {
    if (!provider.isMyTurn || provider.isProcessing) return;

    final gs = provider.gameState;
    if (gs == null) return;

    final options = provider.getPossibleCaptures(card);
    final willCapture = options != null && options.canCapture;

    if (willCapture) {
      _audioService.playCardCapture();
      if (_selectedTableCards.isEmpty) {
        if (options.singleMatches.isNotEmpty) {
          provider.toggleCardSelection(options.singleMatches.first);
        } else if (options.sumCombinations.isNotEmpty) {
          for (final tc in options.sumCombinations.first) {
            provider.toggleCardSelection(tc);
          }
        }
      }
    } else {
      _audioService.playCardPlace();
    }

    provider.playCard(card);
    setState(() => _selectedTableCards.clear());
  }

  // ── Score Boards ──────────────────────────────────────────────────────────────

  void _showRoundEndScore(OnlineGameProvider provider) {
    _showingScoreBoard = true;
    _audioService.playRoundEnd();
    final gs = provider.gameState!;
    final myPlayer = provider.myPlayer!;
    final opponent = provider.opponentPlayer!;
    if (_lastRoundBreakdownRecorded < gs.roundNumber) {
      _lastRoundBreakdownRecorded = gs.roundNumber;
      _completedRoundsHistory.add(_scoreCalc.calculateProvisionalBreakdown(gs));
    }
    Team? myTeam;
    Team? opponentTeam;
    if (gs.isTeamMode && gs.teams.length >= 2) {
      myTeam = gs.getTeamForPlayer(provider.myId) ?? gs.teams[0];
      opponentTeam = gs.teams.firstWhere(
        (t) => t.id != myTeam!.id,
        orElse: () => gs.teams[1],
      );
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => RoundScoreBoard(
        humanPlayer: myPlayer,
        aiPlayer: opponent,
        humanTeam: myTeam,
        opponentTeam: opponentTeam,
        isGameEnd: false,
        isHumanWinner: (myTeam?.score ?? myPlayer.score) >=
            (opponentTeam?.score ?? opponent.score),
        isRedTheme: context.read<ThemeProvider>().isRedTheme,
        onContinue: () {
          Navigator.pop(context);
          _showingScoreBoard = false;
          if (provider.isHost) {
            provider.startNextRound();
            setState(() {
              _isRedeal = true;
              _showDealingAnimation = true;
            });
          }
        },
      ),
    );
  }

  void _showGameEndScore(OnlineGameProvider provider) {
    _showingScoreBoard = true;
    final gs = provider.gameState!;
    final myPlayer = provider.myPlayer!;
    final opponent = provider.opponentPlayer!;
    if (_lastRoundBreakdownRecorded < gs.roundNumber) {
      _lastRoundBreakdownRecorded = gs.roundNumber;
      _completedRoundsHistory.add(_scoreCalc.calculateProvisionalBreakdown(gs));
    }

    Team? myTeam;
    Team? opponentTeam;
    var iWon = gs.winnerPlayerId == provider.myId;
    if (gs.isTeamMode && gs.teams.length >= 2) {
      myTeam = gs.getTeamForPlayer(provider.myId) ?? gs.teams[0];
      opponentTeam = gs.teams.firstWhere(
        (t) => t.id != myTeam!.id,
        orElse: () => gs.teams[1],
      );
      iWon = gs.winnerTeamId == myTeam.id;
    }

    if (iWon) {
      _audioService.playVictory();
    } else {
      _audioService.playDefeat();
    }

    _clearMatchComms();

    try {
      unawaited(context.read<StatisticsService>().refresh());
      unawaited(context.read<WalletProvider>().refresh());
    } catch (_) {}

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => RoundScoreBoard(
        humanPlayer: myPlayer,
        aiPlayer: opponent,
        humanTeam: myTeam,
        opponentTeam: opponentTeam,
        isGameEnd: true,
        isHumanWinner: iWon,
        isRedTheme: context.read<ThemeProvider>().isRedTheme,
        onPlayAgain: () {
          Navigator.pop(context);
          _showingScoreBoard = false;
          _clearMatchComms();
          provider.requestRematch();
        },
        onHome: () {
          _clearMatchComms();
          _audioService.startLobbyMusic();
          Navigator.pop(context);
          provider.leaveGame();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  // ── Opponent Left ─────────────────────────────────────────────────────────────

  void _showOpponentLeftDialog(OnlineGameProvider provider) {
    final l10n = context.l10n;
    _clearMatchComms();
    try {
      unawaited(context.read<StatisticsService>().refresh());
      unawaited(context.read<WalletProvider>().refresh());
    } catch (_) {}
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.exit_to_app, color: Colors.red, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.gameOpponentLeftTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          l10n.gameOpponentLeftBody,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              _clearMatchComms();
              _audioService.startLobbyMusic();
              Navigator.pop(context);
              provider.leaveGame();
              Navigator.of(context).pop();
            },
            child: Text(
              l10n.gameBackHomeButton,
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Dialogs ───────────────────────────────────────────────────────────────────

  void _showExitDialog() {
    final l10n = context.l10n;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          l10n.gameExitTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          l10n.gameExitBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              l10n.gameContinueButton,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              _clearMatchComms();
              unawaited(_specialEvents.cancelAll(stopAudio: true));
              _audioService.startLobbyMusic();
              context.read<OnlineGameProvider>().forfeit();
              Navigator.of(context).pop();
            },
            child: Text(
              l10n.gameLeaveButton,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ── Connection Overlays ───────────────────────────────────────────────────────

  Widget _buildConnectingScreen(bool isRed) {
    return Container(
      decoration: BoxDecoration(
        gradient: isRed
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF8B1538), Color(0xFF3D0A1A)],
              )
            : AppColors.whiteGradient,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.gold),
            const SizedBox(height: 20),
            Text(
              context.l10n.loginConnecting,
              style: TextStyle(
                color: isRed ? Colors.white70 : AppColors.grey800,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReconnectingBanner() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: _pulseCtrl,
        builder: (_, __) => Container(
          color:
              Colors.orange.withAlpha((140 + (_pulseCtrl.value * 60)).toInt()),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            context.l10n.gameReconnectingBanner,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDisconnectedOverlay(OnlineGameProvider provider) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withAlpha(180),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, color: Colors.red, size: 48),
              const SizedBox(height: 12),
              Text(
                context.l10n.termDisconnect,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  _clearMatchComms();
                  provider.leaveGame();
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: Text(context.l10n.gameLeaveButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

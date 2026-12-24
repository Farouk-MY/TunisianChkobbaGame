// lib/features/multiplayer/presentation/widgets/match_chat_sheet.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../reactions/domain/quick_message_models.dart';

class EphemeralChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String content;
  final DateTime createdAt;

  const EphemeralChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.createdAt,
  });

  factory EphemeralChatMessage.fromMap(Map<String, dynamic> map) {
    return EphemeralChatMessage(
      id: map['id'] as String,
      senderId: map['sender_id'] as String,
      senderName: map['sender_name'] as String? ?? 'Joueur',
      content: map['content'] as String? ?? '',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Transport contract for temporary match-scoped chat sessions.
abstract class MatchChatGateway {
  Future<List<EphemeralChatMessage>> loadInitialMessages();
  void subscribe(ValueChanged<EphemeralChatMessage> onMessage);
  Future<void> sendMessage(String content);
  void dispose();
}

/// Authoritative Supabase match chat gateway backed by `match_chat_messages`
/// and `rpc_send_match_chat` during active online matches.
class SupabaseMatchChatGateway implements MatchChatGateway {
  SupabaseMatchChatGateway({required this.matchId});

  final String matchId;
  RealtimeChannel? _channel;

  @override
  Future<List<EphemeralChatMessage>> loadInitialMessages() async {
    final rows = await SupabaseService.client
        .from('match_chat_messages')
        .select()
        .eq('match_id', matchId)
        .order('created_at', ascending: true)
        .limit(50);

    return (rows as List)
        .map((r) =>
            EphemeralChatMessage.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  void subscribe(ValueChanged<EphemeralChatMessage> onMessage) {
    _channel = SupabaseService.client
        .channel('chat-$matchId')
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
            onMessage(EphemeralChatMessage.fromMap(payload.newRecord));
          },
        )
        .subscribe();
  }

  @override
  Future<void> sendMessage(String content) async {
    await SupabaseService.client.rpc('rpc_send_match_chat', params: {
      'p_match_id': matchId,
      'p_content': content,
    });
  }

  @override
  void dispose() {
    unawaited(_channel?.unsubscribe());
    _channel = null;
  }
}

/// Session-only in-memory chat controller used for offline matches and widget
/// tests. Never persists messages to disk or database and clears completely on
/// match end / session exit.
class InMemorySessionChatController extends ChangeNotifier
    implements MatchChatGateway {
  InMemorySessionChatController({
    this.localSenderId = 'human',
    this.localSenderName = 'Joueur',
  });

  String localSenderId;
  String localSenderName;

  final List<EphemeralChatMessage> _messages = [];
  final List<ValueChanged<EphemeralChatMessage>> _subscribers = [];
  int _unreadCount = 0;
  bool _sheetOpen = false;
  int _seq = 0;
  bool _disposed = false;

  List<EphemeralChatMessage> get messages => List.unmodifiable(_messages);
  int get unreadCount => _unreadCount;
  bool get isSheetOpen => _sheetOpen;

  void updateLocalIdentity({
    required String senderId,
    required String senderName,
  }) {
    localSenderId = senderId;
    localSenderName = senderName;
  }

  void markSheetOpened() {
    _sheetOpen = true;
    if (_unreadCount != 0) {
      _unreadCount = 0;
      if (!_disposed) notifyListeners();
    }
  }

  void markSheetClosed() {
    _sheetOpen = false;
  }

  void appendMessage({
    required String senderId,
    required String senderName,
    required String content,
  }) {
    if (_disposed) return;
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final msg = EphemeralChatMessage(
      id: 'session_${++_seq}_${DateTime.now().microsecondsSinceEpoch}',
      senderId: senderId,
      senderName: senderName,
      content: trimmed.length > 240 ? trimmed.substring(0, 240) : trimmed,
      createdAt: DateTime.now(),
    );
    _messages.add(msg);
    if (_messages.length > 80) {
      _messages.removeAt(0);
    }

    if (!_sheetOpen && senderId != localSenderId) {
      _unreadCount++;
    }

    for (final listener in List<ValueChanged<EphemeralChatMessage>>.from(
        _subscribers)) {
      listener(msg);
    }
    notifyListeners();
  }

  void clearSession() {
    _messages.clear();
    _unreadCount = 0;
    _sheetOpen = false;
    if (!_disposed) notifyListeners();
  }

  @override
  Future<List<EphemeralChatMessage>> loadInitialMessages() async =>
      List<EphemeralChatMessage>.from(_messages);

  @override
  void subscribe(ValueChanged<EphemeralChatMessage> onMessage) {
    if (!_subscribers.contains(onMessage)) {
      _subscribers.add(onMessage);
    }
  }

  void unsubscribe(ValueChanged<EphemeralChatMessage> onMessage) {
    _subscribers.remove(onMessage);
  }

  @override
  Future<void> sendMessage(String content) async {
    appendMessage(
      senderId: localSenderId,
      senderName: localSenderName,
      content: content,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _messages.clear();
    _subscribers.clear();
    super.dispose();
  }
}

/// Participant-only ephemeral landscape match chat overlay.
///
/// Docks cleanly to the trailing edge in landscape orientation so the green
/// Chkobba table remains partially visible on the left while a translucent
/// backdrop prevents accidental card taps beneath the panel. Messages clear
/// automatically when the match ends or the player exits.
class MatchChatSheet extends StatefulWidget {
  const MatchChatSheet({
    super.key,
    required this.matchId,
    required this.currentUserId,
    required this.isRedTheme,
    required this.chatMuted,
    required this.blockedUserIds,
    this.gateway,
    this.currentUserName = 'Joueur',
    this.onClosed,
  });

  final String matchId;
  final String currentUserId;
  final bool isRedTheme;
  final bool chatMuted;
  final Set<String> blockedUserIds;
  final MatchChatGateway? gateway;
  final String currentUserName;
  final VoidCallback? onClosed;

  static Future<void> show({
    required BuildContext context,
    required String matchId,
    required String currentUserId,
    required bool isRedTheme,
    required bool chatMuted,
    required Set<String> blockedUserIds,
    MatchChatGateway? gateway,
    String currentUserName = 'Joueur',
    VoidCallback? onClosed,
  }) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Match Chat',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, _, __) => MatchChatSheet(
        matchId: matchId,
        currentUserId: currentUserId,
        isRedTheme: isRedTheme,
        chatMuted: chatMuted,
        blockedUserIds: blockedUserIds,
        gateway: gateway,
        currentUserName: currentUserName,
        onClosed: onClosed,
      ),
      transitionBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: child,
        );
      },
    );
    onClosed?.call();
  }

  @override
  State<MatchChatSheet> createState() => _MatchChatSheetState();
}

class _MatchChatSheetState extends State<MatchChatSheet> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<EphemeralChatMessage> _messages = [];
  late final MatchChatGateway _gateway;
  late final bool _ownsGateway;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ownsGateway = widget.gateway == null;
    _gateway = widget.gateway ??
        SupabaseMatchChatGateway(matchId: widget.matchId);
    if (_gateway is InMemorySessionChatController) {
      (_gateway as InMemorySessionChatController).markSheetOpened();
    }
    unawaited(_loadAndSubscribe());
  }

  void _handleIncomingMessage(EphemeralChatMessage msg) {
    if (!mounted) return;
    if (widget.blockedUserIds.contains(msg.senderId)) return;
    if (_messages.any((m) => m.id == msg.id)) return;
    setState(() => _messages.add(msg));
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _loadAndSubscribe() async {
    try {
      final initial = await _gateway.loadInitialMessages();
      if (!mounted) return;
      _messages
        ..clear()
        ..addAll(
          initial.where((m) => !widget.blockedUserIds.contains(m.senderId)),
        );
      setState(() => _loading = false);
      _scrollToBottom();
      _gateway.subscribe(_handleIncomingMessage);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending || widget.chatMuted) return;
    if (text.length > 240) return;

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _gateway.sendMessage(text);
      _ctrl.clear();
      _scrollToBottom();
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.chatSendError);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    if (_gateway is InMemorySessionChatController) {
      final mem = _gateway as InMemorySessionChatController;
      mem.unsubscribe(_handleIncomingMessage);
      mem.markSheetClosed();
    } else if (_ownsGateway) {
      _gateway.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final panelW = (screenW * (screenW < 620 ? 0.56 : 0.44)).clamp(246.0, 360.0);

    final bg = widget.isRedTheme
        ? const Color(0xFF1F0D19).withAlpha(246)
        : Colors.white.withAlpha(250);
    final txt = widget.isRedTheme ? Colors.white : const Color(0xFF1A1016);
    final sub = widget.isRedTheme ? Colors.white70 : AppColors.grey700;
    final accent = widget.isRedTheme ? AppColors.gold : AppColors.primaryRed;
    final border = widget.isRedTheme
        ? AppColors.goldOpacity(0.55)
        : AppColors.primaryRed.withAlpha(85);

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Translucent tap-to-close barrier preventing accidental card taps
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('match_chat_barrier'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: ColoredBox(color: Colors.black.withAlpha(72)),
            ),
          ),

          // Right-docked landscape panel respecting safe areas & soft keyboard
          SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Container(
                  key: const ValueKey('match_chat_landscape_panel'),
                  width: panelW,
                  margin: const EdgeInsets.fromLTRB(6, 6, 8, 6),
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border, width: 1.4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(145),
                        blurRadius: 22,
                        offset: const Offset(-4, 0),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Compact landscape header
                      SizedBox(
                        height: 34,
                        child: Row(
                          children: [
                            Icon(
                              Icons.chat_bubble_rounded,
                              color: accent,
                              size: 17,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.chatTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: txt,
                                      height: 1.05,
                                    ),
                                  ),
                                  Text(
                                    '⏱ Temp',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 9.0,
                                      fontWeight: FontWeight.w600,
                                      color: sub,
                                      height: 1.05,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('match_chat_close_button'),
                              onPressed: () => Navigator.of(context).pop(),
                              icon: Icon(
                                Icons.close_rounded,
                                color: sub,
                                size: 19,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 8,
                        color: accent.withAlpha(45),
                      ),

                      if (widget.chatMuted)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            l.chatMutedBanner,
                            style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 11,
                            ),
                          ),
                        ),

                      // Scrollable ephemeral message list
                      Expanded(
                        child: _loading
                            ? Center(
                                child: CircularProgressIndicator(
                                  color: accent,
                                  strokeWidth: 2.2,
                                ),
                              )
                            : _messages.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      child: Text(
                                        l.chatEmpty,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: sub,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollCtrl,
                                    itemCount: _messages.length,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    itemBuilder: (_, i) => _buildMessageRow(
                                      _messages[i],
                                      txt: txt,
                                      sub: sub,
                                      accent: accent,
                                    ),
                                  ),
                      ),

                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            _error!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 10.5,
                            ),
                          ),
                        ),

                      // Compact keyboard-safe input bar
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('match_chat_input'),
                              controller: _ctrl,
                              maxLength: 240,
                              enabled: !widget.chatMuted,
                              style: TextStyle(color: txt, fontSize: 12.5),
                              onSubmitted: (_) => _send(),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: l.chatInputHint,
                                hintStyle: TextStyle(color: sub, fontSize: 11.5),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                filled: true,
                                fillColor: widget.isRedTheme
                                    ? Colors.white.withAlpha(14)
                                    : AppColors.grey50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: accent.withAlpha(70),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: accent.withAlpha(65),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: IconButton(
                              key: const ValueKey('match_chat_send_button'),
                              onPressed:
                                  (_sending || widget.chatMuted) ? null : _send,
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                backgroundColor: accent.withAlpha(34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: Icon(
                                Icons.send_rounded,
                                color: accent,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageRow(
    EphemeralChatMessage msg, {
    required Color txt,
    required Color sub,
    required Color accent,
  }) {
    final isMe = msg.senderId == widget.currentUserId;
    final isRtl = QuickPhraseCatalog.isRtlText(msg.content);
    final trimmedName = msg.senderName.trim();
    final initial = trimmedName.isNotEmpty
        ? trimmedName.characters.first.toUpperCase()
        : '?';

    final bubbleColor = isMe
        ? (widget.isRedTheme
            ? AppColors.goldOpacity(0.24)
            : AppColors.primaryRed.withAlpha(24))
        : (widget.isRedTheme
            ? Colors.white.withAlpha(18)
            : AppColors.grey50);

    final avatar = CircleAvatar(
      radius: 11,
      backgroundColor: isMe
          ? accent.withAlpha(45)
          : (widget.isRedTheme
              ? Colors.white.withAlpha(26)
              : AppColors.primaryRed.withAlpha(22)),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: isMe ? accent : txt,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            avatar,
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isMe ? accent.withAlpha(80) : sub.withAlpha(35),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    isRtl ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    msg.senderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isMe ? accent : sub,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Directionality(
                    textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(
                      msg.content,
                      style: TextStyle(
                        fontSize: 12.2,
                        color: txt,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 6),
            avatar,
          ],
        ],
      ),
    );
  }
}

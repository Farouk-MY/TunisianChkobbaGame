import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../multiplayer/data/services/matchmaking_service.dart';
import '../../../multiplayer/presentation/providers/online_game_provider.dart';
import '../../data/social_provider.dart';

/// Complete Friends, Friend Code Search, Requests, Blocks & Match Invitation screen.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  bool _inviting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _inviteFriend(SocialPlayerSummary friend) async {
    if (_inviting) return;
    setState(() => _inviting = true);
    try {
      final match = await MatchmakingService.instance.createMatch(
        targetScore: 21,
        mode: '1v1',
        stakeCoins: 0,
        isPrivate: true,
      );
      if (!mounted) return;
      await context
          .read<SocialProvider>()
          .sendMatchInvitation(friend.id, match.id);
      if (!mounted) return;
      await context.read<OnlineGameProvider>().syncFromServer(match.id);
      if (!mounted) return;
      Navigator.pushNamed(context, '/lobby');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonErrorMessage(e.toString()))),
      );
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  void _showPlayerPreview(SocialPlayerSummary player) {
    final l = context.l10n;
    final theme = context.read<ThemeProvider>();
    final winRate = player.gamesPlayed > 0
        ? (player.gamesWon / player.gamesPlayed * 100).round()
        : 0;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            theme.isRedTheme ? const Color(0xFF1F0F1A) : Colors.white,
        title:
            Text(player.displayName, style: TextStyle(color: theme.textColor)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${player.friendCode} • ⚡ ${player.eloRating} ELO',
                style: const TextStyle(
                    color: AppColors.gold, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${l.statsMatchesPlayed}: ${player.gamesPlayed} · ${l.statsWinRate}: $winRate%',
              style: TextStyle(color: theme.secondaryTextColor),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final social = context.watch<SocialProvider>();
    final l = context.l10n;
    final isRed = theme.isRedTheme;
    final txt = theme.textColor;
    final sub = theme.secondaryTextColor;
    final cardBg = isRed ? AppColors.whiteOpacity(0.08) : Colors.white;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isRed ? AppColors.primaryGradient : AppColors.whiteGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_ios, color: txt),
                    ),
                    const Icon(Icons.group_rounded,
                        color: AppColors.gold, size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.friendsTitle,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: txt,
                        ),
                      ),
                    ),
                    // Friend Code Chip (LTR protected)
                    InkWell(
                      onTap: () {
                        Clipboard.setData(
                            ClipboardData(text: social.myFriendCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l.friendsCodeCopied)),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.goldOpacity(0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.goldOpacity(0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${l.friendsMyCodeLabel}: ',
                                style: TextStyle(fontSize: 10, color: sub)),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                social.myFriendCode,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.copy,
                                size: 13, color: AppColors.gold),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: social.refreshAll,
                      icon: const Icon(Icons.refresh, color: AppColors.gold),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        style: TextStyle(color: txt, fontSize: 13),
                        onSubmitted: social.searchPlayers,
                        decoration: InputDecoration(
                          hintText: l.friendsSearchHint,
                          hintStyle: TextStyle(color: sub, fontSize: 12),
                          filled: true,
                          fillColor: cardBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: theme.borderColor),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => social.searchPlayers(_searchCtrl.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.darkRed,
                      ),
                      child: const Icon(Icons.search),
                    ),
                  ],
                ),
              ),
              if (social.searchResults.isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(maxHeight: 110),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.goldOpacity(0.4)),
                  ),
                  child: ListView(
                    children: [
                      for (final p in social.searchResults)
                        ListTile(
                          dense: true,
                          title:
                              Text(p.displayName, style: TextStyle(color: txt)),
                          subtitle: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text('${p.friendCode} • ⚡ ${p.eloRating}',
                                style: TextStyle(color: sub, fontSize: 11)),
                          ),
                          trailing: TextButton(
                            onPressed: () => social.sendFriendRequest(p.id),
                            child: Text(l.friendsSendRequest),
                          ),
                        ),
                    ],
                  ),
                ),
              TabBar(
                controller: _tabController,
                labelColor: AppColors.gold,
                unselectedLabelColor: sub,
                indicatorColor: AppColors.gold,
                tabs: [
                  Tab(text: '${l.friendsTabList} (${social.friends.length})'),
                  Tab(
                      text:
                          '${l.friendsTabRequests} (${social.incomingRequests.length})'),
                  Tab(
                      text:
                          '${l.friendsTabBlocked} (${social.blockedUsers.length})'),
                ],
              ),
              Expanded(
                child: social.isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.gold),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildFriendsTab(l, social, cardBg, txt, sub, theme),
                          _buildRequestsTab(l, social, cardBg, txt, sub, theme),
                          _buildBlockedTab(l, social, cardBg, txt, sub, theme),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFriendsTab(
    dynamic l,
    SocialProvider social,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    if (social.friends.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l.friendsEmptyList,
              textAlign: TextAlign.center, style: TextStyle(color: sub)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final f in social.friends)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.borderColor),
            ),
            child: ListTile(
              onTap: () => _showPlayerPreview(f.peer),
              title: Text(f.peer.displayName,
                  style: TextStyle(color: txt, fontWeight: FontWeight.bold)),
              subtitle: Directionality(
                textDirection: TextDirection.ltr,
                child: Text('${f.peer.friendCode} • ⚡ ${f.peer.eloRating}',
                    style: TextStyle(color: sub, fontSize: 11)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: _inviting ? null : () => _inviteFriend(f.peer),
                    icon: const Icon(Icons.sports_esports, size: 15),
                    label: Text(l.friendsInviteMatch,
                        style: const TextStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.darkRed,
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, color: sub),
                    onSelected: (val) {
                      if (val == 'remove') social.removeFriend(f.peer.id);
                      if (val == 'block') social.blockUser(f.peer.id);
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: 'remove', child: Text(l.friendsRemove)),
                      PopupMenuItem(
                          value: 'block', child: Text(l.friendsBlock)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRequestsTab(
    dynamic l,
    SocialProvider social,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    final all = [...social.incomingRequests, ...social.outgoingRequests];
    if (all.isEmpty) {
      return Center(
        child: Text(l.notificationsEmpty, style: TextStyle(color: sub)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final req in social.incomingRequests)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.goldOpacity(0.4)),
            ),
            child: ListTile(
              title: Text(req.peer.displayName, style: TextStyle(color: txt)),
              subtitle: Text(req.peer.friendCode,
                  style: TextStyle(color: sub, fontSize: 11)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => social.respondFriendRequest(req.id, true),
                    child: Text(l.friendsAccept,
                        style: const TextStyle(color: AppColors.success)),
                  ),
                  TextButton(
                    onPressed: () => social.respondFriendRequest(req.id, false),
                    child: Text(l.friendsDecline,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                ],
              ),
            ),
          ),
        for (final out in social.outgoingRequests)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.borderColor),
            ),
            child: ListTile(
              title: Text(out.peer.displayName, style: TextStyle(color: txt)),
              subtitle: Text(out.peer.friendCode,
                  style: TextStyle(color: sub, fontSize: 11)),
              trailing: TextButton(
                onPressed: () => social.cancelFriendRequest(out.id),
                child: Text(l.friendsCancel),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBlockedTab(
    dynamic l,
    SocialProvider social,
    Color cardBg,
    Color txt,
    Color sub,
    ThemeProvider theme,
  ) {
    if (social.blockedUsers.isEmpty) {
      return Center(
        child: Text(l.notificationsEmpty, style: TextStyle(color: sub)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final b in social.blockedUsers)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.borderColor),
            ),
            child: ListTile(
              title: Text(b.displayName, style: TextStyle(color: txt)),
              trailing: TextButton(
                onPressed: () => social.unblockUser(b.id),
                child: Text(l.friendsUnblock),
              ),
            ),
          ),
      ],
    );
  }
}

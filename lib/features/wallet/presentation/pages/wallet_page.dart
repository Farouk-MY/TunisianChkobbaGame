import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localization_config.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../data/wallet_provider.dart';

/// Server-backed virtual coin wallet, daily reward, and append-only ledger screen.
class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  String _txLabel(BuildContext context, String txType) {
    final l = context.l10n;
    switch (txType) {
      case 'starter_bonus':
        return l.termWallet;
      case 'daily_reward':
        return l.walletDailyRewardTitle(20);
      case 'stake_reserve':
        return l.termStake;
      case 'match_win_payout':
        return l.termVictory;
      case 'match_draw_refund':
      case 'match_cancel_refund':
        return l.commonConfirm;
      default:
        return txType;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final wallet = context.watch<WalletProvider>();
    final l = context.l10n;
    final isRed = theme.isRedTheme;
    final txt = theme.textColor;
    final sub = theme.secondaryTextColor;
    final cardBg = isRed ? AppColors.whiteOpacity(0.08) : Colors.white;
    final s = wallet.summary;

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
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_ios, color: txt),
                    ),
                    const Icon(Icons.account_balance_wallet_rounded,
                        color: AppColors.gold, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.walletTitle,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: txt,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: wallet.isLoading ? null : wallet.refresh,
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.gold),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: wallet.isLoading && wallet.transactions.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.gold),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.goldOpacity(0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.goldOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline,
                                    color: AppColors.gold, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l.walletVirtualOnlyNotice,
                                    style: TextStyle(fontSize: 11, color: txt),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _balanceCard(l.walletTotalCoins, s.totalCoins,
                                  cardBg, txt, sub, theme),
                              const SizedBox(width: 10),
                              _balanceCard(
                                  l.walletAvailableCoins,
                                  s.availableCoins,
                                  cardBg,
                                  AppColors.gold,
                                  sub,
                                  theme),
                              const SizedBox(width: 10),
                              _balanceCard(
                                  l.walletReservedCoins,
                                  s.reservedCoins,
                                  cardBg,
                                  Colors.orangeAccent,
                                  sub,
                                  theme),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: AppColors.goldOpacity(0.45)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.card_giftcard_rounded,
                                    color: AppColors.gold, size: 28),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l.walletDailyRewardTitle(
                                            s.dailyRewardAmount),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: txt,
                                        ),
                                      ),
                                      Text(
                                        s.canClaimDaily
                                            ? l.walletDailyClaimNow
                                            : l.walletDailyClaimedNext,
                                        style:
                                            TextStyle(fontSize: 11, color: sub),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed:
                                      (s.canClaimDaily && !wallet.isClaiming)
                                          ? wallet.claimDailyReward
                                          : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.gold,
                                    foregroundColor: AppColors.darkRed,
                                  ),
                                  child: wallet.isClaiming
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : Text(l.commonConfirm),
                                ),
                              ],
                            ),
                          ),
                          if (wallet.error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              l.commonErrorMessage(wallet.error!),
                              style: const TextStyle(
                                  color: Colors.redAccent, fontSize: 12),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            l.walletTransactionsTitle,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: txt,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (wallet.transactions.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Center(
                                child: Text(
                                  l.walletEmptyTransactions,
                                  style: TextStyle(color: sub, fontSize: 13),
                                ),
                              ),
                            )
                          else
                            for (final tx in wallet.transactions)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: theme.borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      tx.amount >= 0
                                          ? Icons.add_circle_outline
                                          : Icons.remove_circle_outline,
                                      color: tx.amount >= 0
                                          ? AppColors.success
                                          : Colors.orangeAccent,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _txLabel(context, tx.txType),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: txt,
                                            ),
                                          ),
                                          Text(
                                            '${tx.balanceBefore} → ${tx.balanceAfter}',
                                            style: TextStyle(
                                                fontSize: 11, color: sub),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        '${tx.amount >= 0 ? "+" : ""}${tx.amount}',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                          color: tx.amount >= 0
                                              ? AppColors.success
                                              : Colors.orangeAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _balanceCard(
    String label,
    int value,
    Color bg,
    Color valColor,
    Color sub,
    ThemeProvider theme,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.borderColor),
        ),
        child: Column(
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: valColor,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: sub),
            ),
          ],
        ),
      ),
    );
  }
}

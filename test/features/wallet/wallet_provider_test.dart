import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/features/wallet/data/wallet_provider.dart';

class _FakeWalletGateway implements WalletGateway {
  WalletSummary nextSummary = const WalletSummary(
    totalCoins: 100,
    reservedCoins: 25,
    availableCoins: 75,
    dailyRewardAmount: 20,
    canClaimDaily: true,
  );
  bool claimAlreadyClaimed = false;
  int claimCalls = 0;

  @override
  Future<WalletSummary> getOrInitWallet() async => nextSummary;

  @override
  Future<Map<String, dynamic>> claimDailyReward(String idempotencyKey) async {
    claimCalls++;
    if (claimAlreadyClaimed) {
      return {
        'claimed': false,
        'already_claimed': true,
        'wallet': {
          'total_coins': nextSummary.totalCoins,
          'reserved_coins': nextSummary.reservedCoins,
          'available_coins': nextSummary.availableCoins,
          'daily_reward_amount': 20,
          'can_claim_daily': false,
        },
      };
    }
    claimAlreadyClaimed = true;
    nextSummary = WalletSummary(
      totalCoins: nextSummary.totalCoins + 20,
      reservedCoins: nextSummary.reservedCoins,
      availableCoins: nextSummary.availableCoins + 20,
      dailyRewardAmount: 20,
      canClaimDaily: false,
    );
    return {
      'claimed': true,
      'wallet': {
        'total_coins': nextSummary.totalCoins,
        'reserved_coins': nextSummary.reservedCoins,
        'available_coins': nextSummary.availableCoins,
        'daily_reward_amount': 20,
        'can_claim_daily': false,
      },
    };
  }

  @override
  Future<List<WalletTransaction>> fetchTransactions(String userId) async => [
        WalletTransaction(
          id: 'tx_1',
          txType: 'starter_bonus',
          amount: 100,
          balanceBefore: 0,
          balanceAfter: 100,
          reservedBefore: 0,
          reservedAfter: 0,
          status: 'completed',
          createdAt: DateTime(2026, 12, 14),
        ),
      ];
}

void main() {
  group('Virtual Coin Economy WalletProvider', () {
    test(
        'loads authenticated wallet summary, claims daily bonus once, and clears on guest switch',
        () async {
      final gateway = _FakeWalletGateway();
      final wallet = WalletProvider(gateway: gateway, enableRealtime: false);

      // Guest state stays empty (server wallet only for authenticated players)
      await wallet.syncWithAccount(userId: null, isAnonymous: true);
      expect(wallet.summary.totalCoins, 0);

      // Authenticated load
      await wallet.syncWithAccount(userId: 'user_1', isAnonymous: false);
      expect(wallet.summary.totalCoins, 100);
      expect(wallet.summary.reservedCoins, 25);
      expect(wallet.summary.availableCoins, 75);
      expect(wallet.summary.canClaimDaily, isTrue);
      expect(wallet.transactions.length, 1);

      // Claim daily reward -> credits +20 and prevents repeat daily claim
      final claimed = await wallet.claimDailyReward();
      expect(claimed, isTrue);
      expect(wallet.summary.totalCoins, 120);
      expect(wallet.summary.availableCoins, 95);
      expect(wallet.summary.canClaimDaily, isFalse);

      final claimedAgain = await wallet.claimDailyReward();
      expect(claimedAgain, isFalse);

      // Switching back to anonymous clears account wallet immediately
      await wallet.syncWithAccount(userId: null, isAnonymous: true);
      expect(wallet.summary.totalCoins, 0);
      expect(wallet.transactions, isEmpty);
      wallet.dispose();
    });
  });
}

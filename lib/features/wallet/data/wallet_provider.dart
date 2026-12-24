import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';

class WalletTransaction {
  final String id;
  final String? matchId;
  final String txType;
  final int amount;
  final int balanceBefore;
  final int balanceAfter;
  final int reservedBefore;
  final int reservedAfter;
  final String status;
  final DateTime createdAt;

  const WalletTransaction({
    required this.id,
    this.matchId,
    required this.txType,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.reservedBefore,
    required this.reservedAfter,
    required this.status,
    required this.createdAt,
  });

  factory WalletTransaction.fromMap(Map<String, dynamic> map) {
    return WalletTransaction(
      id: map['id'] as String,
      matchId: map['match_id'] as String?,
      txType: map['tx_type'] as String? ?? 'unknown',
      amount: map['amount'] as int? ?? 0,
      balanceBefore: map['balance_before'] as int? ?? 0,
      balanceAfter: map['balance_after'] as int? ?? 0,
      reservedBefore: map['reserved_before'] as int? ?? 0,
      reservedAfter: map['reserved_after'] as int? ?? 0,
      status: map['status'] as String? ?? 'completed',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class WalletSummary {
  final int totalCoins;
  final int reservedCoins;
  final int availableCoins;
  final int dailyRewardAmount;
  final bool canClaimDaily;
  final DateTime? lastDailyClaimAt;
  final DateTime? nextDailyClaimAt;

  const WalletSummary({
    this.totalCoins = 0,
    this.reservedCoins = 0,
    this.availableCoins = 0,
    this.dailyRewardAmount = 20,
    this.canClaimDaily = false,
    this.lastDailyClaimAt,
    this.nextDailyClaimAt,
  });

  factory WalletSummary.fromMap(Map<String, dynamic> map) {
    final total = map['total_coins'] as int? ?? 0;
    final reserved = map['reserved_coins'] as int? ?? 0;
    final avail = map['available_coins'] as int? ?? (total - reserved);
    return WalletSummary(
      totalCoins: total,
      reservedCoins: reserved,
      availableCoins: avail < 0 ? 0 : avail,
      dailyRewardAmount: map['daily_reward_amount'] as int? ?? 20,
      canClaimDaily: map['can_claim_daily'] as bool? ?? false,
      lastDailyClaimAt: map['last_daily_claim_at'] != null
          ? DateTime.tryParse(map['last_daily_claim_at'].toString())
          : null,
      nextDailyClaimAt: map['next_daily_claim_at'] != null
          ? DateTime.tryParse(map['next_daily_claim_at'].toString())
          : null,
    );
  }
}

abstract class WalletGateway {
  Future<WalletSummary> getOrInitWallet();
  Future<Map<String, dynamic>> claimDailyReward(String idempotencyKey);
  Future<List<WalletTransaction>> fetchTransactions(String userId);
}

class _SupabaseWalletGateway implements WalletGateway {
  @override
  Future<WalletSummary> getOrInitWallet() async {
    final data = await SupabaseService.client.rpc('rpc_get_or_init_wallet');
    return WalletSummary.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<Map<String, dynamic>> claimDailyReward(String idempotencyKey) async {
    final res = await SupabaseService.client.rpc(
      'rpc_claim_daily_reward',
      params: {'p_idempotency_key': idempotencyKey},
    );
    return Map<String, dynamic>.from(res as Map);
  }

  @override
  Future<List<WalletTransaction>> fetchTransactions(String userId) async {
    final rows = await SupabaseService.client
        .from('wallet_transactions')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return [
      for (final row in (rows as List))
        WalletTransaction.fromMap(Map<String, dynamic>.from(row as Map)),
    ];
  }
}

/// Account-scoped virtual coin wallet provider backed by server RPCs & ledger.
class WalletProvider extends ChangeNotifier {
  WalletProvider({
    WalletGateway? gateway,
    bool enableRealtime = true,
  })  : _gateway = gateway ?? _SupabaseWalletGateway(),
        _enableRealtime = enableRealtime;

  final WalletGateway _gateway;
  final bool _enableRealtime;

  String? _activeUserId;
  bool _isGuest = true;
  bool _isLoading = false;
  bool _isClaiming = false;
  String? _error;
  WalletSummary _summary = const WalletSummary();
  List<WalletTransaction> _transactions = const [];
  RealtimeChannel? _walletChannel;
  int _syncEpoch = 0;

  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  bool get isClaiming => _isClaiming;
  String? get error => _error;
  WalletSummary get summary => _summary;
  List<WalletTransaction> get transactions => List.unmodifiable(_transactions);

  Future<void> syncWithAccount({
    required String? userId,
    required bool isAnonymous,
  }) async {
    if (userId == null) {
      _clearWallet();
      return;
    }
    if (_activeUserId == userId && _syncEpoch > 0) return;

    _activeUserId = userId;
    _isGuest = isAnonymous;
    final epoch = ++_syncEpoch;
    _subscribeRealtime(userId);
    await refresh(expectedEpoch: epoch);
  }

  void _subscribeRealtime(String userId) {
    if (!_enableRealtime) return;
    unawaited(_walletChannel?.unsubscribe());
    try {
      _walletChannel = SupabaseService.client
          .channel('wallet-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'wallets',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => unawaited(refresh()),
          )
          .subscribe();
    } catch (e) {
      debugPrint('[WalletProvider] Realtime subscription skipped: $e');
    }
  }

  Future<void> refresh({int? expectedEpoch}) async {
    final userId = _activeUserId;
    if (userId == null) return;
    final epoch = expectedEpoch ?? _syncEpoch;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _gateway.getOrInitWallet(),
        _gateway.fetchTransactions(userId),
      ]);
      if (epoch != _syncEpoch || _activeUserId != userId) return;
      _summary = results[0] as WalletSummary;
      _transactions = results[1] as List<WalletTransaction>;
      _error = null;
    } catch (e) {
      if (epoch != _syncEpoch) return;
      _error = e.toString();
    } finally {
      if (epoch == _syncEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> claimDailyReward() async {
    final userId = _activeUserId;
    if (userId == null || _isClaiming) return false;

    _isClaiming = true;
    _error = null;
    notifyListeners();

    try {
      final now = DateTime.now().toUtc();
      final dayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final nonce = Random.secure().nextInt(999999);
      final idemKey = 'daily:$userId:$dayKey:$nonce';
      final res = await _gateway.claimDailyReward(idemKey);
      if (res['wallet'] is Map) {
        _summary = WalletSummary.fromMap(
          Map<String, dynamic>.from(res['wallet'] as Map),
        );
      }
      _transactions = await _gateway.fetchTransactions(userId);
      _isClaiming = false;
      notifyListeners();
      return res['claimed'] == true;
    } catch (e) {
      _error = e.toString();
      _isClaiming = false;
      notifyListeners();
      return false;
    }
  }

  void _clearWallet() {
    ++_syncEpoch;
    _activeUserId = null;
    _isGuest = true;
    _summary = const WalletSummary();
    _transactions = const [];
    _error = null;
    _isLoading = false;
    unawaited(_walletChannel?.unsubscribe());
    _walletChannel = null;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_walletChannel?.unsubscribe());
    super.dispose();
  }
}

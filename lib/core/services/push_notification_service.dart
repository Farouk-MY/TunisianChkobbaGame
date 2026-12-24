import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Abstraction for background push notification providers (e.g. FCM).
///
/// Allows clean registration into `public.user_push_tokens` when external
/// platform credentials (`android/app/google-services.json`, Apple APNs)
/// are supplied, while cleanly reporting unconfigured status otherwise.
abstract class PushMessagingGateway {
  bool get isBackgroundPushConfigured;
  String? get configurationBlockerReason;
  Future<String?> fetchDevicePushToken();
}

class UnconfiguredFcmPushGateway implements PushMessagingGateway {
  @override
  bool get isBackgroundPushConfigured => false;

  @override
  String? get configurationBlockerReason =>
      'Missing Firebase project config (android/app/google-services.json)';

  @override
  Future<String?> fetchDevicePushToken() async => null;
}

class PushNotificationService {
  PushNotificationService({PushMessagingGateway? gateway})
      : _gateway = gateway ?? UnconfiguredFcmPushGateway();

  final PushMessagingGateway _gateway;

  bool get isBackgroundPushConfigured => _gateway.isBackgroundPushConfigured;
  String? get configurationBlockerReason => _gateway.configurationBlockerReason;

  Future<void> syncDeviceTokenIfConfigured(String userId) async {
    if (!_gateway.isBackgroundPushConfigured) return;
    try {
      final token = await _gateway.fetchDevicePushToken();
      if (token == null || token.isEmpty) return;
      final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
      await SupabaseService.client.from('user_push_tokens').upsert({
        'user_id': userId,
        'token': token,
        'platform': platform,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('[PushNotificationService] Token sync failed: $e');
    }
  }
}

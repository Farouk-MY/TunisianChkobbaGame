// lib/core/services/auth_service.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

/// Categorized Google Sign-In failure modes for diagnostics & UX.
enum GoogleAuthFailureType {
  cancelled,
  developerConfig,
  missingToken,
  playServicesUnavailable,
  networkOrSupabase,
  alreadyInProgress,
  unknown,
}

/// Typed exception surfaced by `AuthService.signInWithGoogle`.
class GoogleAuthException implements Exception {
  final GoogleAuthFailureType type;
  final String userMessage;
  final String? diagnosticCode;

  const GoogleAuthException({
    required this.type,
    required this.userMessage,
    this.diagnosticCode,
  });

  @override
  String toString() => userMessage;
}

/// Normalized Google OAuth credentials returned from platform sign-in.
class GoogleSignInCredentials {
  final String? idToken;
  final String? accessToken;
  final String? email;
  final String? displayName;
  final String? photoUrl;

  const GoogleSignInCredentials({
    this.idToken,
    this.accessToken,
    this.email,
    this.displayName,
    this.photoUrl,
  });
}

/// Testable abstraction over `package:google_sign_in`.
abstract class GoogleSignInGateway {
  Future<GoogleSignInCredentials?> signIn();
  Future<void> signOut();
}

class _DefaultGoogleSignInGateway implements GoogleSignInGateway {
  _DefaultGoogleSignInGateway({required String webClientId})
      : _googleSignIn = GoogleSignIn(
          serverClientId: webClientId,
          scopes: const ['email', 'profile'],
        );

  final GoogleSignIn _googleSignIn;

  @override
  Future<GoogleSignInCredentials?> signIn() async {
    final account = await _googleSignIn.signIn();
    if (account == null) return null;
    final auth = await account.authentication;
    return GoogleSignInCredentials(
      idToken: auth.idToken,
      accessToken: auth.accessToken,
      email: account.email,
      displayName: account.displayName,
      photoUrl: account.photoUrl,
    );
  }

  @override
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('[AuthService] GoogleSignIn signOut warning: $e');
    }
  }
}

/// Testable abstraction over Supabase Auth and `profiles` table calls.
abstract class SupabaseAuthGateway {
  User? get currentUser;
  Stream<AuthState> get onAuthStateChange;
  Future<AuthResponse> signInAnonymously();
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  });
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  });
  Future<AuthResponse> signInWithGoogleTokens({
    required String idToken,
    String? accessToken,
  });
  Future<void> signOut();
  Future<void> updateUserDisplayName(String newName);
  Future<Map<String, dynamic>?> fetchProfile(String userId);
  Future<void> upsertProfile(Map<String, dynamic> profileData);
  Future<void> updateProfileFields(String userId, Map<String, dynamic> fields);
}

class _DefaultSupabaseAuthGateway implements SupabaseAuthGateway {
  @override
  User? get currentUser => SupabaseService.auth.currentUser;

  @override
  Stream<AuthState> get onAuthStateChange =>
      SupabaseService.auth.onAuthStateChange;

  @override
  Future<AuthResponse> signInAnonymously() =>
      SupabaseService.auth.signInAnonymously();

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) {
    return SupabaseService.auth.signUp(
      email: email,
      password: password,
      data: {'display_name': displayName},
    );
  }

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) {
    return SupabaseService.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<AuthResponse> signInWithGoogleTokens({
    required String idToken,
    String? accessToken,
  }) {
    return SupabaseService.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  @override
  Future<void> signOut() => SupabaseService.auth.signOut();

  @override
  Future<void> updateUserDisplayName(String newName) async {
    await SupabaseService.auth.updateUser(
      UserAttributes(data: {'display_name': newName}),
    );
  }

  @override
  Future<Map<String, dynamic>?> fetchProfile(String userId) {
    return SupabaseService.client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
  }

  @override
  Future<void> upsertProfile(Map<String, dynamic> profileData) {
    return SupabaseService.client
        .from('profiles')
        .upsert(profileData, onConflict: 'id');
  }

  @override
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  ) {
    return SupabaseService.client
        .from('profiles')
        .update(fields)
        .eq('id', userId);
  }
}

/// Authentication service wrapping Supabase Auth + native Google Sign-In.
///
/// Supports: Anonymous (guest), Email/Password, and Google sign-in.
/// Manages player profile metadata without exposing private tokens in logs.
class AuthService extends ChangeNotifier {
  static const String defaultGoogleWebClientId =
      '247782621193-eogharpja51he66b7p4mur858351sh7c.apps.googleusercontent.com';

  AuthService({
    GoogleSignInGateway? googleSignInGateway,
    SupabaseAuthGateway? supabaseGateway,
    String googleWebClientId = defaultGoogleWebClientId,
  })  : _googleWebClientId = googleWebClientId,
        _supabaseGateway = supabaseGateway ?? _DefaultSupabaseAuthGateway(),
        _googleGateway = googleSignInGateway ??
            _DefaultGoogleSignInGateway(webClientId: googleWebClientId) {
    _authSubscription = _supabaseGateway.onAuthStateChange.listen((data) {
      _user = data.session?.user;
      if (_user != null) {
        unawaited(_loadProfile());
      } else {
        _resetCachedProfile();
      }
      notifyListeners();
    });
    _user = _supabaseGateway.currentUser;
    if (_user != null) {
      unawaited(_loadProfile());
    }
  }

  final String _googleWebClientId;
  final SupabaseAuthGateway _supabaseGateway;
  final GoogleSignInGateway _googleGateway;

  User? _user;
  StreamSubscription<AuthState>? _authSubscription;
  bool _isGoogleSignInInProgress = false;

  // Cached profile data
  String _gender = 'male';
  String _cachedDisplayName = 'Joueur';
  String? _cachedAvatarUrl;
  int _eloRating = 1000;
  int _gamesPlayed = 0;
  int _gamesWon = 0;
  int _totalChkobbas = 0;

  // ─── Getters ───────────────────────────────────────────────────────────────

  User? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isAnonymous => _user?.isAnonymous ?? true;
  String? get userId => _user?.id;
  bool get isGoogleSignInInProgress => _isGoogleSignInInProgress;
  String get googleWebClientId => _googleWebClientId;

  /// Player gender: 'male' or 'female' — used for voice/sound effects.
  String get gender => _gender;
  String get displayName => _cachedDisplayName;
  String? get avatarUrl => _cachedAvatarUrl;
  String get email => _user?.email ?? '';
  int get eloRating => _eloRating;
  int get gamesPlayed => _gamesPlayed;
  int get gamesWon => _gamesWon;
  int get totalChkobbas => _totalChkobbas;

  void _resetCachedProfile() {
    _gender = 'male';
    _cachedDisplayName = 'Joueur';
    _cachedAvatarUrl = null;
    _eloRating = 1000;
    _gamesPlayed = 0;
    _gamesWon = 0;
    _totalChkobbas = 0;
  }

  // ─── Profile Loading ───────────────────────────────────────────────────────

  Future<void> _loadProfile() async {
    final currentUser = _user;
    if (currentUser == null) return;

    try {
      final data = await _supabaseGateway.fetchProfile(currentUser.id);

      if (data != null && _user?.id == currentUser.id) {
        _cachedDisplayName = data['display_name'] as String? ?? 'Joueur';
        _cachedAvatarUrl = data['avatar_url'] as String?;
        _gender = data['gender'] as String? ?? 'male';
        _eloRating = data['elo_rating'] as int? ?? 1000;
        _gamesPlayed = data['games_played'] as int? ?? 0;
        _gamesWon = data['games_won'] as int? ?? 0;
        _totalChkobbas = data['total_chkobbas'] as int? ?? 0;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[AuthService] _loadProfile failed: $e');
      final meta = _user?.userMetadata;
      _cachedDisplayName = meta?['display_name'] as String? ??
          meta?['full_name'] as String? ??
          meta?['name'] as String? ??
          'Joueur';
      _cachedAvatarUrl = meta?['avatar_url'] as String?;
    }
  }

  Future<void> refreshProfile() => _loadProfile();

  // ─── Anonymous / Guest ─────────────────────────────────────────────────────

  Future<AuthResponse> signInAnonymous() async {
    try {
      final response = await _supabaseGateway.signInAnonymously();
      _user = response.user;
      if (_user != null) {
        await _ensureProfile();
      }
      notifyListeners();
      return response;
    } catch (e) {
      debugPrint('[AuthService] anonymous sign-in failed: $e');
      rethrow;
    }
  }

  // ─── Email / Password ──────────────────────────────────────────────────────

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
    String gender = 'male',
  }) async {
    try {
      final response = await _supabaseGateway.signUpWithEmail(
        email: email,
        password: password,
        displayName: displayName,
      );
      _user = response.user;
      if (_user != null) {
        await _ensureProfile(name: displayName, gender: gender);
      }
      notifyListeners();
      return response;
    } catch (e) {
      debugPrint('[AuthService] email sign-up failed: $e');
      rethrow;
    }
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabaseGateway.signInWithPassword(
        email: email,
        password: password,
      );
      _user = response.user;
      if (_user != null) {
        await _loadProfile();
      }
      notifyListeners();
      return response;
    } catch (e) {
      debugPrint('[AuthService] email sign-in failed: $e');
      rethrow;
    }
  }

  // ─── Google ────────────────────────────────────────────────────────────────

  /// Sign in with Google using native Google Sign-In + Supabase ID token.
  ///
  /// Classifies Play Services & Supabase errors (`ApiException: 10`, cancel,
  /// missing token, network/Supabase auth failures) cleanly without leaking
  /// credentials or leaving stuck in-flight state.
  Future<AuthResponse> signInWithGoogle() async {
    if (_isGoogleSignInInProgress) {
      throw const GoogleAuthException(
        type: GoogleAuthFailureType.alreadyInProgress,
        userMessage: 'Connexion Google déjà en cours...',
      );
    }

    if (_googleWebClientId.isEmpty ||
        _googleWebClientId.startsWith('YOUR_WEB_CLIENT_ID')) {
      throw const GoogleAuthException(
        type: GoogleAuthFailureType.developerConfig,
        userMessage: 'Client Web Google OAuth non configuré.',
        diagnosticCode: 'INVALID_WEB_CLIENT_ID',
      );
    }

    _isGoogleSignInInProgress = true;
    notifyListeners();

    try {
      debugPrint('[AuthService] Starting Google sign-in flow...');
      final creds = await _googleGateway.signIn();

      if (creds == null) {
        debugPrint('[AuthService] Google sign-in cancelled by user.');
        throw const GoogleAuthException(
          type: GoogleAuthFailureType.cancelled,
          userMessage: 'Connexion Google annulée.',
          diagnosticCode: 'CANCELLED',
        );
      }

      final idToken = creds.idToken;
      if (idToken == null || idToken.isEmpty) {
        debugPrint('[AuthService] Missing Google ID token.');
        throw const GoogleAuthException(
          type: GoogleAuthFailureType.missingToken,
          userMessage:
              'Jeton Google introuvable. Vérifiez que le Client ID Web OAuth correspond au projet Firebase/Google Cloud.',
          diagnosticCode: 'MISSING_ID_TOKEN',
        );
      }

      debugPrint('[AuthService] Exchanging Google token with Supabase...');
      final response = await _supabaseGateway.signInWithGoogleTokens(
        idToken: idToken,
        accessToken: creds.accessToken,
      );

      _user = response.user;
      if (_user != null) {
        debugPrint('[AuthService] Google auth success userId=${_user!.id}');
        await _ensureProfile(
          name: creds.displayName,
          avatar: creds.photoUrl,
        );
      }
      notifyListeners();
      return response;
    } catch (e) {
      final mapped = mapGoogleError(e);
      debugPrint(
        '[AuthService] Google sign-in error type=${mapped.type.name} code=${mapped.diagnosticCode ?? "none"}',
      );
      throw mapped;
    } finally {
      _isGoogleSignInInProgress = false;
      notifyListeners();
    }
  }

  /// Maps raw platform/Supabase errors into explicit typed failures without
  /// exposing sensitive payload fields.
  @visibleForTesting
  static GoogleAuthException mapGoogleError(Object error) {
    if (error is GoogleAuthException) {
      return error;
    }

    if (error is PlatformException) {
      final codeLower = error.code.toLowerCase();
      final msg = '${error.code} ${error.message ?? ""} ${error.details ?? ""}';
      final msgLower = msg.toLowerCase();

      if (codeLower.contains('cancel') ||
          msgLower.contains('12501') ||
          msgLower.contains('sign_in_canceled')) {
        return const GoogleAuthException(
          type: GoogleAuthFailureType.cancelled,
          userMessage: 'Connexion Google annulée.',
          diagnosticCode: 'SIGN_IN_CANCELLED',
        );
      }

      if (msgLower.contains('apiexception: 10') ||
          msgLower.contains('developer_error') ||
          RegExp(r'\b10\s*:').hasMatch(msg)) {
        return const GoogleAuthException(
          type: GoogleAuthFailureType.developerConfig,
          userMessage:
              'Configuration Google Sign-In incomplète (Code 10 : empreinte SHA-1 / client OAuth Android manquant dans Google Cloud Console).',
          diagnosticCode: 'ApiException: 10',
        );
      }

      if (codeLower.contains('network') ||
          msgLower.contains('7:') ||
          msgLower.contains('network_error')) {
        return const GoogleAuthException(
          type: GoogleAuthFailureType.networkOrSupabase,
          userMessage:
              'Erreur réseau lors de la connexion Google. Vérifiez votre connexion Internet.',
          diagnosticCode: 'NETWORK_ERROR',
        );
      }

      if (msgLower.contains('play') ||
          msgLower.contains('service_missing') ||
          msgLower.contains('service_invalid')) {
        return GoogleAuthException(
          type: GoogleAuthFailureType.playServicesUnavailable,
          userMessage:
              'Google Play Services indisponible ou obsolète sur cet appareil.',
          diagnosticCode: error.code,
        );
      }

      return GoogleAuthException(
        type: GoogleAuthFailureType.unknown,
        userMessage: 'Échec Google Sign-In (${error.code}).',
        diagnosticCode: error.code,
      );
    }

    final text = error.toString();
    final lower = text.toLowerCase();
    if (error is AuthException ||
        lower.contains('supabase') ||
        lower.contains('id token') ||
        lower.contains('socketexception') ||
        lower.contains('timeout') ||
        lower.contains('clientexception')) {
      return const GoogleAuthException(
        type: GoogleAuthFailureType.networkOrSupabase,
        userMessage:
            'Impossible de finaliser l\'authentification Google avec le serveur.',
        diagnosticCode: 'SUPABASE_OR_NETWORK',
      );
    }

    return const GoogleAuthException(
      type: GoogleAuthFailureType.unknown,
      userMessage: 'Échec de connexion Google inattendu.',
      diagnosticCode: 'UNKNOWN',
    );
  }

  // ─── Sign Out ──────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    try {
      await _googleGateway.signOut();
      await _supabaseGateway.signOut();
      _user = null;
      _resetCachedProfile();
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthService] sign-out failed: $e');
      rethrow;
    }
  }

  // ─── Profile Helpers ───────────────────────────────────────────────────────

  Future<void> _ensureProfile({
    String? name,
    String? avatar,
    String? gender,
  }) async {
    final currentUser = _user;
    if (currentUser == null) return;

    try {
      final profileData = <String, dynamic>{
        'id': currentUser.id,
        'display_name': name ?? displayName,
        'avatar_url': avatar ?? avatarUrl,
      };
      if (gender != null) {
        profileData['gender'] = gender;
      }

      await _supabaseGateway.upsertProfile(profileData);
      await _loadProfile();
    } catch (e) {
      debugPrint('[AuthService] profile upsert failed: $e');
    }
  }

  Future<void> updateDisplayName(String newName) async {
    final currentUser = _user;
    if (currentUser == null) return;

    try {
      await _supabaseGateway.updateUserDisplayName(newName);
      await _supabaseGateway.updateProfileFields(
        currentUser.id,
        {'display_name': newName},
      );
      _cachedDisplayName = newName;
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthService] updateDisplayName failed: $e');
    }
  }

  Future<void> updateGender(String newGender) async {
    final currentUser = _user;
    if (currentUser == null) return;
    if (newGender != 'male' && newGender != 'female') return;

    try {
      await _supabaseGateway.updateProfileFields(
        currentUser.id,
        {'gender': newGender},
      );
      _gender = newGender;
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthService] updateGender failed: $e');
    }
  }

  Future<void> updateAvatar(String newAvatarUrl) async {
    final currentUser = _user;
    if (currentUser == null) return;

    try {
      await _supabaseGateway.updateProfileFields(
        currentUser.id,
        {'avatar_url': newAvatarUrl},
      );
      _cachedAvatarUrl = newAvatarUrl;
      notifyListeners();
    } catch (e) {
      debugPrint('[AuthService] updateAvatar failed: $e');
    }
  }

  // ─── Cleanup ───────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

// lib/features/reactions/domain/quick_message_models.dart

/// Allowlisted quick table-talk phrases for Tunisian Chkobba gameplay.
enum QuickPhraseId {
  saha,
  yaatikSaha,
  hayyaLina,
  yallaBina,
  maallem,
  yaHasra;

  static QuickPhraseId? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Catalog of authentic Tunisian Derja (`aeb`), French (`fr`), and English (`en`)
/// short gameplay phrases rendered in seat-originated speech bubbles.
class QuickPhraseCatalog {
  QuickPhraseCatalog._();

  static const List<QuickPhraseId> all = QuickPhraseId.values;

  static const Map<QuickPhraseId, String> _aebTexts = {
    QuickPhraseId.saha: 'صحّة!',
    QuickPhraseId.yaatikSaha: 'يعطيك الصحّة!',
    QuickPhraseId.hayyaLina: 'الحيّة لينا!',
    QuickPhraseId.yallaBina: 'يلاّ بينا!',
    QuickPhraseId.maallem: 'معلّم!',
    QuickPhraseId.yaHasra: 'يا حسرة!',
  };

  static const Map<QuickPhraseId, String> _frTexts = {
    QuickPhraseId.saha: 'Bien joué !',
    QuickPhraseId.yaatikSaha: 'Bravo !',
    QuickPhraseId.hayyaLina: 'El Hayya est à nous !',
    QuickPhraseId.yallaBina: 'À toi !',
    QuickPhraseId.maallem: 'Quel coup !',
    QuickPhraseId.yaHasra: 'Bonne partie !',
  };

  static const Map<QuickPhraseId, String> _enTexts = {
    QuickPhraseId.saha: 'Nice move!',
    QuickPhraseId.yaatikSaha: 'Bravo!',
    QuickPhraseId.hayyaLina: 'El Hayya is ours!',
    QuickPhraseId.yallaBina: "Let's go!",
    QuickPhraseId.maallem: 'Master move!',
    QuickPhraseId.yaHasra: 'Good game!',
  };

  static final RegExp _arabicScriptRegex =
      RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]');

  static String normalizeLanguage(String? code) {
    final c = (code ?? '').trim().toLowerCase();
    if (c == 'aeb' || c == 'ar' || c.startsWith('aeb_') || c.startsWith('ar_')) {
      return 'aeb';
    }
    if (c == 'fr' || c.startsWith('fr_')) {
      return 'fr';
    }
    return 'en';
  }

  static String textFor(QuickPhraseId id, String? languageCode) {
    return switch (normalizeLanguage(languageCode)) {
      'aeb' => _aebTexts[id]!,
      'fr' => _frTexts[id]!,
      _ => _enTexts[id]!,
    };
  }

  static bool isAllowedPhraseId(String? raw) =>
      QuickPhraseId.tryParse(raw) != null;

  /// Returns true when [text] contains Arabic script characters requiring RTL.
  static bool isRtlText(String text) => _arabicScriptRegex.hasMatch(text);
}

/// Active seat-originated quick speech bubble currently visible on the board.
class ActiveQuickMessageEvent {
  final String eventKey;
  final String senderId;
  final String senderName;
  final QuickPhraseId phraseId;
  final String languageCode;
  final String displayText;
  final bool isRtl;
  final DateTime expiresAt;
  final bool byAI;

  const ActiveQuickMessageEvent({
    required this.eventKey,
    required this.senderId,
    required this.senderName,
    required this.phraseId,
    required this.languageCode,
    required this.displayText,
    required this.isRtl,
    required this.expiresAt,
    this.byAI = false,
  });
}

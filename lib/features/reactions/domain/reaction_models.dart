/// Supported animated card-mascot characters.
enum MascotCharacter {
  king,
  queen;

  static MascotCharacter fromId(String? value, {String? genderFallback}) {
    if (value == 'queen') return MascotCharacter.queen;
    if (value == 'king') return MascotCharacter.king;
    if (genderFallback == 'female') return MascotCharacter.queen;
    return MascotCharacter.king;
  }

  /// Deterministic companion mascot (King <-> Queen) used to assign consistent
  /// opponent voices and mascots without random speaker switching.
  MascotCharacter get opposite =>
      this == MascotCharacter.king ? MascotCharacter.queen : MascotCharacter.king;
}

/// Media container backing a mascot reaction asset.
enum ReactionMediaType {
  webp,
  video,
}

/// Strict allowlisted reaction identifiers.
enum ReactionId {
  laughing,
  crying,
  angry,
  celebration,
  surprise,
  thinking,
  respect,
  applause,
  disappointed;

  static ReactionId? tryParse(String? raw) {
    if (raw == null) return null;
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Asset descriptor for a single animated reaction belonging to one mascot.
class ReactionAsset {
  final MascotCharacter character;
  final ReactionId reactionId;
  final String assetPath;
  final ReactionMediaType mediaType;
  final double aspectRatio;
  final int frameCount;
  final int durationMs;
  final String semanticFallbackEmoji;

  const ReactionAsset({
    required this.character,
    required this.reactionId,
    required this.assetPath,
    this.mediaType = ReactionMediaType.webp,
    this.aspectRatio = 1.0,
    this.frameCount = 24,
    this.durationMs = 2400,
    required this.semanticFallbackEmoji,
  });

  bool get isVideo => mediaType == ReactionMediaType.video;
}

/// Definition of one reaction option across King and Queen mascot variants.
class ReactionDefinition {
  final ReactionId id;
  final String semanticEmoji;
  final ReactionAsset kingAsset;
  final ReactionAsset queenAsset;
  final int cooldownMs;

  const ReactionDefinition({
    required this.id,
    required this.semanticEmoji,
    required this.kingAsset,
    required this.queenAsset,
    this.cooldownMs = 3500,
  });

  ReactionAsset assetFor(MascotCharacter character) =>
      character == MascotCharacter.queen ? queenAsset : kingAsset;
}

/// Central allowlist catalog of all supported mascot animated reactions.
///
/// King uses the three high-definition 16:9 `.mp4` video reactions (`laughing`,
/// `crying`, `angry`), while Queen retains her six independent animated `.webp`
/// reactions until Queen videos are explicitly commissioned in a future milestone.
class ReactionCatalog {
  ReactionCatalog._();

  static const int totalExpectedAssets = 9;
  static const int expectedKingVideoAssets = 3;
  static const int expectedQueenWebpAssets = 6;

  // ── King MP4 Video Reaction Assets (1280x720, 24 fps, exact ffprobe durations) ──
  static const ReactionAsset kingLaughingAsset = ReactionAsset(
    character: MascotCharacter.king,
    reactionId: ReactionId.laughing,
    assetPath: 'assets/animations/reactions/king/King_Laughing.mp4',
    mediaType: ReactionMediaType.video,
    aspectRatio: 16 / 9,
    frameCount: 240,
    durationMs: 10000,
    semanticFallbackEmoji: '😂',
  );

  static const ReactionAsset kingCryingAsset = ReactionAsset(
    character: MascotCharacter.king,
    reactionId: ReactionId.crying,
    assetPath: 'assets/animations/reactions/king/King_Crying.mp4',
    mediaType: ReactionMediaType.video,
    aspectRatio: 16 / 9,
    frameCount: 237,
    durationMs: 9875,
    semanticFallbackEmoji: '😭',
  );

  static const ReactionAsset kingAngryAsset = ReactionAsset(
    character: MascotCharacter.king,
    reactionId: ReactionId.angry,
    assetPath: 'assets/animations/reactions/king/King_Angry.mp4',
    mediaType: ReactionMediaType.video,
    aspectRatio: 16 / 9,
    frameCount: 243,
    durationMs: 10125,
    semanticFallbackEmoji: '😡',
  );

  // ── Queen Animated WebP Reaction Assets (preserved independently) ─────────
  static const ReactionAsset queenCelebrationAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.celebration,
    assetPath: 'assets/animations/reactions/queen/celebration.webp',
    semanticFallbackEmoji: '🎉',
  );

  static const ReactionAsset queenSurpriseAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.surprise,
    assetPath: 'assets/animations/reactions/queen/surprise.webp',
    semanticFallbackEmoji: '😮',
  );

  static const ReactionAsset queenThinkingAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.thinking,
    assetPath: 'assets/animations/reactions/queen/thinking.webp',
    semanticFallbackEmoji: '🤔',
  );

  static const ReactionAsset queenRespectAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.respect,
    assetPath: 'assets/animations/reactions/queen/respect.webp',
    semanticFallbackEmoji: '🫡',
  );

  static const ReactionAsset queenApplauseAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.applause,
    assetPath: 'assets/animations/reactions/queen/applause.webp',
    semanticFallbackEmoji: '👏',
  );

  static const ReactionAsset queenDisappointedAsset = ReactionAsset(
    character: MascotCharacter.queen,
    reactionId: ReactionId.disappointed,
    assetPath: 'assets/animations/reactions/queen/disappointed.webp',
    semanticFallbackEmoji: '😞',
  );

  /// The 3 selectable video reactions for King.
  static const List<ReactionDefinition> kingDefinitions = [
    ReactionDefinition(
      id: ReactionId.laughing,
      semanticEmoji: '😂',
      kingAsset: kingLaughingAsset,
      queenAsset: queenCelebrationAsset,
    ),
    ReactionDefinition(
      id: ReactionId.crying,
      semanticEmoji: '😭',
      kingAsset: kingCryingAsset,
      queenAsset: queenDisappointedAsset,
    ),
    ReactionDefinition(
      id: ReactionId.angry,
      semanticEmoji: '😡',
      kingAsset: kingAngryAsset,
      queenAsset: queenSurpriseAsset,
    ),
  ];

  /// The 6 selectable animated WebP reactions for Queen (independent of King videos).
  static const List<ReactionDefinition> queenDefinitions = [
    ReactionDefinition(
      id: ReactionId.celebration,
      semanticEmoji: '🎉',
      kingAsset: kingLaughingAsset,
      queenAsset: queenCelebrationAsset,
    ),
    ReactionDefinition(
      id: ReactionId.surprise,
      semanticEmoji: '😮',
      kingAsset: kingAngryAsset,
      queenAsset: queenSurpriseAsset,
    ),
    ReactionDefinition(
      id: ReactionId.thinking,
      semanticEmoji: '🤔',
      kingAsset: kingCryingAsset,
      queenAsset: queenThinkingAsset,
    ),
    ReactionDefinition(
      id: ReactionId.respect,
      semanticEmoji: '🫡',
      kingAsset: kingLaughingAsset,
      queenAsset: queenRespectAsset,
    ),
    ReactionDefinition(
      id: ReactionId.applause,
      semanticEmoji: '👏',
      kingAsset: kingLaughingAsset,
      queenAsset: queenApplauseAsset,
    ),
    ReactionDefinition(
      id: ReactionId.disappointed,
      semanticEmoji: '😞',
      kingAsset: kingCryingAsset,
      queenAsset: queenDisappointedAsset,
    ),
  ];

  /// Full allowlist of all supported reaction definitions across both characters.
  static const List<ReactionDefinition> definitions = [
    ...kingDefinitions,
    ...queenDefinitions,
  ];

  /// Returns the reaction definitions exposed in the UI picker for [character].
  static List<ReactionDefinition> definitionsFor(MascotCharacter character) =>
      character == MascotCharacter.king ? kingDefinitions : queenDefinitions;

  /// Resolves the safe, existing on-disk asset for ([id], [character]).
  static ReactionAsset assetFor(ReactionId id, MascotCharacter character) =>
      byId(id).assetFor(character);

  static bool isAllowedReactionId(String? rawId) =>
      ReactionId.tryParse(rawId) != null;

  static ReactionDefinition byId(ReactionId id) =>
      definitions.firstWhere((d) => d.id == id);

  static List<String> get kingVideoAssetPaths => const [
        'assets/animations/reactions/king/King_Laughing.mp4',
        'assets/animations/reactions/king/King_Crying.mp4',
        'assets/animations/reactions/king/King_Angry.mp4',
      ];

  static List<String> get queenWebpAssetPaths => const [
        'assets/animations/reactions/queen/celebration.webp',
        'assets/animations/reactions/queen/surprise.webp',
        'assets/animations/reactions/queen/thinking.webp',
        'assets/animations/reactions/queen/respect.webp',
        'assets/animations/reactions/queen/applause.webp',
        'assets/animations/reactions/queen/disappointed.webp',
      ];

  static List<String> get allAssetPaths => [
        ...kingVideoAssetPaths,
        ...queenWebpAssetPaths,
      ];
}

/// Active displayable reaction triggered by a player or AI opponent.
class ActiveReactionEvent {
  final String eventKey;
  final String senderId;
  final String senderName;
  final ReactionId reactionId;
  final MascotCharacter character;
  final DateTime expiresAt;
  final bool byAI;

  const ActiveReactionEvent({
    required this.eventKey,
    required this.senderId,
    required this.senderName,
    required this.reactionId,
    required this.character,
    required this.expiresAt,
    this.byAI = false,
  });

  ReactionAsset get asset => ReactionCatalog.assetFor(reactionId, character);
}

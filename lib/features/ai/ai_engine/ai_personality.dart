/// Optional AI personality profiles affecting presentation, reactions, and
/// micro-style preferences without ever producing illegal or blunder moves.
enum AiPersonality {
  calm,
  competitive,
  confident,
  playful,
  respectful;

  static AiPersonality fromId(String? id) {
    for (final value in values) {
      if (value.name == id) return value;
    }
    return AiPersonality.respectful;
  }

  /// Controls how frequently the AI triggers contextual reactions (`0.0..1.5`).
  double get reactionFrequencyMultiplier {
    switch (this) {
      case AiPersonality.calm:
        return 0.65;
      case AiPersonality.competitive:
        return 1.15;
      case AiPersonality.confident:
        return 1.10;
      case AiPersonality.playful:
        return 1.30;
      case AiPersonality.respectful:
        return 0.90;
    }
  }

  /// Tiny tie-breaker nudge (never exceeds +/-0.015 so tactical optimality is preserved).
  double styleTieBreakBias({
    required bool isChkobba,
    required bool isMultiCapture,
    required bool capturesDiamondOrSeven,
  }) {
    switch (this) {
      case AiPersonality.calm:
        return capturesDiamondOrSeven ? 0.008 : 0.0;
      case AiPersonality.competitive:
        return (isChkobba ? 0.015 : 0.0) + (isMultiCapture ? 0.006 : 0.0);
      case AiPersonality.confident:
        return isChkobba ? 0.014 : 0.0;
      case AiPersonality.playful:
        return isMultiCapture ? 0.010 : 0.0;
      case AiPersonality.respectful:
        return 0.0;
    }
  }
}

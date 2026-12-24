# 3D Animated Mascot Reaction System Report

## 1. Real Multi-Frame Animated Assets
Because Meshy free-tier exports blocked GLB downloads (`Please upgrade plan to download models`), 12 genuine 24-frame transparent animated WebP sequences (`192x192`, `RIFF`/`WEBP`/`VP8X`/`ANIM`/`24 ANMF` chunks, 32–64 KB each) were generated locally via `scripts/generate_3d_mascot_reactions.py` + `ffmpeg -c:v libwebp_anim` and declared in `pubspec.yaml`:
- `assets/animations/reactions/king/`: `celebration.webp`, `surprise.webp`, `thinking.webp`, `respect.webp`, `applause.webp`, `disappointed.webp`
- `assets/animations/reactions/queen/`: `celebration.webp`, `surprise.webp`, `thinking.webp`, `respect.webp`, `applause.webp`, `disappointed.webp`

No static PNGs or OS text emojis are used as primary reaction visuals.

## 2. Domain, Coordinator & UI
- **Catalog & Validation** (`lib/features/reactions/domain/reaction_models.dart`): `MascotCharacter` (`king`, `queen`), strict `ReactionId` allowlist, `ReactionCatalog.allAssetPaths`.
- **AI Contextual Policy** (`lib/features/reactions/domain/ai_reaction_policy.dart`): `AIReactionPolicy` reacts to real `TurnOutcome` events (Chkobba, El Haya, round/match completion), enforces cooldown (`>= 8s` for non-critical events), deduplicates `turnEpoch`, respects `reactionsEnabled`, and scales by `AiPersonality`.
- **Service & Rate Limits** (`lib/features/reactions/data/reaction_service.dart`): `ReactionService` precaches all 12 animated WebPs once (`precacheAll`), enforces `3500ms` sender cooldown and a 4-per-20s sliding window, filters `blockedUserIds`, and rejects arbitrary non-allowlisted strings.
- **Widgets** (`lib/features/reactions/presentation/widgets/reaction_widgets.dart`): `MascotReactionVisual`, non-blocking `ReactionOverlayBubble`, and `ReactionPickerSheet`. Honors `AppSettingsProvider.reducedMotion` and `preferredMascot`.
- Wired in both offline `GameBoardPage` and online `OnlineGamePage` (via Realtime broadcast with `self: false`).

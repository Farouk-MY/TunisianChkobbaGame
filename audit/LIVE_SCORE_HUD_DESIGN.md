# Live Score HUD & Expandable Score Sheet Design

## 1. Purpose
Provide a non-intrusive, always-readable match score capsule during gameplay that opens an authoritative breakdown on tap without blocking card drag/tap interactions or exposing hidden information.

## 2. Implementation
- File: `lib/features/game/presentation/widgets/live_score_hud.dart` (`LiveScoreHud`, `ExpandableScoreSheet`).
- Single Source of Truth: Uses `CalculateScoreUseCase().calculateProvisionalBreakdown(gameState)` (`lib/features/game/domain/usecases/calculate_score_usecase.dart`), never duplicating scoring math in UI widgets.
- Displayed Data:
  - Compact HUD: Team/player confirmed scores, active round index (`R<n>`), target score (`11` / `21` / `31`), leader highlight, and expand icon.
  - Expandable Sheet:
    - Confirmed cumulative match totals vs target score.
    - Current round provisional tallies (`Carta`, `Dinari`, `El Haya 7♦`, `Bermila 7s/6s`, `Chkobba`) clearly marked *Provisional* until round end.
    - Completed rounds history from the current match.
- Mounted in both offline `GameBoardPage` and online `OnlineGamePage` (1v1 and 2v2).

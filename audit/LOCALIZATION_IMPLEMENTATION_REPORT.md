# Localization Implementation Report — `en` / `fr` / `aeb` (RTL)

## 1. Architecture
- Configuration: `l10n.yaml` + `lib/core/localization/app_localization_config.dart` + `lib/core/localization/aeb_material_localizations.dart`.
- Custom `aeb` framework fallback delegates (`_AebMaterialLocalizationsDelegate` and `_AebCupertinoLocalizationsDelegate`) allow `Locale('aeb')` (Tunisian Derja in Arabic script) to render Material/Cupertino widgets natively with `TextDirection.rtl` without falling back to English strings for app copy.
- Directionality policy (`lib/core/localization/app_directionality.dart`): `AppDirectionalityPolicy.textDirectionFor(locale)` returns RTL for `aeb` and LTR for `en`/`fr`; `LtrProtectedText` protects friend codes, scores, emails, and IDs inside RTL layouts.
- Persistence (`lib/core/localization/locale_provider.dart`): Account-scoped (`user_<id>` + Supabase `profiles.preferred_locale` sync) and guest-isolated (`guest_local`), preventing cross-account leakage.

## 2. ARB Coverage
- `lib/l10n/app_en.arb`, `lib/l10n/app_fr.arb`, and `lib/l10n/app_aeb.arb` each define **296 keys** covering auth, home, settings, profile, statistics, history, leaderboard, rules, tutorial, game setup, offline/online gameplay, `LiveScoreHud`, 3D mascot reactions, wallet coins, friends, notifications, and ephemeral chat.
- Verified with `C:\flutter\bin\flutter.bat gen-l10n` (exit code 0) and pure-Dart ARB key/placeholder parity checks.

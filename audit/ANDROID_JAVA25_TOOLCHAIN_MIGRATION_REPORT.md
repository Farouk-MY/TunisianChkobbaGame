# Android Toolchain Migration Report — Java 25 / Gradle 9 / AGP 9

**Status:** **Toolchain Upgraded & Debug APK Built / Installed / Launched on `25080RABDG` (`obof5hbqu8lrso5l`); Pending Host `flutter test` Outside Sandbox Proxy & Interactive AI Gameplay Verification on Device**  
**Date:** 2026-12-05  
**Repository:** `chkobba_tn` (`c:\Users\MSI\Desktop\DEV\TunisianChkobbaGame`)

---

## 1. Original Toolchain Versions

| Component | Original Baseline |
|---|---|
| Flutter SDK (pre-owner update) | `3.44.8` (`channel stable`, `C:\flutter`) |
| Dart SDK (pre-owner update) | `3.12.2` |
| System Java (`JAVA_HOME`) | Oracle JDK `25.0.5.1` (`C:\Program Files\Java\jdk-25.0.5.1`) |
| Android Studio Bundled JBR | OpenJDK `25.0.4` (`C:\Program Files\Android\Android Studio\jbr`) |
| Gradle Wrapper | `8.14` (`gradle-8.14-all.zip`) |
| Android Gradle Plugin (AGP) | `8.11.1` |
| Kotlin Gradle Plugin (KGP) | `2.2.20` (`id("org.jetbrains.kotlin.android")`, applied as `kotlin-android` in `:app`) |
| Android Migration Flags | `android.builtInKotlin=false`, `android.newDsl=false` |

## 2. Target Toolchain Versions

| Component | Target | Final Status |
|---|---|---|
| Flutter SDK | `3.50.1` Stable | **Verified** at `C:\flutter\bin\flutter.bat` |
| Dart SDK | `3.14.0` | **Verified** |
| Java JDK | `25.0.5.1` (`C:\Program Files\Java\jdk-25.0.5.1`) | **Configured & Verified** (`gradlew.bat --version` & `assembleDebug`) |
| Gradle Wrapper | `9.5.0` | **Migrated & Verified** |
| Android Gradle Plugin | `9.3.1` | **Migrated & Verified** |
| Kotlin Gradle Plugin | `2.4.20` | **Migrated & Verified** (kept external due to unmigrated plugins) |
| Android SDK Config | Preserve `flutter.compileSdkVersion`, `minSdk`, `targetSdk` | **Preserved** |

## 3. Flutter SDK Path Used

- **Executable:** `C:\flutter\bin\flutter.bat`
- **Version:** `Flutter 3.50.1 • channel stable` (`revision ae9b586f34`, `Tools • Dart 3.14.0 • DevTools 2.61.0`)
- After upgrading Gradle/AGP/Kotlin, `C:\flutter\bin\flutter.bat analyze --suggestions` reported:
  `[√] Java/Gradle/KGP/Android Gradle Plugin: compatible java/gradle/agp/kgp`

## 4. Actual Java Version Used by Gradle

- Applied `flutter config --jdk-dir="C:\Program Files\Java\jdk-25.0.5.1"` (persisted in `C:\Users\MSI\AppData\Roaming\.flutter_settings`).
- Resolving `flutter`'s JDK to `C:\Program Files\Java\jdk-25.0.5.1` eliminated the previous split where Flutter picked Android Studio's JBR (`25.0.4`) while direct CLI runs picked `JAVA_HOME` (`25.0.5.1`).
- Verified directly via `.\android\gradlew.bat -p android --version`:
  - `Launcher JVM:  25.0.5.1 (Oracle Corporation 25.0.5.1+4-LTS-20)`
  - `Daemon JVM:    C:\Program Files\Java\jdk-25.0.5.1 (no Daemon JVM specified, using current Java home)`

## 5. Original AGP, Gradle, and App Configuration

Snapshot saved prior to edits in `C:\Users\MSI\.gemini\antigravity\brain\37e2809e-a704-4e0d-9db0-355e6d79d2f0\scratch\android_backup\`:
- `gradle-wrapper.properties`: `distributionUrl=https\://services.gradle.org/distributions/gradle-8.14-all.zip`
- `settings.gradle.kts`: `com.android.application` `8.11.1`, `org.jetbrains.kotlin.android` `2.2.20`
- `app/build.gradle.kts`: applied `id("kotlin-android")` and legacy `kotlinOptions { jvmTarget = JavaVersion.VERSION_17.toString() }`
- `gradle.properties`: `android.builtInKotlin=false`, `android.newDsl=false`

## 6. Final AGP, Gradle, and Kotlin Versions

- **Gradle Wrapper:** `9.5.0` ([gradle-wrapper.properties](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/gradle/wrapper/gradle-wrapper.properties)) — `distributionUrl=https\://services.gradle.org/distributions/gradle-9.5.0-all.zip`
- **Android Gradle Plugin:** `9.3.1` ([settings.gradle.kts](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/settings.gradle.kts))
- **Kotlin Gradle Plugin:** `2.4.20` ([settings.gradle.kts](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/settings.gradle.kts))
- **App Module Kotlin DSL:** Removed deprecated `id("kotlin-android")` from `plugins {}` and migrated `kotlinOptions {}` to top-level `kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }` in [app/build.gradle.kts](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/app/build.gradle.kts), matching Flutter `3.50.1` template (`android-kotlin.tmpl`). Preserved `applicationId`, `namespace` (`com.example.chkobba_tn`), `compileSdk`, `ndkVersion`, `minSdk`, `targetSdk`, `versionCode`, `versionName`, and signing configuration.

## 7. Built-in Kotlin and New DSL Migration Decisions

- **Decision:** Kept `android.builtInKotlin=false` and `android.newDsl=false` in [gradle.properties](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/gradle.properties) (aligned with Flutter `3.50.1`'s own `android.tmpl/gradle.properties.tmpl`).
- **Evidence Observed Live During Gradle Evaluation & Build:**
  - `FlutterPlugin.kt` in Flutter `3.50.1` still references legacy variant APIs when `android.newDsl=false` and automatically applies `kotlin-android` for `:app` when `android.builtInKotlin=false` and `app/build.gradle.kts` omits explicit `id("kotlin-android")`.
  - Gradle evaluation emitted:
    `WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): audioplayers_android, share_plus, shared_preferences_android`
  - Those three installed plugins explicitly apply `kotlin-android` and `kotlinOptions` in their own Groovy build scripts, so enabling `android.builtInKotlin=true` or `android.newDsl=true` without upgrading plugins would fail or violate AGP 9 constraints. Keeping the opt-out flags with KGP `2.4.20` avoids conflicting plugins and matches Flutter's supported configuration without running `flutter pub upgrade`.

## 8. Files Changed

- [gradle-wrapper.properties](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/gradle/wrapper/gradle-wrapper.properties) — upgraded Gradle wrapper to `9.5.0`.
- [settings.gradle.kts](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/settings.gradle.kts) — upgraded AGP to `9.3.1` and KGP to `2.4.20`.
- [app/build.gradle.kts](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/android/app/build.gradle.kts) — removed `id("kotlin-android")` and updated to `kotlin { compilerOptions { jvmTarget = JvmTarget.JVM_17 } }`.
- [game_provider.dart](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/lib/features/game/presentation/providers/game_provider.dart) — added concise `[AI]` `debugPrint` session & move diagnostics via `_logAiSessionInitialized()` so on-device `logcat` clearly reports `isModelLoaded`, `aiActiveBackend`, `decisionMs`, and played cards.
- [ANDROID_JAVA25_TOOLCHAIN_MIGRATION_REPORT.md](file:///c:/Users/MSI/Desktop/DEV/TunisianChkobbaGame/audit/ANDROID_JAVA25_TOOLCHAIN_MIGRATION_REPORT.md) — updated migration report.
- Preserved all Phase 02A domain files, AI model/training files (`assets/models/chkobba_ai_v1.tflite`, `ai_training/`), `pubspec.yaml`, `pubspec.lock`, and Phase 02C+ roadmap status untouched.

## 9. Native Plugin Compatibility Findings

| Plugin | Version | AGP 9.3.1 / Gradle 9.5.0 Result | Notes |
|---|---:|---|---|
| `flutter_litert` | `4.3.0` | **Built cleanly** | Compiled Kotlin/Java/CMake & downloaded `litert:2.3.2` + `litert-gpu:2.3.2`; verified `libLiteRt.so`, `libLiteRtClGlAccelerator.so`, `libflutter_litert_runtime.so` inside `app-debug.apk`. |
| `audioplayers_android` | `5.2.1` | **Built cleanly** | Uses `kotlin-android` + `kotlinOptions`; requires `android.builtInKotlin=false` & `android.newDsl=false`. |
| `share_plus` | `10.1.4` | **Built cleanly** | Uses `kotlin-android` + `kotlinOptions`; requires `android.builtInKotlin=false` & `android.newDsl=false`. |
| `shared_preferences_android` | `2.4.18` | **Built cleanly** | Uses `kotlin-android` + `kotlinOptions`; requires `android.builtInKotlin=false` & `android.newDsl=false`. |
| `app_links` | `6.4.1` | **Built cleanly** | Emits AGP `libraryVariants` obsolescence warning under `newDsl=false` (`AGP 10` advisory only). |
| `google_sign_in_android` | `6.2.1` | **Built cleanly** | Java-only. |
| `path_provider_android` | `2.2.22` | **Built cleanly** | Java-only. |
| `url_launcher_android` | `6.3.28` | **Built cleanly** | Java-only. |

## 10. Android SDK Requirements Still Pending

`flutter doctor -v` on `C:\Users\MSI\AppData\Local\Android\Sdk` still reports:
- `cmdline-tools component is missing.`
- `Android license status unknown.`

**Owner manual machine action:** Install **Android SDK Command-line Tools (latest)** via Android Studio (*Tools → SDK Manager → SDK Tools*), then run `flutter doctor --android-licenses` and accept any licenses.

## 11. Exact Commands Executed

| Command | Exit Code | Observed Result |
|---|---:|---|
| `flutter config --jdk-dir="C:\Program Files\Java\jdk-25.0.5.1"` | `0` | Configured Flutter JDK cleanly |
| `C:\flutter\bin\flutter.bat --version` | `0` | `Flutter 3.50.1 • channel stable` / `Dart 3.14.0` |
| `C:\flutter\bin\flutter.bat analyze --suggestions` | `0` | `[√] Java/Gradle/KGP/Android Gradle Plugin: compatible java/gradle/agp/kgp` |
| `.\android\gradlew.bat -p android --version` | `0` | `Gradle 9.5.0`, `Launcher JVM: 25.0.5.1` |
| `.\android\gradlew.bat -p android help` | `0` | `BUILD SUCCESSFUL in 13s` |
| `C:\flutter\bin\flutter.bat pub get --offline` | `0` | `Got dependencies!` (`63 packages have newer versions incompatible with dependency constraints`, preserved without upgrade) |
| `C:\flutter\bin\flutter.bat build apk --debug --no-pub` (full) | `0` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` (`527,0s`) |
| `C:\flutter\bin\flutter.bat build apk --debug --no-pub` (post `[AI]` log edit) | `0` | `√ Built build\app\outputs\flutter-apk\app-debug.apk` (`26,3s`) |
| `C:\flutter\bin\flutter.bat analyze --no-pub lib/features/game/domain/ test/features/game/domain/ lib/features/ai/ test/features/ai/ lib/features/game/presentation/providers/game_provider.dart lib/main.dart` | `0` | `Analyzing 6 items... 1 issue found` (`info` on `lib/main.dart:1:1`: `'package:flutter/material.dart' is deprecated... after v3.47.0-0.0.pre`; `0` errors; `0` issues in domain/AI/`game_provider.dart`) |
| `ai_training\.venv\Scripts\python.exe -m pytest ai_training\tests -v` | `0` | `7 passed in 0.25s` |
| `C:\flutter\bin\flutter.bat test --no-pub test/features/game/domain/ test/features/ai/` | `1` | Blocked before suite load by sandbox `HTTP_PROXY` loopback `127.0.0.1` HTTP `403` (`WebSocketException`) |
| `adb -s obof5hbqu8lrso5l install -r build\app\outputs\flutter-apk\app-debug.apk` | `0` | `Performing Streamed Install` → `Success` |
| `adb -s obof5hbqu8lrso5l shell am start -W -n com.example.chkobba_tn/.MainActivity` | `0` | `LaunchState: COLD`, `Status: ok`, `TotalTime: 3501–3783 ms`, live `pid 23519` running |

## 12. Test Results

- **Python AI/Rules/TFLite Golden Suite:** **`7 passed in 0.25s`** (`ai_training\.venv\Scripts\python.exe -m pytest ai_training\tests -v`).
- **Dart Domain & AI Suite (`44+` tests):** **Not executed in sandbox** (`flutter_tester` blocked before suite loading by `WebSocketException: Connection to 'http://127.0.0.1:...' was not upgraded to websocket, HTTP status code: 403` caused by sandbox `HTTP_PROXY`). Must be run in a local terminal without proxy interference on `127.0.0.1`.

## 13. APK Build Result

- **Passed:** `build\app\outputs\flutter-apk\app-debug.apk` built cleanly under **Java `25.0.5.1` + Flutter `3.50.1` + Gradle `9.5.0` + AGP `9.3.1` + KGP `2.4.20`**.
- **Verified Packaged Native Assets:**
  - `lib/arm64-v8a/libLiteRt.so` (`5,629,696` bytes)
  - `lib/arm64-v8a/libLiteRtClGlAccelerator.so` (`3,253,024` bytes)
  - `lib/arm64-v8a/libflutter_litert_runtime.so` (`6,792` bytes)
  - `lib/armeabi-v7a/libLiteRt.so`, `lib/x86_64/libLiteRt.so`
  - `assets/flutter_assets/assets/models/chkobba_ai_v1.tflite` (`51,256` bytes)

## 14. Physical Device Runtime Result (`25080RABDG` / `obof5hbqu8lrso5l`)

- **Verified Complete:**
  - APK streamed install succeeded (`Success`).
  - Cold app launch succeeded (`com.example.chkobba_tn/.MainActivity`, `pid 23519` stayed alive with zero crash).
  - Verified `logcat` startup logs: Impeller Vulkan backend initialized, Supabase initialized, `[Audio] Ready ✓`, `[Audio] Music → audio/background_music2.mp3 ✓`, and guest login screen rendered cleanly (`2772x1280`).
- **Pending Interactive Device Gameplay Check:**
  - Automated `adb shell input tap` could not advance past the login screen because Xiaomi HyperOS denies `INJECT_EVENTS` unless *USB debugging (Security settings)* is enabled in Developer Options.
  - Because interactive matches were not driven through UI on device yet, live on-device `[AI]` backend verification (`litert_xnnpack` vs fallback on Medium/Hard and skipped NN init on Easy) remains pending owner interactive verification via:
    ```powershell
    adb -s obof5hbqu8lrso5l logcat -c
    adb -s obof5hbqu8lrso5l logcat -s flutter
    ```
    Then tap *Continuer en tant qu'invité* on the phone and play quick games on Easy, Medium, and Hard (including airplane mode / offline test).

## 15. Unresolved Warnings & Known Risks

- **Sandbox `HTTP_PROXY` / TLS:** `flutter pub get` (online) and `flutter test` (`127.0.0.1` loopback VM Service) remain blocked inside this sandboxed session (`HTTP 403` / `CERTIFICATE_VERIFY_FAILED`); run `flutter pub get` and `flutter test --no-pub test/features/game/domain/ test/features/ai/` in an unrestricted local shell to verify all Dart/LiteRT tests cleanly.
- **AGP 10 Future Deprecation Advisories:** `android.builtInKotlin=false`, `android.newDsl=false`, and `libraryVariants` (`app_links`) warn they will be removed in AGP 10.0; removing them later requires upgrading `audioplayers_android`, `share_plus`, `shared_preferences_android`, and `app_links` to AGP 9 native versions.
- **`lib/main.dart:1:1` Flutter `3.50.1` Info:** `package:flutter/material.dart` is flagged as deprecated in Flutter `3.47+` in favor of `package:material_ui/material_ui.dart` (`info` severity only, `0` errors).
- **Phase 02B Status:** Kept **Implementation Complete — Pending Runtime & Physical Verification Outside Sandbox** per policy until both `flutter test` and interactive on-device `[AI]` LiteRT verification complete.

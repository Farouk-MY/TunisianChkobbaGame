import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/services/profile_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/game_setup_dialog.dart';
import 'package:chkobba_tn/features/home/presentation/pages/home_page.dart';
import 'package:chkobba_tn/features/splash/presentation/pages/splash_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Nouvelle Partie setup sheet', () {
    testWidgets(
      'displays 11/21/31 scores, timer presets, no unimplemented 2v2, and returns configured GameConfig',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(640, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        GameConfig? result;
        final themeProvider = ThemeProvider();

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeProvider>.value(
            value: themeProvider,
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        result = await GameSetupDialog.show(context);
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('NOUVELLE PARTIE'), findsOneWidget);
        expect(find.text('2 VS 2'), findsNothing);
        expect(find.text('11'), findsOneWidget);
        expect(find.text('21'), findsOneWidget);
        expect(find.text('31'), findsOneWidget);
        expect(find.text('16'), findsNothing);

        expect(find.byKey(const ValueKey('timer_0')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_30')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_45')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_60')), findsOneWidget);

        // Select 31 points, 45s timer, Pro difficulty, and custom name
        await tester.enterText(find.byType(TextField), 'Amine');
        await tester.tap(find.byKey(const ValueKey('score_31')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('timer_45')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('diff_${GameConstants.aiHard}')));
        await tester.pump();

        expect(
          find.byKey(const ValueKey('diff_${GameConstants.aiExpert}')),
          findsOneWidget,
        );
        expect(
          find.textContaining('réponses adverses'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('start_game_button')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!.playerName, 'Amine');
        expect(result!.targetScore, 31);
        expect(result!.turnTimeoutSeconds, 45);
        expect(result!.aiDifficulty, GameConstants.aiHard);
        expect(result!.playerCount, 2);
        expect(result!.isTeamMode, isFalse);
      },
    );

    testWidgets(
      'adapts live between Red and White themes with zero overflow across viewports',
      (tester) async {
        final themeProvider = ThemeProvider();
        for (final size in const [
          Size(640, 360),
          Size(853, 394),
          Size(1024, 768),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            ChangeNotifierProvider<ThemeProvider>.value(
              value: themeProvider,
              child: const MaterialApp(
                home: Scaffold(body: GameSetupDialog()),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          // Switch to White theme live
          await themeProvider.toggleTheme();
          await tester.pump();
          expect(tester.takeException(), isNull);
          await themeProvider.toggleTheme();
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });

  group('HomePage responsive layout & edge-to-edge safety', () {
    testWidgets('renders without overflow or 2v2 mode on compact and wide landscape screens', (tester) async {
      final themeProvider = ThemeProvider();
      final profileService = ProfileService(
        fetchProfile: (_) async => null,
        updateProfile: (_, __) async {},
      );

      for (final size in const [Size(640, 360), Size(844, 390)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
              ChangeNotifierProvider<ProfileService>.value(value: profileService),
            ],
            child: const MaterialApp(home: ChkobaHomePage()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('Partie Rapide'), findsOneWidget);
        expect(find.text('2 vs 2'), findsNothing);
      }

      await tester.binding.setSurfaceSize(null);
    });
  });

  group('SplashPage pre-rotation & landscape overflow safety', () {
    testWidgets('renders without overflow in transient portrait (393.8x786.2) and compact landscape', (tester) async {
      final themeProvider = ThemeProvider();

      for (final size in const [Size(393.8, 786.2), Size(640, 360)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeProvider>.value(
            value: themeProvider,
            child: const MaterialApp(
              home: SplashPage(enableNavigation: false),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
      }

      await tester.binding.setSurfaceSize(null);
    });
  });
}

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nook/core/platform/voice_capture_service.dart';
import 'package:nook/core/providers/biometric_provider.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/core/providers/screenshot_blocker_provider.dart';
import 'package:nook/core/providers/voice_preference_provider.dart';
import 'package:nook/core/widgets/app_shell.dart';
import 'package:nook/data/database.dart';
import 'package:nook/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsScreen Voice Dictation & Root Navigator BottomSheet', () {
    testWidgets(
        'Voice Dictation row stacks title and status in Column without crushing width',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'voice_capture_enabled': true,
      });
      final db = createTestDatabase();
      addTearDown(db.close);
      final bio = await BiometricGate.load();
      final sb = await ScreenshotBlocker.load();
      final vp = await VoicePreference.load();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            biometricGateProvider.overrideWith((_) => bio),
            screenshotBlockerProvider.overrideWith((_) => sb),
            voicePreferenceProvider.overrideWith((_) => vp),
          ],
          child: const MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleBox = tester.getSize(find.text('Voice Dictation'));
      expect(titleBox.width, greaterThan(80));
      expect(find.text('On · uses device speech service'), findsOneWidget);
    });

    testWidgets('Offline Voice Models sheet opens above AppShell bottom nav',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = createTestDatabase();
      addTearDown(db.close);
      final bio = await BiometricGate.load();
      final sb = await ScreenshotBlocker.load();
      final vp = await VoicePreference.load();

      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, __) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      );

      final tempDir = Directory.systemTemp.createTempSync('nook_sheet_nav_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            biometricGateProvider.overrideWith((_) => bio),
            screenshotBlockerProvider.overrideWith((_) => sb),
            voicePreferenceProvider.overrideWith((_) => vp),
            offlineVoiceModelManagerProvider.overrideWithValue(
              OfflineVoiceModelManager(storageDirectory: tempDir),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Offline Voice Models'),
        100,
      );
      await tester.ensureVisible(find.text('Offline Voice Models'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline Voice Models'));
      await tester.pumpAndSettle();

      expect(find.text('Import Offline Model'), findsOneWidget);
      // Tapping Import button must not be intercepted by AppShell bottom bar.
      final buttonCenter = tester.getCenter(find.text('Import Offline Model'));
      expect(buttonCenter.dy, lessThan(800));
    });
  });
}

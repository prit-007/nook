import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/providers/theme_provider.dart';
import 'package:nook/core/providers/vault_password_provider.dart';
import 'package:nook/features/onboarding/onboarding_screen.dart';
import 'package:nook/features/settings/widgets/mihon_theme_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Onboarding swipe instruction & MihonThemeCard vibe picker', () {
    testWidgets('shows swipe instruction and uses MihonThemeCard on vibe page',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final themePref = await ThemePreference.load();
      final vaultPref = await VaultPasswordProvider.load();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            themePreferenceProvider.overrideWith((_) => themePref),
            vaultPasswordProvider.overrideWith((_) => vaultPref),
          ],
          child: const MaterialApp(
            home: OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Page 1 shows swipe guidance.
      expect(find.textContaining('Swipe left or right'), findsOneWidget);

      // Navigate to Page 3 (Pick your vibe).
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(MihonThemeCard), findsWidgets);
    });
  });
}

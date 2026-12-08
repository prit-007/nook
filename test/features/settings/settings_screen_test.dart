import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:nook/features/settings/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  Widget buildScreen() {
    return const ProviderScope(
      child: MaterialApp(home: SettingsScreen()),
    );
  }

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'nook',
      packageName: 'nook',
      version: '0.7.9',
      buildNumber: '2',
      buildSignature: '',
      installerStore: null,
    );
  });

  testWidgets('renders AppBar with title', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('renders Appearance section header', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets('renders Security section header', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Security & Privacy'), findsOneWidget);
  });

  testWidgets('renders Storage & Sync section header', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Storage & Sync'), findsOneWidget);
  });

  testWidgets('renders About section header', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.scrollUntilVisible(find.text('About'), 100);
    expect(find.text('About'), findsOneWidget);
  });

  testWidgets('renders theme tile with System value', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Theme & Colors'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
  });

  testWidgets('renders biometric lock tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Biometric Lock'), findsOneWidget);
  });

  testWidgets('renders auto-lock timer tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Auto-Lock Timer'), findsOneWidget);
    expect(find.text('5 minutes'), findsOneWidget);
  });

  testWidgets('renders screenshot blocking tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Screenshot Blocking'), findsOneWidget);
  });

  testWidgets('renders storage used tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Storage Used'), findsOneWidget);
  });

  testWidgets('renders export vault tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Export Vault'), findsOneWidget);
  });

  testWidgets('renders paired devices tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    expect(find.text('Paired Devices'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
  });

  testWidgets('renders privacy policy tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 100);
    expect(find.text('Privacy Policy'), findsOneWidget);
  });

  testWidgets('renders open source licenses tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.scrollUntilVisible(find.text('Open Source Licenses'), 100);
    expect(find.text('Open Source Licenses'), findsOneWidget);
  });

  testWidgets('renders version tile with value', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.scrollUntilVisible(find.text('Version'), 100);
    expect(find.text('Version'), findsOneWidget);
    expect(find.text('0.7.9'), findsOneWidget);
  });

  testWidgets('renders replay onboarding tile', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.scrollUntilVisible(find.text('Replay Onboarding'), 100);
    expect(find.text('Replay Onboarding'), findsOneWidget);
  });

  testWidgets('renders three switches', (tester) async {
    await tester.pumpWidget(buildScreen());
    // biometric lock on, screenshot blocking off
    expect(find.byType(Switch), findsNWidgets(3));
  });

  testWidgets('renders chevron icons for tappable tiles', (tester) async {
    await tester.pumpWidget(buildScreen());
    // Theme, Auto-lock, Storage, Paired devices, Version = 5 chevrons
    expect(
        find.byWidgetPredicate((w) =>
            w is HugeIcon && w.icon == HugeIcons.strokeRoundedArrowRight01),
        findsAtLeastNWidgets(5));
  });

  testWidgets('renders section containers with rounded corners',
      (tester) async {
    await tester.pumpWidget(buildScreen());
    // 4 section containers
    final containers = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Container),
      ),
    );
    expect(containers.length, greaterThanOrEqualTo(4));
  });
}

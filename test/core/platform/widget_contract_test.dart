import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/home_widget_service.dart';

/// The Dart side publishes widget payloads through `package:home_widget`,
/// while the native widget reads the very same shared preferences file.
///
/// Both sides therefore have to agree on the key names — a mismatch silently
/// produces an empty widget. These tests read the Kotlin contract and assert
/// the constants line up.
void main() {
  group('Home-screen widget contract', () {
    late String contract;

    setUpAll(() {
      final file = File(
        'android/app/src/main/kotlin/com/devparadise/nook/NookWidgetContract.kt',
      );
      expect(file.existsSync(), isTrue);
      contract = file.readAsStringSync();
    });

    test('every Dart widget key exists in the native contract', () {
      for (final key in const [
        HomeWidgetKeys.noteIndex,
        HomeWidgetKeys.blocksByNote,
        HomeWidgetKeys.selectedNoteId,
        HomeWidgetKeys.selectedNoteTitle,
        HomeWidgetKeys.selectedNoteType,
        HomeWidgetKeys.upcomingReminders,
        HomeWidgetKeys.vaultStats,
      ]) {
        expect(
          contract.contains('"$key"'),
          isTrue,
          reason: 'Native NookWidgetContract.kt is missing the key "$key".',
        );
      }
    });

    test('native contract reads the same shared preferences file', () {
      expect(contract.contains('"HomeWidgetPreferences"'), isTrue);
    });

    test('capture types are shared between Dart and Kotlin', () {
      for (final type in const [
        'text',
        'checklist',
        'doodle',
        'voice',
        'reminder'
      ]) {
        expect(
          contract.contains('CAPTURE_TYPE_${type.toUpperCase()}'),
          isTrue,
          reason: 'Native contract is missing the capture type "$type".',
        );
      }
    });

    test('widget provider, service and config activity are registered', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('.NookWidgetProvider'), isTrue);
      expect(manifest.contains('.NookWidgetConfigActivity'), isTrue);
      expect(manifest.contains('.NookRemindersWidgetProvider'), isTrue);
    });

    test('no widget depends on a bound RemoteViewsService', () {
      // A collection adapter needs a bound RemoteViewsService. When the
      // launcher cannot bind it, the whole widget shows "couldn't load", so
      // the widgets render their rows statically instead.
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('BIND_REMOTEVIEWS'), isFalse);
      expect(manifest.contains('.NookWidgetService'), isFalse);
      expect(manifest.contains('.NookRemindersWidgetService'), isFalse);
      for (final file in [
        'android/app/src/main/kotlin/com/devparadise/nook/NookWidgetProvider.kt',
        'android/app/src/main/kotlin/com/devparadise/nook/NookRemindersWidgetProvider.kt',
      ]) {
        expect(
          File(file).readAsStringSync().contains('RemoteViewsService'),
          isFalse,
          reason: '$file must not rely on a RemoteViewsService.',
        );
      }
    });

    test('reminder receivers are declared so alarms survive a reboot', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        manifest.contains('ScheduledNotificationBootReceiver'),
        isTrue,
      );
      expect(
        manifest.contains('android.permission.RECEIVE_BOOT_COMPLETED'),
        isTrue,
      );
    });
  });
}

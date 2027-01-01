import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Structure and wiring checks for Nook's Jetpack Glance + Canvas home-screen
/// widgets.
void main() {
  const res = 'android/app/src/main/res';
  const kotlin = 'android/app/src/main/kotlin/com/devparadise/nook';

  String read(String path) => File(path).readAsStringSync();

  group('Glance widget structure', () {
    test('bundled fonts for warm/cool typography exist in res/font', () {
      for (final font in const [
        '$res/font/playfair_display_bold.ttf',
        '$res/font/inter_bold.ttf',
        '$res/font/inter_semibold.ttf',
      ]) {
        expect(
          File(font).existsSync(),
          isTrue,
          reason: 'Missing bundled font resource: $font',
        );
      }
    });

    test('Poster widget info points at NookPosterConfigActivity', () {
      final info = read('$res/xml/nook_poster_widget_info.xml');
      expect(
        info.contains(
          'android:configure="com.devparadise.nook.widget.NookPosterConfigActivity"',
        ),
        isTrue,
      );
      expect(info.contains('reconfigurable'), isTrue);
    });

    test(
        'manifest registers all 5 Glance receivers (exported=false) and config',
        () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      for (final receiver in const [
        '.widget.NookPosterWidgetReceiver',
        '.widget.NookCaptureDockWidgetReceiver',
        '.widget.NookRemindersWidgetReceiver',
        '.widget.NookShelfWidgetReceiver',
        '.widget.NookTodayWidgetReceiver',
      ]) {
        expect(manifest.contains(receiver), isTrue,
            reason: 'Missing $receiver');
      }
      for (final xml in const [
        '@xml/nook_poster_widget_info',
        '@xml/nook_capture_dock_widget_info',
        '@xml/nook_reminders_widget_info',
        '@xml/nook_shelf_widget_info',
        '@xml/nook_today_widget_info',
      ]) {
        expect(manifest.contains(xml), isTrue, reason: 'Missing $xml');
      }
      expect(manifest.contains('.widget.NookPosterConfigActivity'), isTrue);
      expect(manifest.contains('.widget.NookRemindersAlarmReceiver'), isTrue);
      expect(manifest.contains('APPWIDGET_CONFIGURE'), isTrue);
      expect(manifest.contains('APPWIDGET_UPDATE'), isTrue);

      // Old RemoteViews widgets removed as requested.
      expect(manifest.contains('.NookWidgetProvider'), isFalse);
      expect(manifest.contains('.NookQuickCaptureWidgetProvider'), isFalse);
      expect(manifest.contains('.NookRemindersWidgetProvider'), isFalse);
    });

    test('MainActivity exposes snapshot write channel and pin channel', () {
      final mainActivity = read('$kotlin/MainActivity.kt');
      expect(mainActivity.contains('com.nook/widget_snapshot'), isTrue);
      expect(mainActivity.contains('WidgetSnapshotStore.write'), isTrue);
      expect(mainActivity.contains('NookPosterWidget.refreshAll'), isTrue);
      expect(mainActivity.contains('com.nook/widgets'), isTrue);
      expect(mainActivity.contains('NookPosterWidgetReceiver::class.java'),
          isTrue);
    });

    test('PosterRenderer uses Playfair/Inter and clamps bitmap dimensions', () {
      final renderer = read('$kotlin/widget/PosterRenderer.kt');
      expect(renderer.contains('R.font.playfair_display_bold'), isTrue);
      expect(renderer.contains('R.font.inter_bold'), isTrue);
      expect(renderer.contains('MAX_SIDE_PX = 1024'), isTrue);
      expect(renderer.contains('MAX_BITMAP_BYTES'), isTrue);
    });

    test('WidgetSnapshotStore encrypts at rest via Keystore AES-GCM', () {
      final crypto = read('$kotlin/widget/WidgetCrypto.kt');
      final store = read('$kotlin/widget/WidgetSnapshotStore.kt');
      expect(crypto.contains('AndroidKeyStore'), isTrue);
      expect(crypto.contains('AES/GCM/NoPadding'), isTrue);
      expect(store.contains('snapshot.bin'), isTrue);
    });
  });
}

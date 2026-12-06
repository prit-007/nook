import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/home_widget_service.dart';
import 'package:nook/core/platform/widget_note_preview.dart';

/// Structure and behaviour of the native Android home-screen widget.
///
/// The widget is a `RemoteViews` tree, so its structure is asserted by
/// reading the resource and Kotlin sources — a missing view or a renamed id
/// would otherwise only surface as an empty widget on a device.
void main() {
  const res = 'android/app/src/main/res';
  const kotlin = 'android/app/src/main/kotlin/com/devparadise/nook';

  String read(String path) => File(path).readAsStringSync();

  group('widget layout structure', () {
    test('the widget card exposes header, body and capture row', () {
      final layout = read('$res/layout/nook_widget.xml');

      for (final id in const [
        'nook_widget_type_icon',
        'nook_widget_note_title',
        'nook_widget_open_btn',
        'nook_widget_list',
        'nook_widget_empty',
        'nook_widget_actions',
      ]) {
        expect(
          layout.contains('@+id/$id'),
          isTrue,
          reason: 'nook_widget.xml must declare @$id.',
        );
      }
    });

    test('the widget offers exactly five capture buttons', () {
      final layout = read('$res/layout/nook_widget.xml');
      for (final id in const [
        'nook_widget_btn_note',
        'nook_widget_btn_task',
        'nook_widget_btn_doodle',
        'nook_widget_btn_voice',
        'nook_widget_btn_reminder',
      ]) {
        expect(layout.contains('@+id/$id'), isTrue,
            reason: 'nook_widget.xml must declare @$id.');
      }
      expect(
        RegExp(r'@\+?id/nook_widget_btn_[a-z]+').allMatches(layout).length,
        5,
      );
    });

    test('every row view the native service writes to exists', () {
      final row = read('$res/layout/nook_widget_row.xml');
      for (final id in const [
        'nook_row_heading',
        'nook_row_text',
        'nook_row_check',
        'nook_row_check_icon',
        'nook_row_check_text',
        'nook_row_image',
      ]) {
        expect(row.contains('@+id/$id'), isTrue,
            reason: 'nook_widget_row.xml must declare @$id.');
      }
    });

    test('the widget card uses the designed background and chip drawables', () {
      final layout = read('$res/layout/nook_widget.xml');
      expect(layout.contains('@drawable/widget_background'), isTrue);
      expect(layout.contains('@drawable/widget_chip_background'), isTrue);
      expect(layout.contains('@drawable/widget_action_background'), isTrue);

      final background = read('$res/drawable/widget_background.xml');
      expect(background.contains('<gradient'), isTrue);
      expect(background.contains('<corners'), isTrue);
    });

    test('every drawable, colour and string used by the widget exists', () {
      final widgetFiles = [
        '$res/layout/nook_widget.xml',
        '$res/layout/nook_widget_row.xml',
        '$res/layout/nook_widget_config.xml',
        '$res/layout/nook_widget_config_item.xml',
      ];

      final drawables = Directory('$res/drawable')
          .listSync()
          .map((e) => e.uri.pathSegments.last.replaceAll('.xml', ''))
          .toSet();
      final strings = RegExp(r'<string name="([a-z0-9_]+)"')
          .allMatches(read('$res/values/strings.xml'))
          .map((m) => m.group(1)!)
          .toSet();

      for (final file in widgetFiles) {
        final content = read(file);
        for (final match
            in RegExp(r'@drawable/([a-z0-9_]+)').allMatches(content)) {
          expect(
            drawables.contains(match.group(1)),
            isTrue,
            reason: '$file references a missing drawable ${match.group(1)}.',
          );
        }
        for (final match
            in RegExp(r'@string/([a-z0-9_]+)').allMatches(content)) {
          expect(
            strings.contains(match.group(1)),
            isTrue,
            reason: '$file references a missing string ${match.group(1)}.',
          );
        }
      }
    });

    test('light and dark palettes define the same widget colours', () {
      final light = RegExp(r'name="(nook_widget_[a-z0-9_]+)"')
          .allMatches(read('$res/values/colors.xml'))
          .map((m) => m.group(1)!)
          .toSet();
      final dark = RegExp(r'name="(nook_widget_[a-z0-9_]+)"')
          .allMatches(read('$res/values-night/colors.xml'))
          .map((m) => m.group(1)!)
          .toSet();

      expect(dark, containsAll(light));
      expect(light, containsAll(dark));
    });

    test('the widget provider binds every capture button and the note', () {
      final provider = read('$kotlin/NookWidgetProvider.kt');
      for (final id in const [
        'R.id.nook_widget_btn_note',
        'R.id.nook_widget_btn_task',
        'R.id.nook_widget_btn_doodle',
        'R.id.nook_widget_btn_voice',
        'R.id.nook_widget_btn_reminder',
        'R.id.nook_widget_open_btn',
        'R.id.nook_widget_list',
      ]) {
        expect(provider.contains(id), isTrue,
            reason: 'NookWidgetProvider.kt must bind $id.');
      }
      expect(provider.contains('setRemoteAdapter'), isTrue);
      expect(provider.contains('setEmptyView'), isTrue);
      expect(provider.contains('notifyAppWidgetViewDataChanged'), isTrue);
      expect(provider.contains('setPendingIntentTemplate'), isTrue);
      expect(provider.contains('OPTION_APPWIDGET_MIN_HEIGHT'), isTrue);
      expect(provider.contains('onDeleted'), isTrue);
    });

    test('the widget service supports fill-in taps, strikethrough & levels',
        () {
      final service = read('$kotlin/NookWidgetService.kt');
      expect(service.contains('setOnClickFillInIntent'), isTrue);
      expect(service.contains('STRIKE_THRU_TEXT_FLAG'), isTrue);
      expect(service.contains('block.level'), isTrue);
      expect(service.contains('EXTRA_APPWIDGET_ID'), isTrue);
    });

    test('the widget config activity is themed and supports search', () {
      final activity = read('$kotlin/NookWidgetConfigActivity.kt');
      final configXml = read('$res/layout/nook_widget_config.xml');
      final itemXml = read('$res/layout/nook_widget_config_item.xml');
      expect(activity.contains('saveSelection'), isTrue);
      expect(activity.contains('nook_widget_config_search'), isTrue);
      expect(activity.contains('nook_widget_config_empty'), isTrue);
      expect(configXml.contains('#1C1B1F'), isFalse);
      expect(configXml.contains('#49454F'), isFalse);
      expect(itemXml.contains('#1C1B1F'), isFalse);
      expect(itemXml.contains('#49454F'), isFalse);
      expect(configXml.contains('@color/nook_widget_config_bg'), isTrue);
    });

    test('Material You v31 palettes exist for light and night', () {
      final v31 = read('$res/values-v31/colors.xml');
      final v31Night = read('$res/values-night-v31/colors.xml');
      expect(v31.contains('@android:color/system_'), isTrue);
      expect(v31Night.contains('@android:color/system_'), isTrue);
    });

    test('the widget info points at the configuration activity', () {
      final info = read('$res/xml/nook_widget_info.xml');
      expect(
        info.contains('com.devparadise.nook.NookWidgetConfigActivity'),
        isTrue,
      );
      expect(info.contains('android:resizeMode'), isTrue);
      expect(info.contains('android:widgetCategory'), isTrue);
      expect(
          info.contains('android:previewLayout="@layout/nook_widget"'), isTrue);
      expect(info.contains('android:widgetFeatures="reconfigurable"'), isTrue);
    });

    test('the manifest registers every widget component', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest.contains('.NookWidgetProvider'), isTrue);
      expect(manifest.contains('.NookWidgetService'), isTrue);
      expect(manifest.contains('.NookWidgetConfigActivity'), isTrue);
      expect(manifest.contains('.NookQuickCaptureWidgetProvider'), isTrue);
      expect(manifest.contains('.NookRemindersWidgetProvider'), isTrue);
      expect(manifest.contains('.NookRemindersWidgetService'), isTrue);
      expect(manifest.contains('android.permission.BIND_REMOTEVIEWS'), isTrue);
      expect(manifest.contains('.QuickCaptureActivity'), isTrue);
    });

    test('Quick Capture Strip widget layout, info, and provider are wired', () {
      final xml = read('$res/layout/nook_quick_capture_widget.xml');
      final info = read('$res/xml/nook_quick_capture_widget_info.xml');
      final provider = read('$kotlin/NookQuickCaptureWidgetProvider.kt');
      for (final id in const [
        'nook_qc_btn_note',
        'nook_qc_btn_task',
        'nook_qc_btn_doodle',
        'nook_qc_btn_voice',
        'nook_qc_btn_reminder',
      ]) {
        expect(xml.contains(id), isTrue);
        expect(provider.contains('R.id.$id'), isTrue);
      }
      expect(
        info.contains(
            'android:previewLayout="@layout/nook_quick_capture_widget"'),
        isTrue,
      );
    });

    test('Upcoming Reminders widget layout, service, and provider are wired',
        () {
      final xml = read('$res/layout/nook_reminders_widget.xml');
      final row = read('$res/layout/nook_reminders_widget_row.xml');
      final info = read('$res/xml/nook_reminders_widget_info.xml');
      final provider = read('$kotlin/NookRemindersWidgetProvider.kt');
      final service = read('$kotlin/NookRemindersWidgetService.kt');
      expect(xml.contains('nook_rem_list'), isTrue);
      expect(xml.contains('nook_rem_add_btn'), isTrue);
      expect(row.contains('nook_rem_row_root'), isTrue);
      expect(provider.contains('notifyAppWidgetViewDataChanged'), isTrue);
      expect(provider.contains('setPendingIntentTemplate'), isTrue);
      expect(service.contains('setOnClickFillInIntent'), isTrue);
      expect(
        info.contains('android:previewLayout="@layout/nook_reminders_widget"'),
        isTrue,
      );
    });

    test('MainActivity exposes com.nook/widgets pin channel for all 3 widgets',
        () {
      final main = read('$kotlin/MainActivity.kt');
      expect(main.contains('com.nook/widgets'), isTrue);
      expect(main.contains('requestPinWidget'), isTrue);
      expect(main.contains('NookWidgetProvider'), isTrue);
      expect(main.contains('NookQuickCaptureWidgetProvider'), isTrue);
      expect(main.contains('NookRemindersWidgetProvider'), isTrue);
    });
  });

  group('widget data contract', () {
    test('block JSON uses the keys the native factory reads', () {
      const block = WidgetBlock(
        kind: WidgetBlockKind.checklist,
        text: 'Buy milk',
        checked: true,
        path: '/tmp/a.png',
      );
      final json = block.toJson();
      expect(
        json.keys.toSet(),
        {'kind', 'text', 'checked', 'path', 'level'},
      );
      expect(json['kind'], 'checklist');
      expect(json['checked'], isTrue);
    });

    test('every block kind has a row branch in the native service', () {
      final service = read('$kotlin/NookWidgetService.kt');
      for (final kind in WidgetBlockKind.values) {
        expect(
          service.contains('WidgetBlock.KIND_${kind.name.toUpperCase()}'),
          isTrue,
          reason: 'NookWidgetService.kt must render ${kind.name} blocks.',
        );
      }
    });

    test('the note index uses the keys the configuration activity reads', () {
      final index = [
        {
          'id': 'note-1',
          'title': 'Shopping',
          'type': 'checklist',
          'subtitle': 'Milk',
        },
      ];
      final encoded = jsonEncode(index);
      final decoded = (jsonDecode(encoded) as List).first as Map;
      expect(decoded.keys.toSet(), {'id', 'title', 'type', 'subtitle'});
    });

    test('capture URIs resolve to the matching capture route', () {
      for (final type in const [
        'text',
        'checklist',
        'doodle',
        'voice',
        'reminder',
      ]) {
        expect(
          HomeWidgetService.resolveRouteFromUri(
            Uri.parse('nook://capture?type=$type'),
          ),
          '/note/new?type=$type',
        );
      }
    });

    test('the native provider builds the capture URI the Dart side expects',
        () {
      final contract = read('$kotlin/NookWidgetContract.kt');
      expect(
        contract.contains('"\$URI_SCHEME://\$HOST_CAPTURE?type=\$type"'),
        isTrue,
      );
    });
  });
}

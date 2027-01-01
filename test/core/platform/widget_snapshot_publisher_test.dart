import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/widget_snapshot_publisher.dart';
import 'package:nook/core/theme/design_tokens.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/tables/notes.dart';

Note _makeNote({
  required String id,
  String title = 'Sample Note',
  String? colorSeed,
  bool pinned = false,
  bool locked = false,
  bool deleted = false,
  bool archived = false,
  DateTime? updatedAt,
}) {
  final ts = updatedAt ?? DateTime(2027, 1, 1, 12, 0);
  return Note(
    id: id,
    notebookId: null,
    type: NoteType.text,
    title: title,
    deltaContent: null,
    plainText: 'Secret body text',
    colorSeed: colorSeed,
    coverImagePath: null,
    pinned: pinned,
    locked: locked,
    archived: archived,
    deleted: deleted,
    deletedAt: null,
    createdAt: ts,
    updatedAt: ts,
    deviceOriginId: 'local',
    syncVersion: 0,
    hlc: null,
    fontStyle: 'auto',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('buildWidgetSnapshotPayload', () {
    test('produces golden v1 schema and caps notes at 50', () {
      final now = DateTime(2027, 1, 1, 14, 0);
      final notes = List.generate(
        60,
        (i) => _makeNote(
          id: 'n-$i',
          title: 'Note $i',
          colorSeed: i.isEven ? '#BF4A3F' : '#006A6A',
          pinned: i == 0,
          updatedAt: now.subtract(Duration(minutes: i)),
        ),
      );

      final payload = buildWidgetSnapshotPayload(
        notes: notes,
        brightness: Brightness.light,
        thumbsByNoteId: const {'n-0': '/tmp/doodle_0.png'},
        now: now,
      );

      expect(payload['version'], 1);
      expect(payload['generatedAt'], now.millisecondsSinceEpoch);

      final list = payload['notes'] as List<Map<String, Object?>>;
      expect(list.length, 50);

      final first = list.first;
      expect(first['id'], 'n-0');
      expect(first['title'], 'Note 0');
      expect(first['pinned'], isTrue);
      expect(first['locked'], isFalse);
      expect(first['thumb'], '/tmp/doodle_0.png');
      expect(first['warm'], isTrue); // #BF4A3F coral is warm
      expect(first['meta'], 'Just now');
      expect(payload['dockPalette'], isA<Map<String, Object?>>());
      expect(payload['reminders'], isA<List<Object?>>());
      expect(payload['collections'], isA<List<Object?>>());
      final today = payload['today'] as Map<String, Object?>;
      expect(today['notesToday'], 60);
      expect((today['weekCounts'] as List).length, 7);

      final palette = first['palette'] as Map<String, Object?>;
      expect(palette['surface'], isA<int>());
      expect(palette['onSurface'], isA<int>());
      expect(palette['accent'], isA<int>());
      expect(palette['onAccent'], isA<int>());

      final darkPalette = first['darkPalette'] as Map<String, Object?>;
      expect(darkPalette['surface'], isA<int>());
      expect(darkPalette['onSurface'], isA<int>());
      expect(darkPalette['accent'], isA<int>());
      expect(darkPalette['onAccent'], isA<int>());

      // Cool note (#006A6A teal)
      expect(list[1]['warm'], isFalse);
    });

    test('strictly redacts locked notes: no title, meta, or thumb leaks', () {
      final now = DateTime(2027, 1, 1, 14, 0);
      final locked = _makeNote(
        id: 'secret-1',
        title: 'Bank PIN 9876',
        colorSeed: '#6750A4',
        pinned: true,
        locked: true,
        updatedAt: now.subtract(const Duration(hours: 2)),
      );

      final payload = buildWidgetSnapshotPayload(
        notes: [locked],
        brightness: Brightness.light,
        thumbsByNoteId: const {'secret-1': '/data/secret_doodle.png'},
        now: now,
      );

      final encoded = jsonEncode(payload);
      expect(encoded, isNot(contains('Bank PIN 9876')));
      expect(encoded, isNot(contains('Secret body text')));
      expect(encoded, isNot(contains('/data/secret_doodle.png')));

      final card = (payload['notes'] as List<Map<String, Object?>>).single;
      expect(card['id'], 'secret-1');
      expect(card['title'], 'Locked note');
      expect(card['meta'], 'Locked');
      expect(card['locked'], isTrue);
      expect(card['thumb'], isNull);
    });

    test('excludes deleted and archived notes and falls back to Untitled', () {
      final now = DateTime(2027, 1, 1, 14, 0);
      final notes = [
        _makeNote(id: 'deleted', deleted: true),
        _makeNote(id: 'archived', archived: true),
        _makeNote(id: 'blank', title: '   ', updatedAt: now),
      ];

      final payload = buildWidgetSnapshotPayload(
        notes: notes,
        brightness: Brightness.dark,
        now: now,
      );

      final list = payload['notes'] as List<Map<String, Object?>>;
      expect(list.length, 1);
      expect(list.single['id'], 'blank');
      expect(list.single['title'], 'Untitled');
      expect(
        NookColors.parseHex('#BF4A3F'),
        equals(NookColors.coral),
      );
    });
  });

  group('publishWidgetSnapshot', () {
    const channel = MethodChannel('com.nook/widget_snapshot');
    final recorded = <MethodCall>[];

    setUp(() {
      recorded.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recorded.add(call);
        return true;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('invokes write on com.nook/widget_snapshot with JSON payload',
        () async {
      final now = DateTime(2027, 1, 1, 14, 0);
      await publishWidgetSnapshot(
        [
          _makeNote(
            id: 'n-1',
            title: 'Groceries',
            colorSeed: '#7D5700',
            updatedAt: now,
          ),
        ],
        Brightness.light,
        now: now,
      );

      expect(recorded, hasLength(1));
      expect(recorded.single.method, 'write');
      final decoded = jsonDecode(recorded.single.arguments as String)
          as Map<String, dynamic>;
      expect(decoded['version'], 1);
      expect((decoded['notes'] as List).single['title'], 'Groceries');
    });
  });
}

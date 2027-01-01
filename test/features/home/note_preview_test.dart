import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/tables/notes.dart';
import 'package:nook/features/home/models/note_preview.dart';
import 'package:nook/features/home/widgets/note_banner_card.dart';
import 'package:nook/features/home/widgets/note_card.dart';
import 'package:nook/features/home/widgets/note_minimal_card.dart';

void main() {
  group('noteBodyPreview', () {
    Note makeNote({
      required String title,
      String? plainText,
    }) {
      final now = DateTime(2026, 12, 31);
      return Note(
        id: 'n1',
        type: NoteType.text,
        title: title,
        plainText: plainText,
        pinned: false,
        locked: false,
        archived: false,
        deleted: false,
        syncVersion: 1,
        deviceOriginId: 'dev1',
        createdAt: now,
        updatedAt: now,
      );
    }

    test('strips duplicated leading title line from plainText', () {
      final note = makeNote(
        title: 'Shopping List',
        plainText: 'Shopping List\nMilk and Eggs',
      );
      expect(noteBodyPreview(note), equals('Milk and Eggs'));
    });

    test('strips duplicated title and blank lines before body', () {
      final note = makeNote(
        title: 'Outline',
        plainText: 'Outline\n\n  First point\nSecond point',
      );
      expect(noteBodyPreview(note), equals('First point\nSecond point'));
    });

    test('returns empty string when plainText only contains title', () {
      final note = makeNote(title: 'Quick Thought', plainText: 'Quick Thought');
      expect(noteBodyPreview(note), isEmpty);
    });

    test('keeps plainText intact when first line differs from title', () {
      final note = makeNote(
        title: 'Custom Title',
        plainText: 'First body line\nSecond body line',
      );
      expect(
        noteBodyPreview(note),
        equals('First body line\nSecond body line'),
      );
    });

    test('returns empty string when plainText is null or empty', () {
      expect(noteBodyPreview(makeNote(title: 'Empty', plainText: null)), '');
      expect(noteBodyPreview(makeNote(title: 'Empty', plainText: '   ')), '');
    });
  });

  group('Card previews do not repeat note title (#114)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    Future<Note> insertNote({
      required String id,
      required String title,
      required String plainText,
    }) async {
      await db.into(db.notes).insert(
            NotesCompanion.insert(
              id: Value(id),
              type: NoteType.text,
              title: Value(title),
              plainText: Value(plainText),
              deviceOriginId: 'dev1',
            ),
          );
      return (db.select(db.notes)..where((t) => t.id.equals(id))).getSingle();
    }

    Widget wrap(Widget child) {
      return ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(body: child),
        ),
      );
    }

    testWidgets('NoteCard shows title once and body preview below',
        (tester) async {
      final note = await insertNote(
        id: 'card-1',
        title: 'Trip Plan',
        plainText: 'Trip Plan\nBook train tickets',
      );

      await tester.pumpWidget(
        wrap(SizedBox(width: 220, height: 260, child: NoteCard(note: note))),
      );
      await tester.pumpAndSettle();

      expect(find.text('Trip Plan'), findsOneWidget);
      expect(find.text('Book train tickets'), findsOneWidget);
    });

    testWidgets('NoteMinimalCard shows title once and body preview below',
        (tester) async {
      final note = await insertNote(
        id: 'min-1',
        title: 'Meeting Notes',
        plainText: 'Meeting Notes\nDiscuss release schedule',
      );

      await tester.pumpWidget(wrap(NoteMinimalCard(note: note)));
      await tester.pumpAndSettle();

      expect(find.text('Meeting Notes'), findsOneWidget);
      expect(find.text('Discuss release schedule'), findsOneWidget);
    });

    testWidgets('NoteBannerCard shows title once and body preview below',
        (tester) async {
      final note = await insertNote(
        id: 'ban-1',
        title: 'Pinned Idea',
        plainText: 'Pinned Idea\nAdd masonry height option',
      );

      await tester.pumpWidget(wrap(NoteBannerCard(note: note)));
      await tester.pumpAndSettle();

      expect(find.text('Pinned Idea'), findsOneWidget);
      expect(find.text('Add masonry height option'), findsOneWidget);
    });
  });
}

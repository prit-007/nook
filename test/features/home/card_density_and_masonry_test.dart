import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/tables/notes.dart';
import 'package:nook/features/home/home_screen.dart';
import 'package:nook/features/home/models/home_view_mode.dart';
import 'package:nook/features/home/providers/note_card_metadata_provider.dart';
import 'package:nook/features/home/providers/notes_list_provider.dart';
import 'package:nook/features/home/widgets/home_view_options_sheet.dart';
import 'package:nook/features/home/widgets/note_banner_card.dart';
import 'package:nook/features/home/widgets/note_minimal_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Dynamic card height & density presets (#115)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    Future<Note> createNote({
      required String id,
      required String title,
      String? plainText,
      bool pinned = false,
    }) async {
      await db.into(db.notes).insert(
            NotesCompanion.insert(
              id: Value(id),
              type: NoteType.text,
              title: Value(title),
              plainText: Value(plainText),
              pinned: Value(pinned),
              deviceOriginId: 'dev1',
            ),
          );
      return (db.select(db.notes)..where((t) => t.id.equals(id))).getSingle();
    }

    Widget wrap(Widget child) {
      return ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 200, child: child),
            ),
          ),
        ),
      );
    }

    testWidgets('short note card is shorter than long note card',
        (tester) async {
      final shortNote = await createNote(
        id: 'short-1',
        title: 'Quick',
        plainText: null,
      );
      final longNote = await createNote(
        id: 'long-1',
        title: 'Detailed Plan',
        plainText: 'Line 1 of content\n'
            'Line 2 of content\n'
            'Line 3 of content\n'
            'Line 4 of content\n'
            'Line 5 of content\n'
            'Line 6 of content',
      );

      await tester.pumpWidget(wrap(NoteMinimalCard(note: shortNote)));
      await tester.pumpAndSettle();
      final shortHeight = tester.getSize(find.byType(NoteMinimalCard)).height;

      await tester.pumpWidget(wrap(NoteMinimalCard(note: longNote)));
      await tester.pumpAndSettle();
      final longHeight = tester.getSize(find.byType(NoteMinimalCard)).height;

      expect(shortHeight, lessThan(longHeight));
      expect(shortHeight, lessThan(130));
    });

    testWidgets('pinned NoteBannerCard sizes to content instead of fixed 220px',
        (tester) async {
      final shortPinned = await createNote(
        id: 'pin-short',
        title: 'Short Pin',
        pinned: true,
      );

      await tester.pumpWidget(wrap(NoteBannerCard(
        note: shortPinned,
        density: HomeCardDensity.compact,
      )));
      await tester.pumpAndSettle();

      final height = tester.getSize(find.byType(NoteBannerCard)).height;
      expect(height, lessThan(150));
    });

    testWidgets('HomeCardDensity compact < large height on same note',
        (tester) async {
      final note = await createNote(
        id: 'density-1',
        title: 'Density Check',
        plainText: 'A\nB\nC\nD\nE\nF\nG',
      );

      await tester.pumpWidget(wrap(NoteMinimalCard(
        note: note,
        density: HomeCardDensity.compact,
      )));
      await tester.pumpAndSettle();
      final compactH = tester.getSize(find.byType(NoteMinimalCard)).height;

      await tester.pumpWidget(wrap(NoteMinimalCard(
        note: note,
        density: HomeCardDensity.large,
      )));
      await tester.pumpAndSettle();
      final largeH = tester.getSize(find.byType(NoteMinimalCard)).height;

      expect(compactH, lessThan(largeH));
    });

    testWidgets('HomeViewOptionsSheet exposes Card size presets',
        (tester) async {
      HomeCardDensity? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeViewOptionsSheet(
              currentViewMode: HomeViewMode.masonry,
              currentGroupBy: HomeGroupBy.none,
              currentCardDensity: HomeCardDensity.medium,
              onViewModeChanged: (_) {},
              onGroupByChanged: (_) {},
              onCardDensityChanged: (d) => picked = d,
            ),
          ),
        ),
      );

      expect(find.text('Card size'), findsOneWidget);
      expect(find.text('Small'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Large'), findsOneWidget);

      await tester.tap(find.text('Small'));
      await tester.pump();
      expect(picked, equals(HomeCardDensity.compact));
    });

    testWidgets('HomeScreen persists card density preference across rebuilds',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final note =
          await createNote(id: 'home-1', title: 'Sample', plainText: 'Body');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            notesListProvider.overrideWith((ref) => Stream.value([note])),
            noteCardMetadataProvider.overrideWith((ref, _) async => const {}),
          ],
          child: const MaterialApp(home: HomeScreen(animate: false)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('View options'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Small'));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(HomeScreen.cardDensityPrefsKey), 'compact');
    });
  });
}

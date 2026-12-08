import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/quick_capture_service.dart';
import 'package:nook/core/platform/voice_capture_service.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/core/providers/theme_provider.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/repositories/note_repository.dart';
import 'package:nook/features/quick_capture/quick_capture_app.dart';

class _FakeRecorder implements VoiceMemoRecorder {
  bool started = false;
  bool stopped = false;

  @override
  Stream<double> get amplitudeStream => const Stream.empty();

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start(String outputPath) async => started = true;

  @override
  Future<String?> stop() async {
    stopped = true;
    return '/tmp/memo.m4a';
  }
}

void main() {
  Widget buildApp({
    required AppDatabase db,
    required VoiceMemoRecorder recorder,
    QuickCaptureLaunchArgs args = const QuickCaptureLaunchArgs(),
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) => db),
        themePreferenceProvider.overrideWith((ref) => ThemePreference()),
        voiceMemoRecorderProvider.overrideWith((ref) => recorder),
      ],
      child: QuickCaptureApp(args: args),
    );
  }

  testWidgets('quick capture offers every widget capture type', (tester) async {
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(
      buildApp(db: db, recorder: _FakeRecorder()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Note'), findsOneWidget);
    expect(find.text('Checklist'), findsOneWidget);
    expect(find.text('Sketch'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    expect(find.text('Reminder'), findsOneWidget);
  });

  testWidgets('voice capture shows the recorder controls', (tester) async {
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(
      buildApp(
        db: db,
        recorder: _FakeRecorder(),
        args: const QuickCaptureLaunchArgs(type: 'voice'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Record voice memo'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('a sketch capture creates a doodle note', (tester) async {
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(
      buildApp(
        db: db,
        recorder: _FakeRecorder(),
        args: const QuickCaptureLaunchArgs(type: 'doodle'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Capture a thought...'),
      'Sunset sketch',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Note'));
    await tester.pumpAndSettle();

    final notes = await NoteRepository(db).getAllNotes();
    expect(notes, hasLength(1));
    expect(notes.first.type.name, 'doodle');
    expect(notes.first.title, 'Sunset sketch');
  });
}

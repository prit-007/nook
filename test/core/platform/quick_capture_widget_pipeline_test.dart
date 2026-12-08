import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/platform/home_widget_service.dart';
import 'package:nook/core/platform/widget_note_preview.dart';
import 'package:nook/core/theme/design_tokens.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/repositories/attachment_repository.dart';
import 'package:nook/data/repositories/checklist_item_repository.dart';
import 'package:nook/data/repositories/draft_repository.dart';
import 'package:nook/data/repositories/note_repository.dart';
import 'package:nook/data/repositories/reminder_repository.dart';
import 'package:nook/data/tables/notes.dart';
import 'package:nook/data/tables/reminders.dart';
import 'package:nook/features/settings/widgets/bulk_export.dart';
import 'package:nook/features/updates/update_checker.dart';

class _RecordingBridge implements HomeWidgetBridge {
  final Map<String, Object?> data = {};
  int updateCalls = 0;

  @override
  Future<bool?> saveWidgetData<T>(String id, T? value) async {
    data[id] = value;
    return true;
  }

  @override
  Future<bool?> updateWidget({
    String? name,
    String? androidName,
    String? iOSName,
  }) async {
    updateCalls++;
    return true;
  }

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async => null;

  @override
  Stream<Uri?> get widgetClicked => const Stream.empty();

  @override
  Future<T?> getWidgetData<T>(String id, {T? defaultValue}) async =>
      data[id] as T? ?? defaultValue;
}

class _RecordingScheduler implements ReminderScheduler {
  final List<({int id, DateTime fireAt})> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<void> schedule({
    required int notificationId,
    required String title,
    required String body,
    required DateTime fireAt,
    required ReminderRepeat repeat,
  }) async {
    scheduled.add((id: notificationId, fireAt: fireAt));
  }

  @override
  Future<void> cancel(int notificationId) async {
    cancelled.add(notificationId);
  }

  @override
  Future<void> cancelForNote(String noteId) async {}

  @override
  Future<bool> requestPermissions() async => true;
}

void main() {
  test('WidgetNotePreviewBuilder extracts headings, todos, images, doodles',
      () async {
    final db = createTestDatabase();
    addTearDown(db.close);

    final notes = NoteRepository(db);
    final attachments = AttachmentRepository(db);
    final doc = jsonEncode({
      'document': {
        'type': 'page',
        'children': [
          {
            'type': 'heading',
            'data': {
              'level': 2,
              'delta': [
                {'insert': 'Trip Plan'},
              ],
            },
          },
          {
            'type': 'todo_list',
            'data': {
              'checked': true,
              'delta': [
                {'insert': 'Book train'},
              ],
            },
          },
          {
            'type': 'image',
            'data': {'attachmentId': 'img-1'},
          },
        ],
      },
    });
    final note = await notes.createNote(
      title: 'Trip',
      type: NoteType.text,
      deviceOriginId: 'local',
      deltaContent: doc,
      plainText: 'Trip Plan\nBook train',
    );
    await attachments.addImage(
      id: 'img-1',
      noteId: note.id,
      filePath: '/tmp/photo.png',
    );
    await attachments.addDoodle(
      id: 'doodle-1',
      noteId: note.id,
      filePath: '/tmp/doodle.json',
    );

    final blocks =
        await const WidgetNotePreviewBuilder().build(db: db, note: note);
    expect(blocks.map((b) => b.kind).toList(), [
      WidgetBlockKind.heading,
      WidgetBlockKind.checklist,
      WidgetBlockKind.image,
      WidgetBlockKind.doodle,
    ]);
    expect(blocks[0].text, 'Trip Plan');
    expect(blocks[1].checked, isTrue);
    expect(blocks[2].path, '/tmp/photo.png');
  });

  test('HomeWidgetService.syncWidgetContent publishes index and blocks',
      () async {
    final db = createTestDatabase();
    addTearDown(db.close);

    final noteRepo = NoteRepository(db);
    final publicNote = await noteRepo.createNote(
      title: 'Shopping',
      type: NoteType.checklist,
      deviceOriginId: 'local',
    );
    await ChecklistItemRepository(db)
        .addItem(noteId: publicNote.id, text: 'Milk');
    await noteRepo.createNote(
      title: 'Secret',
      type: NoteType.text,
      deviceOriginId: 'local',
      locked: true,
    );

    final bridge = _RecordingBridge();
    final service = HomeWidgetService(bridge: bridge);
    final all = await noteRepo.getAllNotes();
    await service.syncWidgetContent(
      notes: all,
      selectedNoteId: publicNote.id,
      database: db,
    );

    final index = jsonDecode(bridge.data[HomeWidgetKeys.noteIndex] as String)
        as List<dynamic>;
    expect(index.length, 1);
    expect((index.first as Map)['title'], 'Shopping');
    expect(bridge.data[HomeWidgetKeys.selectedNoteTitle], 'Shopping');
    expect(bridge.data[HomeWidgetKeys.selectedNoteType], 'checklist');

    final blocksMap =
        jsonDecode(bridge.data[HomeWidgetKeys.blocksByNote] as String)
            as Map<String, dynamic>;
    expect(blocksMap.containsKey(publicNote.id), isTrue);
    expect(bridge.data.containsKey(HomeWidgetKeys.upcomingReminders), isTrue);
    expect(bridge.data.containsKey(HomeWidgetKeys.vaultStats), isTrue);
    expect(bridge.updateCalls, 3);
  });

  test('HomeWidgetService skips re-rendering blocks when nothing changed',
      () async {
    final db = createTestDatabase();
    addTearDown(db.close);

    final noteRepo = NoteRepository(db);
    final note = await noteRepo.createNote(
      title: 'Stable',
      type: NoteType.text,
      deviceOriginId: 'local',
      plainText: 'unchanged',
    );

    final bridge = _RecordingBridge();
    final service = HomeWidgetService(bridge: bridge);
    final all = await noteRepo.getAllNotes();

    await service.syncWidgetContent(notes: all, database: db);
    expect(bridge.data[HomeWidgetKeys.contentFingerprint], isNotNull);

    // A second sync with unchanged notes must not rebuild the block payload.
    bridge.data[HomeWidgetKeys.blocksByNote] = 'sentinel';
    await service.syncWidgetContent(notes: all, database: db);
    expect(bridge.data[HomeWidgetKeys.blocksByNote], 'sentinel');

    // Editing a note invalidates the fingerprint and re-renders the blocks.
    await noteRepo.updateContent(
      note.id,
      deltaContent: null,
      plainText: 'changed',
      updatedAt: DateTime.now().add(const Duration(minutes: 5)),
    );
    final updated = await noteRepo.getAllNotes();
    await service.syncWidgetContent(notes: updated, database: db);
    expect(bridge.data[HomeWidgetKeys.blocksByNote], isNot('sentinel'));
  });

  test('HomeWidgetService.resolveRouteFromUri handles note and capture URIs',
      () {
    expect(
      HomeWidgetService.resolveRouteFromUri(Uri.parse('nook://note/abc-123')),
      '/note/abc-123',
    );
    expect(
      HomeWidgetService.resolveRouteFromUri(
        Uri.parse('nook://capture?type=voice'),
      ),
      '/note/new?type=voice',
    );
  });

  test('DraftRepository saves, restores latest, and deletes drafts', () async {
    final db = createTestDatabase();
    addTearDown(db.close);
    final drafts = DraftRepository(db);

    final first = await drafts.save(body: 'Half-baked idea', type: 'text');
    final updated = await drafts.save(
      id: first.id,
      title: 'Idea',
      body: 'Full idea',
      type: 'checklist',
    );
    expect(updated.id, first.id);
    expect((await drafts.latest())?.body, 'Full idea');

    await drafts.delete(first.id);
    expect(await drafts.latest(), isNull);
  });

  test('ReminderRepository snooze and handleNotificationAction work', () async {
    final db = createTestDatabase();
    addTearDown(db.close);
    final now = DateTime(2026, 12, 5, 10);
    final scheduler = _RecordingScheduler();
    final note = await NoteRepository(db).createNote(
      title: 'Standup',
      type: NoteType.text,
      deviceOriginId: 'local',
    );
    final repo = ReminderRepository(db, scheduler: scheduler, clock: () => now);
    final reminder = await repo.create(
      noteId: note.id,
      title: 'Standup',
      fireAt: now.add(const Duration(minutes: 30)),
    );

    final notifId = ReminderRepository.notificationIdFor(reminder.id);
    await repo.handleNotificationAction(
      notificationId: notifId,
      actionId: 'snooze_15m',
    );
    expect(
        scheduler.scheduled.last.fireAt, now.add(const Duration(minutes: 15)));

    await repo.handleNotificationAction(
      notificationId: notifId,
      actionId: 'done',
    );
    expect(scheduler.cancelled, contains(notifId));
    expect(await repo.forNote(note.id), isEmpty);
  });

  test(
      'UpdateChecker respects offlineMode and renderNotePlainText formats .txt',
      () async {
    final checker = UpdateChecker(offlineMode: true);
    await expectLater(
      checker.fetchLatestRelease(),
      throwsA(isA<UpdateCheckException>()),
    );

    final db = createTestDatabase();
    addTearDown(db.close);
    final note = await NoteRepository(db).createNote(
      title: 'Plain',
      type: NoteType.text,
      deviceOriginId: 'local',
      plainText: 'Hello world',
    );
    final txt = renderNotePlainText(note, const []);
    expect(txt, contains('Plain'));
    expect(txt, contains('Hello world'));
    expect(
      NookColors.typePastel('voice', Brightness.light),
      isNot(equals(NookColors.typePastel('checklist', Brightness.light))),
    );
  });
}

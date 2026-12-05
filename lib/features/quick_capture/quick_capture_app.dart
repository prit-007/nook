import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/platform/home_widget_service.dart';
import '../../core/platform/local_reminder_scheduler.dart';
import '../../core/platform/quick_capture_service.dart';
import '../../core/providers/database_provider.dart';
import '../../core/providers/theme_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/repositories/checklist_item_repository.dart';
import '../../data/repositories/draft_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/tables/notes.dart';

/// Translucent floating quick-write card hosted by `QuickCaptureActivity`.
///
/// Runs inside a separate Flutter engine on Android when launched from the
/// home-screen widget, app shortcuts, or Quick Settings tile. Supports
/// auto-saving unfinished text to `Drafts` so accidental dismissal never
/// drops a thought.
class QuickCaptureApp extends ConsumerWidget {
  const QuickCaptureApp({super.key, required this.args});

  final QuickCaptureLaunchArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePref = ref.watch(themePreferenceProvider);
    final seed = themePref.seedColor;
    final light = buildLightTheme(seed).copyWith(
      scaffoldBackgroundColor: Colors.transparent,
    );
    final dark = buildDarkTheme(seed, amoled: themePref.amoledDark).copyWith(
      scaffoldBackgroundColor: Colors.transparent,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quick Capture',
      theme: light,
      darkTheme: dark,
      themeMode: themePref.themeMode,
      home: _QuickCaptureSheet(args: args),
    );
  }
}

class _QuickCaptureSheet extends ConsumerStatefulWidget {
  const _QuickCaptureSheet({required this.args});

  final QuickCaptureLaunchArgs args;

  @override
  ConsumerState<_QuickCaptureSheet> createState() => _QuickCaptureSheetState();
}

class _QuickCaptureSheetState extends ConsumerState<_QuickCaptureSheet> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  late String _type;
  String? _draftId;
  DateTime _remindAt = DateTime.now().add(const Duration(hours: 1));
  bool _saving = false;
  Timer? _draftTimer;

  @override
  void initState() {
    super.initState();
    _type = _normalizeType(widget.args.type);
    final shared = widget.args.sharedText?.trim() ?? '';
    if (shared.isNotEmpty) {
      _bodyController.text = shared;
    } else {
      unawaited(_restoreLatestDraft());
    }
    _titleController.addListener(_scheduleDraftSave);
    _bodyController.addListener(_scheduleDraftSave);
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  static String _normalizeType(String raw) {
    return switch (raw) {
      'checklist' || 'reminder' || 'doodle' || 'voice' => raw,
      _ => 'text',
    };
  }

  Future<void> _restoreLatestDraft() async {
    try {
      final db = ref.read(databaseProvider);
      final draft = await DraftRepository(db).latest();
      if (draft == null || !mounted) return;
      if (_titleController.text.isEmpty && _bodyController.text.isEmpty) {
        setState(() {
          _draftId = draft.id;
          _titleController.text = draft.title;
          _bodyController.text = draft.body;
          if (widget.args.type.isEmpty) {
            _type = _normalizeType(draft.type);
          }
          if (draft.remindAt != null) {
            _remindAt = draft.remindAt!;
          }
        });
      }
    } catch (_) {}
  }

  void _scheduleDraftSave() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 450), _persistDraft);
  }

  Future<void> _persistDraft() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (title.isEmpty && body.isEmpty) return;
    try {
      final db = ref.read(databaseProvider);
      final saved = await DraftRepository(db).save(
        id: _draftId,
        title: title,
        body: body,
        type: _type,
        remindAt: _type == 'reminder' ? _remindAt : null,
      );
      _draftId = saved.id;
    } catch (_) {}
  }

  Future<void> _saveNote() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (title.isEmpty && body.isEmpty) {
      await SystemNavigator.pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final noteRepo = NoteRepository(db);
      final effectiveTitle =
          title.isNotEmpty ? title : body.split('\n').first.trim();

      late final Note created;
      if (_type == 'checklist') {
        created = await noteRepo.createNote(
          title: effectiveTitle,
          type: NoteType.checklist,
          deviceOriginId: 'local',
          plainText: body,
        );
        final items = ChecklistItemRepository(db);
        final lines = body
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();
        for (var i = 0; i < lines.length; i++) {
          await items.addItem(noteId: created.id, text: lines[i]);
        }
      } else {
        final deltaJson = jsonEncode({
          'document': {
            'type': 'page',
            'children': [
              for (final line in body.split('\n'))
                {
                  'type': 'paragraph',
                  'data': {
                    'delta': [
                      if (line.isNotEmpty) {'insert': line},
                    ],
                  },
                },
            ],
          },
        });
        created = await noteRepo.createNote(
          title: effectiveTitle,
          type: NoteType.text,
          deviceOriginId: 'local',
          deltaContent: deltaJson,
          plainText: body,
        );
      }

      if (_type == 'reminder') {
        final scheduler = LocalReminderScheduler();
        await scheduler.initialize();
        final repo = ReminderRepository(db, scheduler: scheduler);
        await repo.create(
          noteId: created.id,
          title: effectiveTitle,
          body: body,
          fireAt: _remindAt,
        );
      }

      if (_draftId != null) {
        await DraftRepository(db).delete(_draftId!);
      }

      final allNotes = await noteRepo.getAllNotes();
      await ref.read(homeWidgetServiceProvider).syncWidgetContent(
            notes: allNotes,
            database: db,
          );
    } finally {
      await SystemNavigator.pop();
    }
  }

  Future<void> _dismiss() async {
    await _persistDraft();
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.black54,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _dismiss,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 24, 12, 12 + bottomInset),
            child: GestureDetector(
              onTap: () {},
              child: Material(
                color: scheme.surfaceContainerHigh,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedEdit02,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Quick Capture',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Dismiss (saves draft)',
                            onPressed: _dismiss,
                            icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedCancel01,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final entry in const [
                              ('text', 'Note'),
                              ('checklist', 'Checklist'),
                              ('reminder', 'Reminder'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(entry.$2),
                                  selected: _type == entry.$1,
                                  onSelected: (_) =>
                                      setState(() => _type = entry.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _titleController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'Title (optional)',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextField(
                        controller: _bodyController,
                        autofocus: true,
                        maxLines: 5,
                        minLines: 3,
                        decoration: InputDecoration(
                          hintText: _type == 'checklist'
                              ? 'One item per line...'
                              : 'Capture a thought...',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                      if (_type == 'reminder') ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('In 15m'),
                              onPressed: () => setState(() {
                                _remindAt = DateTime.now()
                                    .add(const Duration(minutes: 15));
                              }),
                            ),
                            ActionChip(
                              label: const Text('In 1h'),
                              onPressed: () => setState(() {
                                _remindAt = DateTime.now()
                                    .add(const Duration(hours: 1));
                              }),
                            ),
                            ActionChip(
                              label: const Text('Tomorrow 9am'),
                              onPressed: () {
                                final t =
                                    DateTime.now().add(const Duration(days: 1));
                                setState(() {
                                  _remindAt =
                                      DateTime(t.year, t.month, t.day, 9);
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _dismiss,
                            child: const Text('Save Draft'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _saving ? null : _saveNote,
                            icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedTick02,
                              size: 18,
                              color: scheme.onPrimary,
                            ),
                            label: Text(_saving ? 'Saving...' : 'Save Note'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

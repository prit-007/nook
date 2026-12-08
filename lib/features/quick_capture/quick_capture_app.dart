import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/platform/home_widget_service.dart';
import '../../core/platform/local_reminder_scheduler.dart';
import '../../core/platform/quick_capture_service.dart';
import '../../core/platform/voice_capture_service.dart';
import '../../core/providers/database_provider.dart';
import '../../core/providers/theme_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/repositories/attachment_repository.dart';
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

  // Voice memo state.
  late final VoiceMemoRecorder _recorder;
  StreamSubscription<double>? _amplitudeSub;
  bool _recording = false;
  bool _recordingBusy = false;
  String? _recordedPath;
  int _recordedDurationMs = 0;
  DateTime? _recordStartedAt;
  List<double> _amplitudes = const [0.2, 0.2, 0.2, 0.2, 0.2, 0.2, 0.2, 0.2];

  @override
  void initState() {
    super.initState();
    _type = _normalizeType(widget.args.type);
    _recorder = ref.read(voiceMemoRecorderProvider);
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
    _amplitudeSub?.cancel();
    if (_recording) {
      unawaited(_recorder.stop());
    }
    unawaited(_recorder.dispose());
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

  Future<void> _toggleRecording() async {
    if (_recordingBusy) return;
    if (_recording) {
      await _stopRecording();
      return;
    }
    await _startRecording();
  }

  Future<void> _startRecording() async {
    setState(() => _recordingBusy = true);
    try {
      final granted = await _recorder.hasPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission is needed for voice memos.'),
            ),
          );
        }
        return;
      }
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, 'audio_memos'));
      if (!await dir.exists()) await dir.create(recursive: true);
      final path = p.join(
        dir.path,
        'memo_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _amplitudeSub?.cancel();
      _amplitudeSub = _recorder.amplitudeStream.listen((amp) {
        if (!mounted) return;
        setState(() {
          _amplitudes = List<double>.from(_amplitudes)
            ..removeAt(0)
            ..add(amp);
        });
      });
      await _recorder.start(path);
      if (!mounted) return;
      setState(() {
        _recording = true;
        _recordStartedAt = DateTime.now();
        _recordedDurationMs = 0;
        _recordedPath = path;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording) return;
    setState(() => _recordingBusy = true);
    try {
      final path = await _recorder.stop();
      final startedAt = _recordStartedAt;
      final duration = startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds;
      if (!mounted) return;
      setState(() {
        _recording = false;
        _recordStartedAt = null;
        _recordedDurationMs = duration;
        if (path != null) _recordedPath = path;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not stop recording: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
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
    final memoPath = _recordedPath;
    if (_type == 'voice' && memoPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record a voice memo first.')),
      );
      return;
    }
    if (_type != 'voice' &&
        _type != 'doodle' &&
        title.isEmpty &&
        body.isEmpty) {
      await SystemNavigator.pop();
      return;
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final noteRepo = NoteRepository(db);
      final effectiveTitle = switch (_type) {
        'voice' => title.isNotEmpty
            ? title
            : (body.isNotEmpty ? body.split('\n').first.trim() : 'Voice memo'),
        'doodle' => title.isNotEmpty
            ? title
            : (body.isNotEmpty ? body.split('\n').first.trim() : 'Sketch'),
        _ => title.isNotEmpty ? title : body.split('\n').first.trim(),
      };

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
      } else if (_type == 'doodle') {
        created = await noteRepo.createNote(
          title: effectiveTitle,
          type: NoteType.doodle,
          deviceOriginId: 'local',
          plainText: body,
        );
      } else if (_type == 'voice') {
        created = await noteRepo.createNote(
          title: effectiveTitle,
          type: NoteType.text,
          deviceOriginId: 'local',
          plainText: body,
        );
        await AttachmentRepository(db).addAudio(
          noteId: created.id,
          filePath: memoPath!,
          durationMs: _recordedDurationMs,
        );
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

      // A doodle needs the full editor canvas and a voice memo deserves to be
      // opened in the app — hand both over to the main app.
      if (_type == 'doodle' || _type == 'voice') {
        await QuickCaptureLaunchArgs.launch('nook://note/${created.id}');
      }
    } finally {
      await SystemNavigator.pop();
    }
  }

  Future<void> _dismiss() async {
    if (_recording) await _stopRecording();
    await _persistDraft();
    await SystemNavigator.pop();
  }

  /// Compact recorder for voice memos — live amplitude bars plus a
  /// record/stop button.
  Widget _buildVoiceRecorder(ColorScheme scheme) {
    final duration = _recordStartedAt == null
        ? Duration(milliseconds: _recordedDurationMs)
        : DateTime.now().difference(_recordStartedAt!);
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed: _recordingBusy ? null : _toggleRecording,
            tooltip: _recording ? 'Stop recording' : 'Record voice memo',
            icon: HugeIcon(
              icon: _recording
                  ? HugeIcons.strokeRoundedStop
                  : HugeIcons.strokeRoundedMic02,
              size: 20,
              color: _recording ? scheme.error : scheme.onSurface,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 28,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (final amp in _amplitudes)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        height: 4 + (amp * 24).clamp(0, 24),
                        decoration: BoxDecoration(
                          color: _recording
                              ? scheme.error
                              : scheme.onSurfaceVariant.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$minutes:$seconds',
            style: TextStyle(
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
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
                              ('doodle', 'Sketch'),
                              ('voice', 'Voice'),
                              ('reminder', 'Reminder'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(entry.$2),
                                  selected: _type == entry.$1,
                                  onSelected: (_) => setState(
                                    () => _type = entry.$1,
                                  ),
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
                      if (_type == 'voice')
                        _buildVoiceRecorder(scheme)
                      else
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

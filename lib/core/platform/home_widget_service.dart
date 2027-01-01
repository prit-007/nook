import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../data/database.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/tables/notes.dart';
import 'widget_note_preview.dart';
import 'widget_snapshot_publisher.dart';

/// Abstraction over `package:home_widget` for unit testing.
abstract class HomeWidgetBridge {
  Future<bool?> saveWidgetData<T>(String id, T? data);
  Future<bool?> updateWidget(
      {String? name, String? androidName, String? iOSName});
  Future<Uri?> initiallyLaunchedFromHomeWidget();
  Stream<Uri?> get widgetClicked;
  Future<T?> getWidgetData<T>(String id, {T? defaultValue});
}

class DefaultHomeWidgetBridge implements HomeWidgetBridge {
  const DefaultHomeWidgetBridge();

  @override
  Future<bool?> saveWidgetData<T>(String id, T? data) =>
      HomeWidget.saveWidgetData<T>(id, data);

  @override
  Future<bool?> updateWidget({
    String? name,
    String? androidName,
    String? iOSName,
  }) =>
      HomeWidget.updateWidget(
        name: name,
        androidName: androidName,
        iOSName: iOSName,
      );

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() =>
      HomeWidget.initiallyLaunchedFromHomeWidget();

  @override
  Stream<Uri?> get widgetClicked => HomeWidget.widgetClicked;

  @override
  Future<T?> getWidgetData<T>(String id, {T? defaultValue}) =>
      HomeWidget.getWidgetData<T>(id, defaultValue: defaultValue);
}

/// Data key names shared with the native widget code. They must stay in sync
/// with `NookWidgetContract.kt`.
class HomeWidgetKeys {
  const HomeWidgetKeys._();

  /// JSON array of selectable notes: `{id, title, type, subtitle}`.
  static const String noteIndex = 'nook_widget_note_index_json';

  /// JSON object mapping note id → list of blocks.
  static const String blocksByNote = 'nook_widget_blocks_map_json';

  /// Id of the note the widget renders.
  static const String selectedNoteId = 'nook_widget_selected_note_id';

  /// Title of the note the widget renders.
  static const String selectedNoteTitle = 'nook_widget_selected_note_title';

  /// Type of the note the widget renders (text | checklist | doodle | voice |
  /// reminder). Drives the badge icon in the widget header.
  static const String selectedNoteType = 'nook_widget_selected_note_type';

  /// JSON array of upcoming reminders: `{id, noteId, title, timeLabel, repeat}`.
  static const String upcomingReminders = 'nook_widget_reminders_json';

  /// JSON object of vault stats: `{notesCount, remindersCount}`.
  static const String vaultStats = 'nook_widget_vault_stats_json';

  /// Legacy summary of pinned notes (kept for older builds).
  static const String pinnedSummary = 'pinned_summary';
  static const String pinnedCount = 'pinned_count';
  static const String pinnedNotes = 'pinned_notes_json';

  /// Fingerprint of the published note index + blocks. Used to skip the
  /// (relatively expensive) block rendering when nothing changed since the
  /// last sync.
  static const String contentFingerprint = 'nook_widget_content_fingerprint';
}

/// Syncs the home-screen widget with the user's notes.
///
/// The widget shows a read-only, scrollable view of one selected note plus a
/// row of one-tap capture buttons. This service publishes:
///  - the list of notes the user can pin to the widget,
///  - the rendered blocks of the most recent notes,
///  - which note is currently selected.
class HomeWidgetService {
  HomeWidgetService({HomeWidgetBridge? bridge})
      : _bridge = bridge ?? const DefaultHomeWidgetBridge();

  static const String androidProviderName = 'NookWidgetProvider';
  static const String androidQuickCaptureProviderName =
      'NookQuickCaptureWidgetProvider';
  static const String androidRemindersProviderName =
      'NookRemindersWidgetProvider';
  static const String androidShelfProviderName = 'NookShelfWidgetReceiver';
  static const String androidTodayProviderName = 'NookTodayWidgetReceiver';
  static const String iOSWidgetName = 'NookWidget';
  static const MethodChannel _widgetsChannel =
      MethodChannel('com.nook/widgets');

  /// How many notes get a rendered block preview and show up in the widget's
  /// note picker. The launcher can only render blocks the Dart side has
  /// published, so both lists are kept in sync.
  static const int maxPreviewNotes = 30;

  final HomeWidgetBridge _bridge;

  /// Pushes up to 5 pinned, non-deleted, non-locked notes to the home widget.
  /// Locked notes are excluded so private titles/previews never leak onto the
  /// device home screen.
  Future<void> syncPinnedNotes(List<Note> notes) async {
    if (kIsWeb) return;
    final pinned = notes
        .where((n) => n.pinned && !n.deleted && !n.locked)
        .take(5)
        .map(
          (n) => {
            'id': n.id,
            'title': n.title.trim().isEmpty ? 'Untitled' : n.title.trim(),
            'preview': (n.plainText ?? '').trim().split('\n').first,
          },
        )
        .toList();

    try {
      await _bridge.saveWidgetData<String>(
        HomeWidgetKeys.pinnedNotes,
        jsonEncode(pinned),
      );
      await _bridge.saveWidgetData<int>(
          HomeWidgetKeys.pinnedCount, pinned.length);
      await _bridge.saveWidgetData<String>(
        HomeWidgetKeys.pinnedSummary,
        pinned.isEmpty
            ? 'Tap + to capture a thought'
            : pinned.map((p) => '• ${p['title']}').join('\n'),
      );
      await _bridge.updateWidget(
        androidName: androidProviderName,
        iOSName: iOSWidgetName,
      );
    } catch (_) {
      // Safe no-op on unsupported desktop/test platforms without widget host.
    }
  }

  /// Publishes the note index and the rendered block previews used by the
  /// widget, then refreshes the widget.
  ///
  /// [selectedNoteId] is the note the widget currently renders; when `null`
  /// the previously chosen note is kept.
  Future<void> syncWidgetContent({
    required List<Note> notes,
    String? selectedNoteId,
    AppDatabase? database,
  }) async {
    if (kIsWeb) return;

    final candidates = notes
        .where((n) => !n.deleted && !n.archived && !n.locked)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    try {
      final previewNotes = candidates.take(maxPreviewNotes).toList();

      // Rendering the blocks of every preview note is the expensive part of
      // the sync, so it only runs when the notes actually changed.
      final fingerprint = previewNotes
          .map((n) =>
              '${n.id}:${n.updatedAt.microsecondsSinceEpoch}:${n.title}:${n.type.name}')
          .join('|');
      final lastFingerprint = await _bridge
          .getWidgetData<String>(HomeWidgetKeys.contentFingerprint);

      if (fingerprint != lastFingerprint) {
        final index = previewNotes
            .map(
              (n) => {
                'id': n.id,
                'title': n.title.trim().isEmpty ? 'Untitled' : n.title.trim(),
                'type': _typeKey(n.type),
                'subtitle': _subtitleFor(n),
              },
            )
            .toList();
        await _bridge.saveWidgetData<String>(
          HomeWidgetKeys.noteIndex,
          jsonEncode(index),
        );

        final blocks = <String, dynamic>{};
        if (database != null) {
          const builder = WidgetNotePreviewBuilder();
          for (final note in previewNotes) {
            final rendered = await builder.build(db: database, note: note);
            if (rendered.isEmpty) continue;
            blocks[note.id] = rendered.map((b) => b.toJson()).toList();
          }
        }
        await _bridge.saveWidgetData<String>(
          HomeWidgetKeys.blocksByNote,
          jsonEncode(blocks),
        );
        await _bridge.saveWidgetData<String>(
          HomeWidgetKeys.contentFingerprint,
          fingerprint,
        );
      }

      final resolvedSelection = selectedNoteId ??
          await _bridge.getWidgetData<String>(HomeWidgetKeys.selectedNoteId);
      if (resolvedSelection != null && resolvedSelection.isNotEmpty) {
        final selected =
            candidates.where((n) => n.id == resolvedSelection).firstOrNull;
        if (selected != null) {
          await _bridge.saveWidgetData<String>(
            HomeWidgetKeys.selectedNoteTitle,
            selected.title.trim().isEmpty ? 'Untitled' : selected.title.trim(),
          );
          await _bridge.saveWidgetData<String>(
            HomeWidgetKeys.selectedNoteType,
            _typeKey(selected.type),
          );
        }
      }

      if (database != null) {
        final lockedIds = notes.where((n) => n.locked).map((n) => n.id).toSet();
        final reminders = await ReminderRepository(
          database,
          scheduler: const NoopReminderScheduler(),
        ).allEnabled();
        final visibleReminders = reminders
            .where((r) => !lockedIds.contains(r.noteId))
            .take(12)
            .map(
              (r) => {
                'id': r.id,
                'noteId': r.noteId,
                'title': r.title.trim().isEmpty ? 'Reminder' : r.title.trim(),
                'timeLabel': _formatReminderTime(r.snoozedUntil ?? r.fireAt),
                'repeat': r.repeat,
              },
            )
            .toList();
        await _bridge.saveWidgetData<String>(
          HomeWidgetKeys.upcomingReminders,
          jsonEncode(visibleReminders),
        );
        await _bridge.saveWidgetData<String>(
          HomeWidgetKeys.vaultStats,
          jsonEncode({
            'notesCount': candidates.length,
            'remindersCount': visibleReminders.length,
          }),
        );
      }

      await _bridge.updateWidget(
        androidName: androidProviderName,
        iOSName: iOSWidgetName,
      );
      await _bridge.updateWidget(androidName: androidQuickCaptureProviderName);
      await _bridge.updateWidget(androidName: androidRemindersProviderName);

      // Publish encrypted Glance widget snapshot (no-op if channel absent).
      final brightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
      await publishWidgetSnapshot(
        notes,
        brightness,
        database: database,
      );
    } catch (e) {
      // Safe no-op on unsupported desktop/test platforms without widget host.
    }
  }

  /// Whether the host launcher supports pinning widgets from inside the app.
  Future<bool> isPinWidgetSupported() async {
    if (kIsWeb) return false;
    try {
      return await _widgetsChannel.invokeMethod<bool>('isPinSupported') ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Requests the host launcher to pin [providerName] onto the home screen.
  Future<bool> requestPinWidget(String providerName) async {
    if (kIsWeb) return false;
    try {
      return await _widgetsChannel.invokeMethod<bool>(
            'requestPinWidget',
            {'provider': providerName},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static String _formatReminderTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = target.difference(today).inDays;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (diff == 0) return 'Today $hh:$mm';
    if (diff == 1) return 'Tomorrow $hh:$mm';
    if (diff < 0) return 'Overdue $hh:$mm';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, $hh:$mm';
  }

  /// Returns the note id currently selected for the widget, if any.
  Future<String?> selectedNoteId() async {
    try {
      return await _bridge.getWidgetData<String>(HomeWidgetKeys.selectedNoteId);
    } catch (_) {
      return null;
    }
  }

  /// Maps a widget launch URI (e.g. `nook://capture?type=text` or
  /// `nook://note/<id>`) to an in-app GoRouter route.
  static String? resolveRouteFromUri(Uri? uri) {
    if (uri == null || uri.scheme != 'nook') return null;
    if (uri.host == 'capture') {
      final type = uri.queryParameters['type'] ?? 'text';
      return '/note/new?type=$type';
    }
    if (uri.host == 'note' && uri.pathSegments.isNotEmpty) {
      return '/note/${uri.pathSegments.first}';
    }
    if (uri.host == 'notebook' && uri.pathSegments.isNotEmpty) {
      return '/notebooks/${uri.pathSegments.first}';
    }
    return null;
  }

  Future<Uri?> getInitialLaunchUri() =>
      _bridge.initiallyLaunchedFromHomeWidget();

  Stream<Uri?> get widgetClicks => _bridge.widgetClicked;

  static String _typeKey(NoteType type) => switch (type) {
        NoteType.text => 'text',
        NoteType.checklist => 'checklist',
        NoteType.doodle => 'doodle',
        NoteType.mixed => 'doodle',
      };
  static String _subtitleFor(Note note) {
    final plain = (note.plainText ?? '').trim();
    if (plain.isNotEmpty) {
      final firstLine = plain.split('\n').first.trim();
      if (firstLine.isNotEmpty) return firstLine;
    }
    return switch (note.type) {
      NoteType.checklist => 'Checklist',
      NoteType.doodle => 'Sketch',
      NoteType.mixed => 'Note',
      NoteType.text => 'Note',
    };
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (ref) => HomeWidgetService(),
);

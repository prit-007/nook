import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/repositories/attachment_repository.dart';
import '../../data/repositories/notebook_repository.dart';
import '../../data/repositories/reminder_repository.dart';
import '../../data/tables/attachments.dart';
import '../theme/note_theme.dart';

const MethodChannel _widgetSnapshotChannel =
    MethodChannel('com.nook/widget_snapshot');

/// Maximum number of notes included in a single widget snapshot.
const int kWidgetSnapshotMaxNotes = 50;

/// Publishes an encrypted-at-rest widget snapshot to Android via
/// `MethodChannel('com.nook/widget_snapshot')`.
///
/// Locked notes are strictly redacted before serialization so private titles,
/// timestamps, and doodle thumbnails never cross the platform channel.
Future<void> publishWidgetSnapshot(
  List<Note> notes,
  Brightness brightness, {
  AppDatabase? database,
  Map<String, String> thumbsByNoteId = const {},
  List<Reminder> reminders = const [],
  List<Notebook> notebooks = const [],
  DateTime? now,
}) async {
  if (kIsWeb) return;

  final resolvedThumbs = Map<String, String>.from(thumbsByNoteId);
  var resolvedReminders = reminders;
  var resolvedNotebooks = notebooks;

  if (database != null) {
    for (final note in notes) {
      if (note.locked || note.deleted || note.archived) continue;
      if (resolvedThumbs.containsKey(note.id)) continue;
      final attachments = await AttachmentRepository(database).getAllForNote(
        note.id,
      );
      final doodleThumb = attachments
          .where((a) => a.type == AttachmentType.doodleLayer)
          .map((a) => a.thumbnailPath)
          .whereType<String>()
          .where((p) => p.isNotEmpty)
          .firstOrNull;
      if (doodleThumb != null) {
        resolvedThumbs[note.id] = doodleThumb;
      } else if (note.coverImagePath != null &&
          note.coverImagePath!.isNotEmpty) {
        resolvedThumbs[note.id] = note.coverImagePath!;
      }
    }

    if (resolvedReminders.isEmpty) {
      resolvedReminders = await ReminderRepository(
        database,
        scheduler: const NoopReminderScheduler(),
      ).allEnabled();
    }
    if (resolvedNotebooks.isEmpty) {
      resolvedNotebooks = await NotebookRepository(database).getAllNotebooks();
    }
  }

  final payload = buildWidgetSnapshotPayload(
    notes: notes,
    brightness: brightness,
    thumbsByNoteId: resolvedThumbs,
    reminders: resolvedReminders,
    notebooks: resolvedNotebooks,
    now: now,
  );

  try {
    await _widgetSnapshotChannel.invokeMethod<void>(
      'write',
      jsonEncode(payload),
    );
  } on MissingPluginException {
    // No-op on non-Android platforms or unit tests without channel handler.
  } catch (_) {
    // Never crash note mutations if the widget host is unavailable.
  }
}

/// Builds the versioned JSON map consumed by Kotlin's `WidgetSnapshotStore`.
Map<String, Object?> buildWidgetSnapshotPayload({
  required List<Note> notes,
  required Brightness brightness,
  Map<String, String> thumbsByNoteId = const {},
  List<Reminder> reminders = const [],
  List<Notebook> notebooks = const [],
  DateTime? now,
}) {
  final referenceTime = now ?? DateTime.now();
  final visible = notes.where((n) => !n.deleted && !n.archived).toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });

  final lockedIds = notes.where((n) => n.locked).map((n) => n.id).toSet();
  final visibleReminders = reminders
      .where((r) => r.enabled && !lockedIds.contains(r.noteId))
      .toList()
    ..sort((a, b) =>
        (a.snoozedUntil ?? a.fireAt).compareTo(b.snoozedUntil ?? b.fireAt));

  final activeNotebooks = notebooks.where((nb) => !nb.deleted).take(4).toList();
  final lightDefault = noteSchemeForSeed(null, Brightness.light);
  final darkDefault = noteSchemeForSeed(null, Brightness.dark);

  return {
    'version': 1,
    'generatedAt': referenceTime.millisecondsSinceEpoch,
    'dockPalette': _paletteMap(lightDefault),
    'dockDarkPalette': _paletteMap(darkDefault),
    'notes': [
      for (final n in visible.take(kWidgetSnapshotMaxNotes))
        _cardFor(
          n,
          brightness,
          thumbPath: thumbsByNoteId[n.id],
          now: referenceTime,
        ),
    ],
    'reminders': [
      for (final r in visibleReminders.take(8))
        _reminderFor(r, now: referenceTime),
    ],
    'collections': [
      for (final nb in activeNotebooks)
        _collectionFor(
          nb,
          notes: visible,
          thumbsByNoteId: thumbsByNoteId,
          brightness: brightness,
        ),
    ],
    'today': _todayStats(notes, now: referenceTime),
  };
}

Map<String, Object?> _cardFor(
  Note n,
  Brightness brightness, {
  String? thumbPath,
  required DateTime now,
}) {
  final scheme = noteSchemeForSeed(n.colorSeed, brightness);
  final lightScheme = noteSchemeForSeed(n.colorSeed, Brightness.light);
  final darkScheme = noteSchemeForSeed(n.colorSeed, Brightness.dark);
  final warm = isWarmColor(scheme.primary);

  final trimmedTitle = n.title.trim();
  final safeTitle = n.locked
      ? 'Locked note'
      : (trimmedTitle.isEmpty ? 'Untitled' : trimmedTitle);
  final safeMeta =
      n.locked ? 'Locked' : _formatRelativeTime(n.updatedAt, now: now);

  return {
    'id': n.id,
    'title': safeTitle,
    'meta': safeMeta,
    'pinned': n.pinned,
    'locked': n.locked,
    'thumb': n.locked ? null : thumbPath,
    'warm': warm,
    'palette': _paletteMap(scheme),
    'lightPalette': _paletteMap(lightScheme),
    'darkPalette': _paletteMap(darkScheme),
  };
}

Map<String, Object?> _reminderFor(Reminder r, {required DateTime now}) {
  final due = r.snoozedUntil ?? r.fireAt;
  final title = r.title.trim().isEmpty ? 'Reminder' : r.title.trim();
  return {
    'id': r.id,
    'noteId': r.noteId,
    'title': title,
    'fireAtMs': due.millisecondsSinceEpoch,
    'timeLabel': _formatReminderLabel(due, now: now),
    'repeat': r.repeat,
  };
}

Map<String, Object?> _collectionFor(
  Notebook nb, {
  required List<Note> notes,
  required Map<String, String> thumbsByNoteId,
  required Brightness brightness,
}) {
  final inNotebook = notes.where((n) => n.notebookId == nb.id).toList();
  final firstThumb = inNotebook
      .where((n) => !n.locked)
      .map((n) => thumbsByNoteId[n.id])
      .whereType<String>()
      .where((p) => p.isNotEmpty)
      .firstOrNull;
  final scheme = noteSchemeForSeed(nb.colorSeed, brightness);
  final lightScheme = noteSchemeForSeed(nb.colorSeed, Brightness.light);
  final darkScheme = noteSchemeForSeed(nb.colorSeed, Brightness.dark);

  return {
    'id': nb.id,
    'name': nb.name.trim().isEmpty ? 'Notebook' : nb.name.trim(),
    'count': inNotebook.length,
    'thumb': firstThumb,
    'warm': isWarmColor(scheme.primary),
    'palette': _paletteMap(scheme),
    'lightPalette': _paletteMap(lightScheme),
    'darkPalette': _paletteMap(darkScheme),
  };
}

Map<String, Object?> _todayStats(List<Note> notes, {required DateTime now}) {
  final todayStart = DateTime(now.year, now.month, now.day);
  final weekCounts = List<int>.filled(7, 0);
  for (final n in notes) {
    if (n.deleted) continue;
    final noteDay =
        DateTime(n.updatedAt.year, n.updatedAt.month, n.updatedAt.day);
    final diff = todayStart.difference(noteDay).inDays;
    if (diff >= 0 && diff < 7) {
      weekCounts[6 - diff]++;
    }
  }
  return {
    'notesToday': weekCounts[6],
    'weekCounts': weekCounts,
  };
}

Map<String, int> _paletteMap(ColorScheme scheme) {
  int argb(Color c) => c.toARGB32().toSigned(32);
  return {
    'surface': argb(scheme.surfaceContainerHigh),
    'onSurface': argb(scheme.onSurface),
    'accent': argb(scheme.primary),
    'onAccent': argb(scheme.onPrimary),
  };
}

String _formatRelativeTime(DateTime updatedAt, {required DateTime now}) {
  final diff = now.difference(updatedAt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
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
  return '${months[updatedAt.month - 1]} ${updatedAt.day}';
}

String _formatReminderLabel(DateTime dt, {required DateTime now}) {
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

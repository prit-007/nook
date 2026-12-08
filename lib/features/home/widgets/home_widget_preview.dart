import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/platform/widget_note_preview.dart';
import '../../../core/theme/design_tokens.dart';

/// The five one-tap capture actions the home-screen widget offers.
enum WidgetCaptureAction { note, checklist, doodle, voice, reminder }

/// Visual description of a widget capture action.
class WidgetCaptureActionSpec {
  const WidgetCaptureActionSpec({
    required this.action,
    required this.label,
    required this.icon,
    required this.type,
  });

  final WidgetCaptureAction action;
  final String label;
  final List<List<dynamic>> icon;

  /// The capture type key shared with the native widget (`text`, `checklist`,
  /// `doodle`, `voice`, `reminder`).
  final String type;

  static const List<WidgetCaptureActionSpec> all = [
    WidgetCaptureActionSpec(
      action: WidgetCaptureAction.note,
      label: 'New note',
      icon: HugeIcons.strokeRoundedNote01,
      type: 'text',
    ),
    WidgetCaptureActionSpec(
      action: WidgetCaptureAction.checklist,
      label: 'New task list',
      icon: HugeIcons.strokeRoundedTask01,
      type: 'checklist',
    ),
    WidgetCaptureActionSpec(
      action: WidgetCaptureAction.doodle,
      label: 'New sketch',
      icon: HugeIcons.strokeRoundedBrush,
      type: 'doodle',
    ),
    WidgetCaptureActionSpec(
      action: WidgetCaptureAction.voice,
      label: 'New voice note',
      icon: HugeIcons.strokeRoundedVoice,
      type: 'voice',
    ),
    WidgetCaptureActionSpec(
      action: WidgetCaptureAction.reminder,
      label: 'New reminder',
      icon: HugeIcons.strokeRoundedAlarmClock,
      type: 'reminder',
    ),
  ];
}

/// Flutter mirror of the Android home-screen widget.
///
/// The native widget is a `RemoteViews` tree and therefore cannot be rendered
/// by `flutter_test`. This preview reproduces the same layout, palette and
/// typography so the visual expectations of the widget can be asserted (and
/// reviewed) inside the app's test suite.
class HomeWidgetPreview extends StatelessWidget {
  const HomeWidgetPreview({
    super.key,
    this.noteTitle,
    this.noteType = 'text',
    this.blocks = const [],
    this.onOpen,
    this.onCapture,
  });

  /// Title of the pinned note; `null` renders the empty state.
  final String? noteTitle;

  /// Capture type of the pinned note — drives the header badge.
  final String noteType;

  /// The read-only blocks of the pinned note.
  final List<WidgetBlock> blocks;

  final VoidCallback? onOpen;
  final ValueChanged<WidgetCaptureAction>? onCapture;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            NookWidgetColors.surfaceStart(brightness),
            NookWidgetColors.surfaceEnd(brightness),
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: NookWidgetColors.outline(brightness)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              noteTitle: noteTitle,
              noteType: noteType,
              brightness: brightness,
              onOpen: onOpen,
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              thickness: 1,
              color: NookWidgetColors.divider(brightness),
            ),
            _Body(blocks: blocks, brightness: brightness),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              thickness: 1,
              color: NookWidgetColors.divider(brightness),
            ),
            const SizedBox(height: 10),
            _CaptureRow(
              brightness: brightness,
              onCapture: onCapture,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.noteTitle,
    required this.noteType,
    required this.brightness,
    this.onOpen,
  });

  final String? noteTitle;
  final String noteType;
  final Brightness brightness;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final hasNote = noteTitle != null && noteTitle!.trim().isNotEmpty;
    final tint = NookWidgetColors.typeTint(noteType, brightness);
    final icon = WidgetCaptureActionSpec.all
        .firstWhere(
          (spec) => spec.type == noteType,
          orElse: () => WidgetCaptureActionSpec.all.first,
        )
        .icon;

    return Row(
      children: [
        HugeIcon(
          icon: icon,
          size: 20,
          color: hasNote ? tint : NookWidgetColors.accent(brightness),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            hasNote ? noteTitle! : 'No note selected',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: NookWidgetColors.onSurface(brightness),
            ),
          ),
        ),
        if (hasNote) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onOpen,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: NookWidgetColors.chipBackground(brightness),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                'Open',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: NookWidgetColors.accent(brightness),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.blocks, required this.brightness});

  final List<WidgetBlock> blocks;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Text(
          'Pin a note to see it here.\nTap a button below to capture a thought.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.35,
            color: NookWidgetColors.onSurfaceVariant(brightness),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 180),
      child: ListView.builder(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        itemCount: blocks.length,
        itemBuilder: (context, index) {
          final block = blocks[index];
          return switch (block.kind) {
            WidgetBlockKind.heading => Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Text(
                  block.text,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: NookWidgetColors.onSurface(brightness),
                  ),
                ),
              ),
            WidgetBlockKind.checklist => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: HugeIcon(
                        icon: block.checked
                            ? HugeIcons.strokeRoundedCheckmarkCircle01
                            : HugeIcons.strokeRoundedCircle,
                        size: 16,
                        color: block.checked
                            ? NookWidgetColors.typeTint('checklist', brightness)
                            : NookWidgetColors.onSurfaceVariant(brightness),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        block.text,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: block.checked
                              ? NookWidgetColors.onSurfaceVariant(brightness)
                              : NookWidgetColors.onSurface(brightness),
                          decoration: block.checked
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor:
                              NookWidgetColors.onSurfaceVariant(brightness),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            WidgetBlockKind.image || WidgetBlockKind.doodle => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 128,
                    alignment: Alignment.center,
                    color: NookWidgetColors.actionBackground(brightness),
                    child: HugeIcon(
                      icon: block.kind == WidgetBlockKind.doodle
                          ? HugeIcons.strokeRoundedBrush
                          : HugeIcons.strokeRoundedNote01,
                      size: 28,
                      color: NookWidgetColors.onSurfaceVariant(brightness),
                    ),
                  ),
                ),
              ),
            WidgetBlockKind.paragraph => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  block.text,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: NookWidgetColors.onSurfaceVariant(brightness),
                  ),
                ),
              ),
          };
        },
      ),
    );
  }
}

class _CaptureRow extends StatelessWidget {
  const _CaptureRow({required this.brightness, this.onCapture});

  final Brightness brightness;
  final ValueChanged<WidgetCaptureAction>? onCapture;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final spec in WidgetCaptureActionSpec.all) ...[
          Expanded(
            child: Tooltip(
              message: spec.label,
              child: GestureDetector(
                onTap: onCapture == null ? null : () => onCapture!(spec.action),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: NookWidgetColors.actionBackground(brightness),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: NookWidgetColors.actionStroke(brightness),
                    ),
                  ),
                  child: HugeIcon(
                    icon: spec.icon,
                    size: 18,
                    color: NookWidgetColors.typeTint(spec.type, brightness),
                  ),
                ),
              ),
            ),
          ),
          if (spec != WidgetCaptureActionSpec.all.last)
            const SizedBox(width: 8),
        ],
      ],
    );
  }
}

/// Visual mockup of the 4×1 Quick Capture Strip home-screen widget.
class QuickCaptureBarWidgetPreview extends StatelessWidget {
  const QuickCaptureBarWidgetPreview({
    super.key,
    this.onCapture,
  });

  final ValueChanged<WidgetCaptureAction>? onCapture;

  static const _shortLabels = {
    'text': 'Note',
    'checklist': 'Task',
    'doodle': 'Sketch',
    'voice': 'Voice',
    'reminder': 'Remind',
  };

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            NookWidgetColors.surfaceStart(brightness),
            NookWidgetColors.surfaceEnd(brightness),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: NookWidgetColors.outline(brightness)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            for (final spec in WidgetCaptureActionSpec.all) ...[
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap:
                      onCapture == null ? null : () => onCapture!(spec.action),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: NookWidgetColors.actionBackground(brightness),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: NookWidgetColors.actionStroke(brightness),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HugeIcon(
                          icon: spec.icon,
                          size: 18,
                          color: NookWidgetColors.typeTint(
                            spec.type,
                            brightness,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _shortLabels[spec.type] ?? spec.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: NookWidgetColors.onSurface(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (spec != WidgetCaptureActionSpec.all.last)
                const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }
}

/// Sample reminder row shown in [RemindersWidgetPreview].
class ReminderPreviewItem {
  const ReminderPreviewItem({
    required this.title,
    required this.timeLabel,
    this.repeat,
  });

  final String title;
  final String timeLabel;
  final String? repeat;
}

/// Visual mockup of the 3×2 Upcoming Reminders & Vault Stats widget.
class RemindersWidgetPreview extends StatelessWidget {
  const RemindersWidgetPreview({
    super.key,
    this.notesCount = 24,
    this.reminders = const [
      ReminderPreviewItem(
        title: 'Review trip packing list',
        timeLabel: 'Today 18:00',
      ),
      ReminderPreviewItem(
        title: 'Weekly vault backup',
        timeLabel: 'Tomorrow 09:00',
        repeat: 'weekly',
      ),
    ],
    this.onAddReminder,
  });

  final int notesCount;
  final List<ReminderPreviewItem> reminders;
  final VoidCallback? onAddReminder;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reminderTint = NookWidgetColors.typeTint('reminder', brightness);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            NookWidgetColors.surfaceStart(brightness),
            NookWidgetColors.surfaceEnd(brightness),
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: NookWidgetColors.outline(brightness)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedAlarmClock,
                  size: 18,
                  color: reminderTint,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upcoming Reminders',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: NookWidgetColors.onSurface(brightness),
                        ),
                      ),
                      Text(
                        '$notesCount notes · ${reminders.length} due',
                        style: TextStyle(
                          fontSize: 11,
                          color: NookWidgetColors.onSurfaceVariant(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onAddReminder,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: NookWidgetColors.chipBackground(brightness),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      '+ Add',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: NookWidgetColors.accent(brightness),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(
              height: 1,
              thickness: 1,
              color: NookWidgetColors.divider(brightness),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < reminders.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedAlarmClock,
                      size: 15,
                      color: reminderTint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reminders[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: NookWidgetColors.onSurface(brightness),
                            ),
                          ),
                          Text(
                            reminders[i].timeLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: reminderTint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (reminders[i].repeat != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: NookWidgetColors.chipBackground(brightness),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          reminders[i].repeat!,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: NookWidgetColors.accent(brightness),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (i < reminders.length - 1)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: NookWidgetColors.divider(brightness),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

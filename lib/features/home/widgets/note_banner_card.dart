import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/providers/database_provider.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/nook_tokens.dart';
import '../../../core/theme/note_theme.dart';
import '../../../data/database.dart';
import '../../../data/repositories/checklist_item_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/tag_repository.dart';
import '../../../data/tables/notes.dart';
import '../models/home_view_mode.dart';
import '../models/note_preview.dart';
import '../providers/note_card_metadata_provider.dart';
import 'card_tag_pill.dart';
import 'note_quick_actions_sheet.dart';

class NoteBannerCard extends ConsumerStatefulWidget {
  const NoteBannerCard({
    super.key,
    required this.note,
    this.onTap,
    this.onLongPress,
    this.onSelectNote,
    this.preloadedMetadata,
    this.density = HomeCardDensity.medium,
  });

  final Note note;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSelectNote;
  final NoteCardMetadata? preloadedMetadata;
  final HomeCardDensity density;

  @override
  ConsumerState<NoteBannerCard> createState() => _NoteBannerCardState();
}

class _NoteBannerCardState extends ConsumerState<NoteBannerCard> {
  bool _isPressed = false;
  List<ChecklistItem> _items = [];
  List<Tag> _tags = [];
  String? _notebookName;

  @override
  void initState() {
    super.initState();
    final meta = widget.preloadedMetadata;
    if (meta != null) {
      _items = meta.checklistItems;
      _tags = meta.tags;
      _notebookName = meta.notebookName;
    } else {
      if (widget.note.type == NoteType.checklist) _loadChecklist();
      _loadMetadata();
    }
  }

  @override
  void didUpdateWidget(covariant NoteBannerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.id != widget.note.id) {
      final meta = widget.preloadedMetadata;
      if (meta != null) {
        _items = meta.checklistItems;
        _tags = meta.tags;
        _notebookName = meta.notebookName;
      } else {
        if (widget.note.type == NoteType.checklist) _loadChecklist();
        _loadMetadata();
      }
    }
  }

  Future<void> _loadChecklist() async {
    final items = await ChecklistItemRepository(ref.read(databaseProvider))
        .getItems(widget.note.id);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _loadMetadata() async {
    final db = ref.read(databaseProvider);
    final tags = await TagRepository(db).getTagsForNote(widget.note.id);
    String? nbName;
    if (widget.note.notebookId != null) {
      final nb =
          await NotebookRepository(db).getNotebookById(widget.note.notebookId!);
      nbName = nb?.name;
    }
    if (mounted) {
      setState(() {
        _tags = tags;
        _notebookName = nbName;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bannerScheme = noteSchemeFor(context, widget.note.colorSeed);

    final vPad = switch (widget.density) {
      HomeCardDensity.compact => 14.0,
      HomeCardDensity.medium => 16.0,
      HomeCardDensity.large => 20.0,
    };
    final hPad = switch (widget.density) {
      HomeCardDensity.compact => 16.0,
      HomeCardDensity.medium => 18.0,
      HomeCardDensity.large => 22.0,
    };
    final previewMaxLines = switch (widget.density) {
      HomeCardDensity.compact => 1,
      HomeCardDensity.medium => 2,
      HomeCardDensity.large => 4,
    };

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress ??
          () {
            HapticFeedback.mediumImpact();
            NoteQuickActionsSheet.show(
              context,
              widget.note,
              onSelectNote: widget.onSelectNote,
            );
          },
      child: AnimatedScale(
        scale: _isPressed ? 0.98 : 1.0,
        duration: AppMotion.short2,
        curve: AppMotion.emphasizedDecelerate,
        child: Hero(
          tag: 'note-${widget.note.id}',
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: context.tokens.borderRadiusXxl,
                color: bannerScheme.primaryContainer,
              ),
              clipBehavior: Clip.hardEdge,
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: hPad,
                      vertical: vPad,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: bannerScheme.onPrimaryContainer
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _typeLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                  color: bannerScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (widget.note.locked) ...[
                              const SizedBox(width: 8),
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedLock,
                                size: 14,
                                color: bannerScheme.onPrimaryContainer
                                    .withValues(alpha: 0.6),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.note.title.isEmpty
                              ? 'Untitled'
                              : widget.note.title,
                          style: TextStyle(
                            fontSize: widget.density == HomeCardDensity.compact
                                ? 18
                                : 20,
                            fontWeight: FontWeight.bold,
                            color: bannerScheme.onPrimaryContainer,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.note.locked) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Locked note — unlock to view',
                            style: TextStyle(
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                              color: bannerScheme.onPrimaryContainer
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                        ] else if (widget.note.type == NoteType.checklist &&
                            _items.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _items
                                .take(previewMaxLines + 1)
                                .map((item) =>
                                    '${item.checked ? '✓' : '○'} ${item.itemText}')
                                .join('\n'),
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: bannerScheme.onPrimaryContainer
                                  .withValues(alpha: 0.75),
                            ),
                            maxLines: previewMaxLines + 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ] else ...[
                          Builder(
                            builder: (_) {
                              final bodyPreview = noteBodyPreview(widget.note);
                              if (bodyPreview.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  bodyPreview,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: bannerScheme.onPrimaryContainer
                                        .withValues(alpha: 0.7),
                                  ),
                                  maxLines: previewMaxLines,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            },
                          ),
                        ],
                        if (_tags.isNotEmpty || _notebookName != null) ...[
                          const SizedBox(height: 8),
                          _metadataRow(bannerScheme),
                        ],
                      ],
                    ),
                  ),
                  if (widget.note.pinned)
                    Positioned(
                      top: 16,
                      right: 16,
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedPin,
                        size: 18,
                        color: bannerScheme.onPrimaryContainer
                            .withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _typeLabel => switch (widget.note.type) {
        NoteType.checklist => 'Checklist',
        NoteType.doodle => 'Doodle',
        NoteType.mixed => 'Mixed',
        NoteType.text => 'Note',
      };

  Widget _metadataRow(ColorScheme scheme) {
    return Row(
      children: [
        if (_notebookName != null) ...[
          HugeIcon(
            icon: HugeIcons.strokeRoundedFolder01,
            size: 10,
            color: scheme.onPrimaryContainer.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              _notebookName!,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        if (_tags.isNotEmpty) ...[
          if (_notebookName != null) const SizedBox(width: 6),
          Flexible(
            child: Wrap(
              spacing: 3,
              runSpacing: 2,
              children: [
                ..._tags.take(2).map((tag) => CardTagPill(
                      label: tag.name,
                      colorSeed: tag.colorSeed,
                    )),
                if (_tags.length > 2)
                  CardTagOverflowPill(count: _tags.length - 2),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

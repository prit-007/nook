import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/cache/thumbnail_cache.dart';
import '../../../core/providers/database_provider.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/nook_tokens.dart';
import '../../../core/theme/note_theme.dart';
import '../../../data/database.dart';
import '../../../data/repositories/attachment_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/tag_repository.dart';
import '../../../data/tables/attachments.dart';
import '../../../data/tables/notes.dart';
import '../models/home_view_mode.dart';
import '../providers/note_card_metadata_provider.dart';
import 'card_tag_pill.dart';
import 'note_quick_actions_sheet.dart';

/// Split-view card for doodle notes with theme awareness and gesture feedback.
class NoteDoodleCard extends ConsumerStatefulWidget {
  const NoteDoodleCard({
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
  ConsumerState<NoteDoodleCard> createState() => _NoteDoodleCardState();
}

class _NoteDoodleCardState extends ConsumerState<NoteDoodleCard> {
  bool _isPressed = false;
  String? _thumbnailPath;
  List<Tag> _tags = [];
  String? _notebookName;

  bool get _hasColor =>
      widget.note.colorSeed != null && widget.note.colorSeed!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final meta = widget.preloadedMetadata;
    if (meta != null) {
      _thumbnailPath = meta.thumbnailPath;
      _tags = meta.tags;
      _notebookName = meta.notebookName;
    } else {
      _loadThumbnail();
      _loadMetadata();
    }
  }

  @override
  void didUpdateWidget(covariant NoteDoodleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.id != widget.note.id) {
      final meta = widget.preloadedMetadata;
      if (meta != null) {
        _thumbnailPath = meta.thumbnailPath;
        _tags = meta.tags;
        _notebookName = meta.notebookName;
      } else {
        _loadThumbnail();
        _loadMetadata();
      }
    }
  }

  Future<void> _loadThumbnail() async {
    final db = ref.read(databaseProvider);
    final attachments =
        await AttachmentRepository(db).getAllForNote(widget.note.id);
    if (!mounted) return;
    final doodleAttachment = attachments
        .where((a) => a.type == AttachmentType.doodleLayer)
        .firstOrNull;
    if (mounted) {
      setState(() {
        _thumbnailPath = doodleAttachment?.thumbnailPath;
      });
    }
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
    final cardScheme = noteSchemeFor(context, widget.note.colorSeed);

    final doodleHeight = switch (widget.density) {
      HomeCardDensity.compact => 112.0,
      HomeCardDensity.medium => 132.0,
      HomeCardDensity.large => 156.0,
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
        scale: _isPressed ? 0.97 : 1.0,
        duration: AppMotion.short2,
        curve: AppMotion.emphasizedDecelerate,
        child: Hero(
          tag: 'note-${widget.note.id}',
          child: Material(
            color: Colors.transparent,
            child: Container(
              height: doodleHeight,
              decoration: BoxDecoration(
                color: _hasColor
                    ? Color.alphaBlend(
                        cardScheme.primaryContainer.withValues(alpha: 0.08),
                        cardScheme.surfaceContainerLow,
                      )
                    : cardScheme.surfaceContainerLow,
                borderRadius: context.tokens.borderRadiusXl,
              ),
              clipBehavior: Clip.hardEdge,
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedDrawingMode,
                                size: 15,
                                color: cardScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                widget.note.type == NoteType.mixed
                                    ? 'Mixed note'
                                    : 'Doodle',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: cardScheme.primary,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Flexible(
                            child: Text(
                              widget.note.title.isEmpty
                                  ? 'Untitled doodle'
                                  : widget.note.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: cardScheme.onSurface,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.note.pinned) ...[
                            const SizedBox(height: 6),
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedPin,
                              size: 14,
                              color: cardScheme.primary,
                            ),
                          ],
                          if (_tags.isNotEmpty || _notebookName != null) ...[
                            const SizedBox(height: 6),
                            _metadataRow(cardScheme),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: _buildThumbnail(cardScheme),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(ColorScheme cardScheme) {
    if (widget.note.locked) {
      return Container(
        decoration: BoxDecoration(
          color: cardScheme.primaryContainer,
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(24),
          ),
        ),
        child: Center(
          child: HugeIcon(
            icon: HugeIcons.strokeRoundedLock,
            size: 36,
            color: cardScheme.onPrimaryContainer.withValues(alpha: 0.7),
          ),
        ),
      );
    }
    if (_thumbnailPath != null && File(_thumbnailPath!).existsSync()) {
      return ClipRRect(
        borderRadius: const BorderRadius.horizontal(
          right: Radius.circular(24),
        ),
        child: ThumbnailCache.instance.buildThumbnail(
          filePath: _thumbnailPath!,
          fit: BoxFit.cover,
          errorWidget: _fallbackIcon(cardScheme),
        ),
      );
    }
    return _fallbackIcon(cardScheme);
  }

  Widget _fallbackIcon(ColorScheme cardScheme) {
    return Container(
      decoration: BoxDecoration(
        color: cardScheme.primaryContainer,
        borderRadius: const BorderRadius.horizontal(
          right: Radius.circular(24),
        ),
      ),
      child: Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedPenTool01,
          size: 40,
          color: cardScheme.onPrimaryContainer.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  Widget _metadataRow(ColorScheme scheme) {
    return Row(
      children: [
        if (_notebookName != null) ...[
          HugeIcon(
            icon: HugeIcons.strokeRoundedFolder01,
            size: 12,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              _notebookName!,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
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

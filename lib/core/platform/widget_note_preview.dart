import 'dart:convert';

import '../../data/database.dart';
import '../../data/repositories/attachment_repository.dart';
import '../../data/repositories/checklist_item_repository.dart';
import '../../data/tables/attachments.dart';
import '../../data/tables/notes.dart';

/// Kinds of blocks the home-screen widget can render.
enum WidgetBlockKind { heading, paragraph, checklist, image, doodle }

/// A single read-only block inside the widget's scrollable list.
class WidgetBlock {
  const WidgetBlock({
    required this.kind,
    this.text = '',
    this.checked = false,
    this.path,
    this.level = 1,
  });

  final WidgetBlockKind kind;
  final String text;
  final bool checked;

  /// Absolute on-disk path of the image or doodle thumbnail.
  final String? path;

  /// Heading level (1–3).
  final int level;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'kind': kind.name,
        'text': text,
        'checked': checked,
        if (path != null) 'path': path,
        'level': level,
      };

  static WidgetBlock? fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String? ?? 'paragraph';
    final kind = WidgetBlockKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => WidgetBlockKind.paragraph,
    );
    return WidgetBlock(
      kind: kind,
      text: json['text'] as String? ?? '',
      checked: json['checked'] as bool? ?? false,
      path: json['path'] as String?,
      level: json['level'] as int? ?? 1,
    );
  }
}

/// Builds the flat, read-only block list the Android widget renders.
///
/// The widget supports every note kind Nook has:
///  - document notes → headings, paragraphs, lists, quotes, code, images and
///    doodle thumbnails,
///  - checklist notes → the checklist rows with their checked state.
class WidgetNotePreviewBuilder {
  const WidgetNotePreviewBuilder();

  /// Maximum number of blocks kept per note so the widget payload stays small.
  static const int maxBlocks = 60;

  /// Maximum number of characters kept per text block.
  static const int maxTextLength = 600;

  Future<List<WidgetBlock>> build({
    required AppDatabase db,
    required Note note,
  }) async {
    final attachments = await AttachmentRepository(db).getAllForNote(note.id);
    final byId = <String, Attachment>{
      for (final attachment in attachments) attachment.id: attachment,
    };

    if (note.type == NoteType.checklist) {
      return _checklistBlocks(db, note);
    }

    final blocks = <WidgetBlock>[];
    final delta = note.deltaContent;
    if (delta != null && delta.isNotEmpty) {
      try {
        final decoded = jsonDecode(delta);
        final root = decoded is Map ? decoded['document'] : null;
        final children = root is Map ? root['children'] : null;
        if (children is List) {
          for (final node in children) {
            if (node is! Map) continue;
            blocks.addAll(_nodeBlocks(node, byId));
          }
        }
      } catch (_) {
        blocks.clear();
      }
    }

    if (blocks.isEmpty) {
      final plain = (note.plainText ?? '').trim();
      if (plain.isNotEmpty) {
        for (final line in plain.split('\n')) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          blocks
              .add(WidgetBlock(kind: WidgetBlockKind.paragraph, text: trimmed));
        }
      }
    }

    // Images and doodles that are not part of the document still deserve a
    // row so "all kinds of note data" shows up in the widget.
    final referenced =
        blocks.where((b) => b.path != null).map((b) => b.path).toSet();
    for (final attachment in attachments) {
      if (attachment.deleted) continue;
      final candidate = attachment.type == AttachmentType.doodleLayer
          ? (attachment.thumbnailPath ?? attachment.filePath)
          : attachment.thumbnailPath ?? attachment.filePath;
      if (candidate.isEmpty || referenced.contains(candidate)) continue;
      blocks.add(
        WidgetBlock(
          kind: attachment.type == AttachmentType.doodleLayer
              ? WidgetBlockKind.doodle
              : WidgetBlockKind.image,
          path: candidate,
        ),
      );
    }

    return blocks.take(maxBlocks).toList();
  }

  Future<List<WidgetBlock>> _checklistBlocks(AppDatabase db, Note note) async {
    final items = await ChecklistItemRepository(db).getItems(note.id);
    final sorted = List<ChecklistItem>.from(items)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return sorted
        .take(maxBlocks)
        .map(
          (item) => WidgetBlock(
            kind: WidgetBlockKind.checklist,
            text: item.itemText,
            checked: item.checked,
          ),
        )
        .toList();
  }

  List<WidgetBlock> _nodeBlocks(
    Map<dynamic, dynamic> node,
    Map<String, Attachment> byId,
  ) {
    final type = node['type'] as String? ?? 'paragraph';
    final data = (node['data'] as Map?) ?? const <dynamic, dynamic>{};
    final rawDelta = data['delta'] ?? node['delta'];
    final text = _truncate(_deltaPlain(rawDelta));

    switch (type) {
      case 'heading':
        final level = (data['level'] as int?) ?? 1;
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(
            kind: WidgetBlockKind.heading,
            text: text,
            level: level.clamp(1, 3),
          ),
        ];

      case 'bulleted_list':
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(kind: WidgetBlockKind.paragraph, text: '•  $text'),
        ];

      case 'numbered_list':
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(kind: WidgetBlockKind.paragraph, text: '–  $text'),
        ];

      case 'todo_list':
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(
            kind: WidgetBlockKind.checklist,
            text: text,
            checked: data['checked'] == true,
          ),
        ];

      case 'quote':
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(kind: WidgetBlockKind.paragraph, text: '“$text”'),
        ];

      case 'code':
        if (text.isEmpty) return const [];
        return [
          WidgetBlock(kind: WidgetBlockKind.paragraph, text: text),
        ];

      case 'divider':
        return const [];

      case 'doodle':
      case 'image':
        final attachmentId =
            (data['attachmentId'] ?? data['attachment_id']) as String?;
        final attachment = attachmentId == null ? null : byId[attachmentId];
        final path = attachment != null
            ? (attachment.type == AttachmentType.doodleLayer
                ? (attachment.thumbnailPath ?? attachment.filePath)
                : (attachment.thumbnailPath ?? attachment.filePath))
            : _fallbackMediaPath(data, type);
        if (path == null || path.isEmpty) {
          return [
            WidgetBlock(
              kind: WidgetBlockKind.paragraph,
              text: type == 'doodle' ? 'Sketch' : 'Image',
            ),
          ];
        }
        return [
          WidgetBlock(
            kind: type == 'doodle'
                ? WidgetBlockKind.doodle
                : WidgetBlockKind.image,
            path: path,
          ),
        ];

      default:
        if (text.isEmpty) return const [];
        return [WidgetBlock(kind: WidgetBlockKind.paragraph, text: text)];
    }
  }

  String? _fallbackMediaPath(Map<dynamic, dynamic> data, String type) {
    if (type == 'doodle') {
      final thumb = data['thumbnail_path'] ?? data['thumbnailPath'];
      if (thumb is String && thumb.isNotEmpty) return thumb;
      return null;
    }
    final url = data['url'];
    if (url is String && url.isNotEmpty && !url.startsWith('http')) return url;
    return null;
  }

  String _deltaPlain(dynamic delta) {
    if (delta is! List) return '';
    final buffer = StringBuffer();
    for (final op in delta) {
      if (op is Map && op['insert'] is String) {
        buffer.write(op['insert'] as String);
      }
    }
    return buffer.toString().trim();
  }

  String _truncate(String value) {
    if (value.length <= maxTextLength) return value;
    return '${value.substring(0, maxTextLength)}…';
  }
}

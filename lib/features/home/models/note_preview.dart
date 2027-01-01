import '../../../data/database.dart';

/// Extracts the body preview text for a [note] card, stripping a duplicated
/// leading title line when [Note.plainText] begins with [Note.title].
///
/// `EditorAutosaveController` derives `Note.title` from the first line of
/// `plainText` while keeping the full document text in `plainText` for FTS5
/// search. Cards that already render `note.title` in a header should use this
/// helper so the title is not repeated at the top of the preview.
String noteBodyPreview(Note note) {
  final plain = (note.plainText ?? '').trim();
  if (plain.isEmpty) return '';

  final title = note.title.trim();
  if (title.isEmpty) return plain;

  final firstNewline = plain.indexOf('\n');
  if (firstNewline == -1) {
    return plain == title ? '' : plain;
  }

  final firstLine = plain.substring(0, firstNewline).trim();
  if (firstLine == title) {
    return plain.substring(firstNewline + 1).trim();
  }

  return plain;
}

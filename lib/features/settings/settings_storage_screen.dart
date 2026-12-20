import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers/database_provider.dart';
import '../../core/providers/talker_provider.dart';
import '../../core/providers/trash_retention_provider.dart';
import '../../core/widgets/dock_safe_area.dart';
import '../../core/widgets/safe_back_button.dart';
import '../../data/repositories/attachment_repository.dart';
import '../../data/repositories/checklist_item_repository.dart';
import '../../data/repositories/notebook_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../features/editor/markdown_import.dart';
import '../../features/exports/exports_directory.dart';
import '../importers/import_dialog.dart';
import 'providers/vault_stats_provider.dart';
import 'widgets/bulk_export.dart';
import 'widgets/export_handler.dart';
import 'widgets/import_handler.dart';

/// Storage & Backup: live vault usage, `.nook` export + share, and import.
class SettingsStorageScreen extends ConsumerStatefulWidget {
  const SettingsStorageScreen({super.key});

  @override
  ConsumerState<SettingsStorageScreen> createState() =>
      _SettingsStorageScreenState();
}

class _SettingsStorageScreenState extends ConsumerState<SettingsStorageScreen> {
  bool _exporting = false;
  bool _importing = false;
  bool _importingMarkdown = false;
  bool _exportingBulk = false;
  String? _resultMessage;

  Future<void> _exportVault() async {
    if (_exporting || _importing) return;
    nookLog(NookLogKey.database, 'Export started', LogLevel.debug);
    setState(() {
      _exporting = true;
      _resultMessage = null;
    });

    try {
      final db = ref.read(databaseProvider);
      final exportsDir = await ExportsDirectory.resolve();
      final path = await NookExporter(
        noteRepository: NoteRepository(db),
        checklistItemRepository: ChecklistItemRepository(db),
        attachmentRepository: AttachmentRepository(db),
        notebookRepository: NotebookRepository(db),
        outputDirectory: Directory(exportsDir.path),
      ).exportAll();

      if (!mounted) return;
      nookLog(NookLogKey.database, 'Export completed: $path', LogLevel.info);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vault exported')),
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: 'Nook vault export',
        ),
      );
    } catch (e) {
      nookLog(NookLogKey.database, 'Export failed: $e', LogLevel.error);
      if (mounted) {
        setState(() => _resultMessage = 'Export failed: $e');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _importVault() async {
    if (_importing || _exporting) return;
    setState(() {
      _importing = true;
      _resultMessage = null;
    });

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['nook'],
      );
      final path = picked?.files.single.path;
      if (path == null) return;

      final confirmed = await _confirmImport();
      if (confirmed != true) return;

      final db = ref.read(databaseProvider);
      final result = await NookImporter(database: db).importFrom(File(path));

      if (!mounted) return;
      nookLog(
        NookLogKey.database,
        'Import completed: ${result.notesImported} notes, '
        '${result.attachmentsRestored} attachments',
        LogLevel.info,
      );
      setState(() {
        _resultMessage = result.error ??
            'Imported ${result.notesImported} '
                'note${result.notesImported == 1 ? '' : 's'}'
                '${result.duplicateNotes > 0 ? ' (${result.duplicateNotes} '
                    'kept as copies)' : ''}'
                ' \u00b7 ${result.attachmentsRestored} '
                'attachment${result.attachmentsRestored == 1 ? '' : 's'} '
                'restored'
                '${result.notebooksRestored > 0 ? ' \u00b7 '
                    '${result.notebooksRestored} '
                    'notebook${result.notebooksRestored == 1 ? '' : 's'} '
                    'created' : ''}';
      });
    } catch (e) {
      nookLog(NookLogKey.database, 'Import failed: $e', LogLevel.error);
      if (mounted) {
        setState(() => _resultMessage = 'Import failed: $e');
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<bool?> _confirmImport() {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import vault?'),
        content: const Text(
          'Imported notes never overwrite existing data — any note whose id '
          'already exists on this device is imported as a new copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  Future<void> _importMarkdown() async {
    if (_importing || _exporting || _importingMarkdown) return;
    setState(() {
      _importingMarkdown = true;
      _resultMessage = null;
    });
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown'],
        allowMultiple: true,
      );
      if (picked == null || picked.files.isEmpty) {
        if (mounted) setState(() => _importingMarkdown = false);
        return;
      }
      final files = [
        for (final f in picked.files)
          if (f.path != null) File(f.path!),
      ];
      final db = ref.read(databaseProvider);
      final result =
          await MarkdownImporter(NoteRepository(db)).importFiles(files);
      if (!mounted) return;
      setState(() {
        _resultMessage = result.error ??
            'Imported ${result.notesImported} markdown '
                'note${result.notesImported == 1 ? '' : 's'}';
      });
    } catch (e) {
      nookLog(
          NookLogKey.database, 'Markdown import failed: $e', LogLevel.error);
      if (mounted) {
        setState(() => _resultMessage = 'Markdown import failed: $e');
      }
    } finally {
      if (mounted) setState(() => _importingMarkdown = false);
    }
  }

  Future<void> _pickTrashRetention(BuildContext context) async {
    final pref = ref.read(trashRetentionProvider);
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Bin auto-purge retention'),
        children: [
          for (final days in kTrashRetentionOptions)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, days),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      days <= 0
                          ? 'Never (keep indefinitely)'
                          : '$days days${days == 30 ? ' (default)' : ''}',
                    ),
                  ),
                  if (pref.days == days)
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedTick02,
                      size: 18,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null) {
      await pref.setDays(selected);
    }
  }

  Future<void> _exportBulk(BulkExportFormat format) async {
    if (_exporting || _importing || _importingMarkdown || _exportingBulk) {
      return;
    }
    setState(() {
      _exportingBulk = true;
      _resultMessage = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final exportsDir = await ExportsDirectory.resolve();
      final path = await BulkExporter(
        noteRepository: NoteRepository(db),
        checklistItemRepository: ChecklistItemRepository(db),
        attachmentRepository: AttachmentRepository(db),
        outputDirectory: Directory(exportsDir.path),
      ).exportAll(format);
      if (!mounted) return;
      setState(() {
        _resultMessage = 'Exported ${format.name} archive';
      });
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: 'Nook ${format.name} export',
        ),
      );
    } catch (e) {
      nookLog(
        NookLogKey.database,
        'Bulk export failed: $e',
        LogLevel.error,
      );
      if (mounted) {
        setState(() => _resultMessage = 'Export failed: $e');
      }
    } finally {
      if (mounted) setState(() => _exportingBulk = false);
    }
  }

  Future<void> _chooseBulkFormat() async {
    final format = await showDialog<BulkExportFormat>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export all notes'),
        content: const Text('Choose a format for the zip archive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, BulkExportFormat.markdown),
            child: const Text('Markdown'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, BulkExportFormat.html),
            child: const Text('HTML'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, BulkExportFormat.pdf),
            child: const Text('PDF'),
          ),
        ],
      ),
    );
    if (format != null) {
      await _exportBulk(format);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stats = ref.watch(vaultStatsProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: const SafeBackButton(fallbackRoute: '/settings'),
        title: const Text(
          'Storage & Backup',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          DockSafeArea.bottomOf(context) + 16,
        ),
        children: [
          const _SectionHeader(title: 'Vault Usage'),
          const SizedBox(height: 8),
          _GlassCard(
            child: stats.maybeWhen(
              orElse: () => const SizedBox.shrink(),
              loading: () => const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Could not measure vault usage.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              data: (s) => Column(
                children: [
                  _StatRow(
                    icon: HugeIcons.strokeRoundedFile01,
                    label: 'Notes',
                    value: '${s.noteCount}',
                  ),
                  const Divider(height: 24),
                  _StatRow(
                    icon: HugeIcons.strokeRoundedImage01,
                    label: 'Attachments',
                    value: '${s.attachmentCount}',
                  ),
                  const Divider(height: 24),
                  _StatRow(
                    icon: HugeIcons.strokeRoundedDatabase,
                    label: 'Database',
                    value: formatBytes(s.dbBytes),
                  ),
                  const Divider(height: 24),
                  _StatRow(
                    icon: HugeIcons.strokeRoundedBrush,
                    label: 'Media & doodles',
                    value: formatBytes(s.mediaBytes),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          const _SectionHeader(title: 'Backup'),
          const SizedBox(height: 8),
          _GlassCard(
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _exportVault();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _exporting
                                ? Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  )
                                : HugeIcon(
                                    icon: HugeIcons.strokeRoundedUpload01,
                                    size: 20,
                                    color: scheme.onPrimaryContainer,
                                  ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _exporting
                                      ? 'Packaging your vault\u2026'
                                      : 'Export Vault',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Human-readable markdown + lossless '
                                  'JSON in a .nook zip, shared wherever '
                                  'you like.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _importVault();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _importing
                                ? Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  )
                                : HugeIcon(
                                    icon: HugeIcons.strokeRoundedDownload01,
                                    size: 20,
                                    color: scheme.onPrimaryContainer,
                                  ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _importing
                                      ? 'Restoring vault\u2026'
                                      : 'Import .nook',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Restore a backup. Existing notes are '
                                  'never overwritten — id collisions '
                                  'become copies.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      context.push('/settings/exports');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedFolder01,
                              size: 20,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Manage exports',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Open, share, or delete vaults, zips, HTML, '
                                  'and note PNGs',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _chooseBulkFormat();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _exportingBulk
                                ? Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: scheme.onTertiaryContainer,
                                    ),
                                  )
                                : HugeIcon(
                                    icon: HugeIcons.strokeRoundedDownload01,
                                    size: 20,
                                    color: scheme.onTertiaryContainer,
                                  ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _exportingBulk
                                      ? 'Exporting notes\u2026'
                                      : 'Export all notes',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Markdown, HTML, or PDF zip of every live note. '
                                  'Soft-deleted notes are excluded.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _importMarkdown();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _importingMarkdown
                                ? Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  )
                                : HugeIcon(
                                    icon: HugeIcons.strokeRoundedFile01,
                                    size: 20,
                                    color: scheme.onSecondaryContainer,
                                  ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _importingMarkdown
                                      ? 'Importing markdown\u2026'
                                      : 'Import Markdown',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Bring in .md files from Obsidian, Keep, or '
                                  'any editor. New notes are always created — '
                                  'existing data is never overwritten.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      showImportNotesSheet(context, ref);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedExchange01,
                              size: 20,
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Import from other apps',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Migrate from Google Keep, Evernote, Notesnook, or plain text.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _pickTrashRetention(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedDelete01,
                              size: 20,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Bin auto-purge retention',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ref.watch(trashRetentionProvider).label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_resultMessage != null) ...[
            const SizedBox(height: 20),
            _ResultBanner(message: _resultMessage!),
          ],
          const SizedBox(height: 48),
        ],
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final failed = message.startsWith('Import failed') ||
        message.startsWith('Export failed');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (failed ? scheme.errorContainer : scheme.secondaryContainer)
            .withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HugeIcon(
            icon: failed
                ? HugeIcons.strokeRoundedAlert01
                : HugeIcons.strokeRoundedCheckmarkCircle01,
            size: 20,
            color:
                failed ? scheme.onErrorContainer : scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: failed
                    ? scheme.onErrorContainer
                    : scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final dynamic icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          HugeIcon(icon: icon, size: 18, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: scheme.primary,
        ),
      ),
    );
  }
}

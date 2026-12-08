import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/database_provider.dart';
import '../../../core/platform/local_reminder_scheduler.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/widgets/semantics.dart';
import '../../../data/database.dart';
import '../../../data/repositories/attachment_repository.dart';
import '../../../data/repositories/checklist_item_repository.dart';
import '../../../data/repositories/note_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/tag_repository.dart';
import '../../../data/repositories/template_repository.dart';
import '../../../core/theme/note_theme_scope.dart';
import '../../security/vault_password_dialog.dart';
import '../../settings/widgets/bulk_export.dart';
import 'note_link_picker.dart';
import 'note_reminders_sheet.dart';

/// Combined bottom sheet for note options: notebook, tags, and color.
class NoteOptionsSheet extends ConsumerStatefulWidget {
  const NoteOptionsSheet({
    super.key,
    required this.noteId,
    this.currentNotebookId,
    this.currentColorSeed,
    this.currentlyLocked = false,
    this.currentFontStyle,
    this.currentReadOnly,
    this.onNotebookChanged,
    this.onTagsChanged,
    this.onColorChanged,
    this.onFontStyleChanged,
    this.onReadOnlyChanged,
    this.onLockedChanged,
  });

  final String noteId;
  final String? currentNotebookId;
  final String? currentColorSeed;
  final NoteFontStyle? currentFontStyle;
  final bool? currentReadOnly;
  final bool currentlyLocked;
  final ValueChanged<String?>? onNotebookChanged;
  final ValueChanged<List<String>>? onTagsChanged;
  final ValueChanged<String?>? onColorChanged;
  final ValueChanged<NoteFontStyle>? onFontStyleChanged;
  final ValueChanged<bool>? onReadOnlyChanged;
  final ValueChanged<bool>? onLockedChanged;

  static Future<void> show(
    BuildContext context, {
    required String noteId,
    String? currentNotebookId,
    String? currentColorSeed,
    NoteFontStyle? currentFontStyle,
    bool? currentReadOnly,
    bool currentlyLocked = false,
    ValueChanged<String?>? onNotebookChanged,
    ValueChanged<List<String>>? onTagsChanged,
    ValueChanged<String?>? onColorChanged,
    ValueChanged<NoteFontStyle>? onFontStyleChanged,
    ValueChanged<bool>? onReadOnlyChanged,
    ValueChanged<bool>? onLockedChanged,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => NoteOptionsSheet(
        noteId: noteId,
        currentNotebookId: currentNotebookId,
        currentColorSeed: currentColorSeed,
        currentFontStyle: currentFontStyle,
        currentReadOnly: currentReadOnly,
        currentlyLocked: currentlyLocked,
        onNotebookChanged: onNotebookChanged,
        onTagsChanged: onTagsChanged,
        onColorChanged: onColorChanged,
        onFontStyleChanged: onFontStyleChanged,
        onReadOnlyChanged: onReadOnlyChanged,
        onLockedChanged: onLockedChanged,
      ),
    );
  }

  @override
  ConsumerState<NoteOptionsSheet> createState() => _NoteOptionsSheetState();
}

class _NoteOptionsSheetState extends ConsumerState<NoteOptionsSheet> {
  String? _selectedNotebookId;
  String? _selectedColorSeed;
  NoteFontStyle _selectedFontStyle = NoteFontStyle.auto;
  bool _isReadOnly = false;
  List<String> _selectedTagIds = [];
  List<Notebook> _notebooks = [];
  List<Tag> _tags = [];
  bool _loading = true;
  late bool _isLocked;

  // Inline notebook creation state
  bool _showingNotebookForm = false;
  final _notebookNameController = TextEditingController();
  String _newNotebookColor = '#6750A4';
  ScrollController? _sheetScrollController;

  // Inline tag creation state
  bool _showingTagForm = false;
  final _tagNameController = TextEditingController();
  String _newTagColor = '#2196F3';

  @override
  void initState() {
    super.initState();
    _selectedNotebookId = widget.currentNotebookId;
    _selectedColorSeed = widget.currentColorSeed;
    _selectedFontStyle = widget.currentFontStyle ?? NoteFontStyle.auto;
    _isReadOnly = widget.currentReadOnly ?? false;
    _isLocked = widget.currentlyLocked;
    _load();
  }

  @override
  void dispose() {
    _notebookNameController.dispose();
    _tagNameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final nbRepo = NotebookRepository(db);
    final tagRepo = TagRepository(db);

    final notebooks = await nbRepo.getAllNotebooks();
    final tags = await tagRepo.getAllTags();
    final noteTags = await tagRepo.getTagsForNote(widget.noteId);

    if (mounted) {
      setState(() {
        _notebooks = notebooks;
        _tags = tags;
        _selectedTagIds = noteTags.map((t) => t.id).toList();
        _loading = false;
      });
    }
  }

  void _selectNotebook(String? id) {
    setState(() => _selectedNotebookId = id);
    widget.onNotebookChanged?.call(id);
  }

  void _toggleTag(String tagId) {
    setState(() {
      if (_selectedTagIds.contains(tagId)) {
        _selectedTagIds.remove(tagId);
      } else {
        _selectedTagIds.add(tagId);
      }
    });
    widget.onTagsChanged?.call(_selectedTagIds);
  }

  Future<void> _createNotebook() async {
    final name = _notebookNameController.text.trim();
    if (name.isEmpty) return;

    final db = ref.read(databaseProvider);
    final repo = NotebookRepository(db);
    final nb = await repo.createNotebook(
      name: name,
      colorSeed: _newNotebookColor,
    );
    _notebookNameController.clear();
    if (!mounted) return;
    setState(() {
      _showingNotebookForm = false;
      _selectedNotebookId = nb.id;
    });
    widget.onNotebookChanged?.call(nb.id);
    await _load();
    if (!mounted) return;
    // Form collapse shrinks the ListView; keep the notebook list on screen.
    await _ensureNotebookSectionVisible();
  }

  Future<void> _ensureNotebookSectionVisible() async {
    // ListView does not build children far above the viewport. After the
    // inline form collapses the sheet content shrinks, so scroll back to the
    // top (where the notebook section lives, under the color picker) without
    // touching a BuildContext after the async gaps.
    final sc = _sheetScrollController;
    if (sc == null || !sc.hasClients || !mounted) return;
    await sc.animateTo(
      sc.position.minScrollExtent,
      duration: AppMotion.short4,
      curve: AppMotion.standardDecelerate,
    );
  }

  Future<void> _shareSingleNote(BulkExportFormat format) async {
    final db = ref.read(databaseProvider);
    final note = await NoteRepository(db).getNoteById(widget.noteId);
    if (!mounted || note == null) return;
    if (note.locked) {
      final ok = await ensureVaultUnlocked(
        context,
        ref,
        reason: 'This note is locked — enter your vault password to share',
      );
      if (!ok || !mounted) return;
    }
    try {
      final exporter = BulkExporter(
        noteRepository: NoteRepository(db),
        checklistItemRepository: ChecklistItemRepository(db),
        attachmentRepository: AttachmentRepository(db),
      );
      final path = format == BulkExportFormat.pdf
          ? await exporter.exportNotePdf(note)
          : await exporter.exportNoteHtml(note);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: note.title.isEmpty ? 'Nook note' : note.title,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Share failed: $e')),
      );
    }
  }

  Future<void> _createTag() async {
    final name = _tagNameController.text.trim();
    if (name.isEmpty) return;

    final db = ref.read(databaseProvider);
    final repo = TagRepository(db);
    final tag = await repo.createTag(
      name: name,
      colorSeed: _newTagColor,
    );
    _tagNameController.clear();
    if (!mounted) return;
    setState(() {
      _showingTagForm = false;
      _selectedTagIds.add(tag.id);
    });
    widget.onTagsChanged?.call(_selectedTagIds);
    await _load();
    // Form collapse shrinks the ListView; scroll back so tags rebuild into view.
    final sc = _sheetScrollController;
    if (sc != null && sc.hasClients && mounted) {
      await sc.animateTo(
        sc.position.minScrollExtent,
        duration: AppMotion.short4,
        curve: AppMotion.standardDecelerate,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final currentColor =
        _selectedColorSeed != null && _selectedColorSeed!.isNotEmpty
            ? NookColors.parseHex(_selectedColorSeed)
            : null;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        _sheetScrollController = scrollController;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  controller: scrollController,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 4,
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Note options',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 24),

                    // ── Color section ──
                    Text(
                      'Color',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _ColorDot(
                          color: null,
                          isSelected: currentColor == null,
                          onTap: () {
                            setState(() => _selectedColorSeed = '');
                            widget.onColorChanged?.call('');
                          },
                        ),
                        for (int i = 0; i < NookColors.seeds.length; i++)
                          _ColorDot(
                            color: NookColors.seeds[i],
                            isSelected: currentColor == NookColors.seeds[i],
                            onTap: () {
                              final seed = NookColors.seeds[i]
                                  .toARGB32()
                                  .toRadixString(16)
                                  .substring(2);
                              setState(() => _selectedColorSeed = seed);
                              widget.onColorChanged?.call(seed);
                            },
                          ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ── Notebook section ──
                    Row(
                      children: [
                        Text(
                          'Notebook',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => setState(() =>
                              _showingNotebookForm = !_showingNotebookForm),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HugeIcon(
                                icon: _showingNotebookForm
                                    ? HugeIcons.strokeRoundedCancel01
                                    : HugeIcons.strokeRoundedAdd01,
                                size: 16,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _showingNotebookForm
                                    ? 'Cancel'
                                    : 'New notebook',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_showingNotebookForm) ...[
                      TextField(
                        controller: _notebookNameController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Notebook name',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => _createNotebook(),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final seed in NookColors.seeds)
                            GestureDetector(
                              onTap: () => setState(() => _newNotebookColor =
                                  seed
                                      .toARGB32()
                                      .toRadixString(16)
                                      .substring(2)),
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: seed,
                                  border: Border.all(
                                    color: _newNotebookColor ==
                                            seed
                                                .toARGB32()
                                                .toRadixString(16)
                                                .substring(2)
                                        ? scheme.onSurface
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonal(
                          onPressed: _createNotebook,
                          child: const Text('Create'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_notebooks.isEmpty && !_showingNotebookForm)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No notebooks yet',
                          style: TextStyle(
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      )
                    else if (!_showingNotebookForm) ...[
                      _NotebookOption(
                        name: 'No notebook',
                        icon: HugeIcons.strokeRoundedFolderOff,
                        isSelected: _selectedNotebookId == null,
                        onTap: () => _selectNotebook(null),
                      ),
                      for (final nb in _notebooks)
                        _NotebookOption(
                          name: nb.name,
                          isSelected: _selectedNotebookId == nb.id,
                          onTap: () => _selectNotebook(nb.id),
                        ),
                    ],

                    const SizedBox(height: 24),

                    // ── Tags section ──
                    Row(
                      children: [
                        Text(
                          'Tags',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => setState(
                              () => _showingTagForm = !_showingTagForm),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HugeIcon(
                                icon: _showingTagForm
                                    ? HugeIcons.strokeRoundedCancel01
                                    : HugeIcons.strokeRoundedAdd01,
                                size: 16,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _showingTagForm ? 'Cancel' : 'New tag',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_showingTagForm) ...[
                      TextField(
                        controller: _tagNameController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Tag name',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => _createTag(),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final seed in NookColors.seeds)
                            GestureDetector(
                              onTap: () => setState(() => _newTagColor = seed
                                  .toARGB32()
                                  .toRadixString(16)
                                  .substring(2)),
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: seed,
                                  border: Border.all(
                                    color: _newTagColor ==
                                            seed
                                                .toARGB32()
                                                .toRadixString(16)
                                                .substring(2)
                                        ? scheme.onSurface
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonal(
                          onPressed: _createTag,
                          child: const Text('Create'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_tags.isEmpty && !_showingTagForm)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No tags yet',
                          style: TextStyle(
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      )
                    else if (!_showingTagForm)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in _tags)
                            _TagChip(
                              label: tag.name,
                              colorSeed: tag.colorSeed,
                              isSelected: _selectedTagIds.contains(tag.id),
                              onTap: () => _toggleTag(tag.id),
                            ),
                        ],
                      ),

                    const SizedBox(height: 24),

                    // ── Typography section ──
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Note style',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color:
                              scheme.onSurfaceVariant.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    for (final style in NoteFontStyle.values)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _fontStyleLabel(style),
                          style: TextStyle(
                            fontWeight: _selectedFontStyle == style
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _selectedFontStyle == style
                                ? scheme.primary
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          _fontStyleSubtitle(style),
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        trailing: _selectedFontStyle == style
                            ? HugeIcon(
                                icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                                size: 18,
                                color: scheme.primary,
                              )
                            : null,
                        onTap: () {
                          setState(() => _selectedFontStyle = style);
                          widget.onFontStyleChanged?.call(style);
                        },
                      ),

                    // ── Lock section ──
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Lock note'),
                      subtitle: Text(
                        'Requires biometric to view content',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      secondary: HugeIcon(
                        icon: _isLocked
                            ? HugeIcons.strokeRoundedLock
                            : HugeIcons.strokeRoundedCircleUnlock01,
                        color: _isLocked
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      value: _isLocked,
                      onChanged: (v) {
                        setState(() => _isLocked = v);
                        widget.onLockedChanged?.call(v);
                      },
                    ),

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Read-only mode'),
                      subtitle: Text(
                        'Disable editing and insert actions',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      secondary: HugeIcon(
                        icon: HugeIcons.strokeRoundedViewOff,
                        color: _isReadOnly
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      value: _isReadOnly,
                      onChanged: (v) {
                        setState(() => _isReadOnly = v);
                        widget.onReadOnlyChanged?.call(v);
                      },
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedClock01,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Version history'),
                      subtitle: Text(
                        'Restore an earlier snapshot of this note',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.push('/note/${widget.noteId}/history');
                      },
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedShare01,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Share as HTML'),
                      subtitle: Text(
                        'Standalone read-only page for this note',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () => _shareSingleNote(BulkExportFormat.html),
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedPdf01,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Share as PDF'),
                      subtitle: Text(
                        'Portable A4 document with embedded media',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () => _shareSingleNote(BulkExportFormat.pdf),
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedArchive,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Archive note'),
                      subtitle: Text(
                        'Hide from Home without deleting',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () async {
                        final db = ref.read(databaseProvider);
                        final repo = NoteRepository(db);
                        final note = await repo.getNoteById(widget.noteId);
                        if (note?.archived == true) {
                          await repo.unarchiveNote(widget.noteId);
                        } else {
                          await repo.archiveNote(widget.noteId);
                        }
                        if (!mounted) return;
                        Navigator.of(this.context).pop();
                      },
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedBook01,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Save as template'),
                      subtitle: Text(
                        'Reuse this note’s structure later',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () async {
                        final db = ref.read(databaseProvider);
                        final note =
                            await NoteRepository(db).getNoteById(widget.noteId);
                        if (!mounted || note == null) return;
                        final controller = TextEditingController(
                          text: note.title.isEmpty ? 'Template' : note.title,
                        );
                        final name = await showDialog<String>(
                          context: this.context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Save as template'),
                            content: TextField(
                              controller: controller,
                              autofocus: true,
                              decoration: const InputDecoration(
                                labelText: 'Template name',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(
                                  ctx,
                                  controller.text.trim(),
                                ),
                                child: const Text('Save'),
                              ),
                            ],
                          ),
                        );
                        if (name == null || name.isEmpty || !mounted) return;
                        await TemplateRepository(db).saveNoteAsTemplate(
                          note,
                          name: name,
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(content: Text('Saved template “$name”')),
                        );
                      },
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedLink01,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Linked notes'),
                      subtitle: Text(
                        'Outgoing links and backlinks for this note',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () async {
                        final db = ref.read(databaseProvider);
                        final note =
                            await NoteRepository(db).getNoteById(widget.noteId);
                        final title = (note == null || note.title.isEmpty)
                            ? 'Untitled'
                            : note.title;
                        if (!mounted) return;
                        // Keep this sheet open; links sheet uses root navigator.
                        await showNoteLinksSheet(
                          this.context,
                          noteId: widget.noteId,
                          noteTitle: title,
                        );
                      },
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedAlarmClock,
                        color: scheme.onSurfaceVariant,
                      ),
                      title: const Text('Reminders'),
                      subtitle: Text(
                        'Set a local notification for this note',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onTap: () async {
                        final db = ref.read(databaseProvider);
                        final note =
                            await NoteRepository(db).getNoteById(widget.noteId);
                        final title = (note == null || note.title.isEmpty)
                            ? 'Untitled'
                            : note.title;
                        final scheduler = LocalReminderScheduler();
                        await scheduler.requestPermissions();
                        if (!mounted) return;
                        await showNoteRemindersSheet(
                          this.context,
                          noteId: widget.noteId,
                          noteTitle: title,
                          scheduler: scheduler,
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

String _fontStyleLabel(NoteFontStyle style) {
  switch (style) {
    case NoteFontStyle.auto:
      return 'Automatic';
    case NoteFontStyle.sans:
      return 'Sans Serif';
    case NoteFontStyle.serif:
      return 'Serif';
    case NoteFontStyle.mono:
      return 'Monospace';
  }
}

String _fontStyleSubtitle(NoteFontStyle style) {
  switch (style) {
    case NoteFontStyle.auto:
      return 'Theme-based serif or modern';
    case NoteFontStyle.sans:
      return 'Clean, high-tracking modern';
    case NoteFontStyle.serif:
      return 'Editorial Playfair Display';
    case NoteFontStyle.mono:
      return 'Monospace developer style';
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.isSelected,
    required this.onTap,
    this.color,
  });

  final Color? color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final swatch = color;
    return GestureDetector(
      onTap: onTap,
      child: Semantics(
        label: color != null ? 'Select color' : 'No color',
        button: true,
        selected: isSelected,
        child: AnimatedContainer(
          duration: AppMotion.short4,
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: swatch ?? scheme.surfaceContainerHighest,
            border: Border.all(
              color: isSelected
                  ? scheme.onSurface
                  : scheme.outlineVariant.withValues(alpha: 0.3),
              width: isSelected ? 3 : 1,
            ),
          ),
          child: isSelected
              ? HugeIcon(
                  icon: color != null
                      ? HugeIcons.strokeRoundedCheckmarkCircle01
                      : HugeIcons.strokeRoundedCancelCircle,
                  size: 18,
                  color: swatch != null
                      ? NookSemantics.contrastForeground(swatch)
                      : scheme.onSurface.withValues(alpha: 0.5),
                )
              : null,
        ),
      ),
    );
  }
}

class _NotebookOption extends StatelessWidget {
  const _NotebookOption({
    required this.name,
    required this.isSelected,
    required this.onTap,
    this.icon,
  });

  final String name;
  final bool isSelected;
  final VoidCallback onTap;
  final List<List<dynamic>>? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: HugeIcon(
        icon: icon ?? HugeIcons.strokeRoundedBook01,
        color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
        size: 20,
      ),
      title: Text(
        name,
        style: TextStyle(
          color: isSelected ? scheme.primary : null,
          fontWeight: isSelected ? FontWeight.w600 : null,
          fontSize: 14,
        ),
      ),
      trailing: isSelected
          ? HugeIcon(
              icon: HugeIcons.strokeRoundedCheckmarkCircle01,
              color: scheme.primary,
              size: 20)
          : null,
      onTap: onTap,
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.colorSeed,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String colorSeed;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tagColor = NookColors.parseHex(colorSeed);

    return GestureDetector(
      onTap: onTap,
      child: Semantics(
        label: label,
        button: true,
        selected: isSelected,
        child: AnimatedContainer(
          duration: AppMotion.short4,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? tagColor.withValues(alpha: 0.2)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? tagColor : scheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                HugeIcon(
                    icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                    size: 14,
                    color: tagColor),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: isSelected ? tagColor : scheme.onSurface,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

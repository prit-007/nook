import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/core/providers/talker_provider.dart';
import 'package:nook/data/repositories/attachment_repository.dart';
import 'package:nook/data/repositories/doodle_storage.dart';
import 'package:nook/data/repositories/note_repository.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:path_provider/path_provider.dart';

import 'package:nook/core/theme/note_theme.dart';
import 'package:nook/core/theme/design_tokens.dart';
import 'package:nook/core/theme/app_motion.dart';
import 'package:nook/core/platform/frame_rate.dart';

import 'doodle_controller.dart';
import 'doodle_canvas.dart';
import 'doodle_input_policy.dart';
import 'doodle_strokes_codec.dart';
import 'doodle_shape_recognizer.dart' show RecognizedShape;
import 'doodle_thumbnail_renderer.dart';
import 'doodle_toolbar.dart';

/// Full-screen doodle canvas for creating and editing doodles.
///
/// On completion, pops with the attachment id of the saved doodle.
class DoodleCanvasScreen extends ConsumerStatefulWidget {
  const DoodleCanvasScreen({
    super.key,
    required this.noteId,
    this.attachmentId,
    this.storage,
  });

  final String noteId;

  /// When set, the existing doodle is loaded for editing.
  final String? attachmentId;

  /// Injectable for tests; otherwise resolved from the documents directory.
  final DoodleStorage? storage;

  @override
  ConsumerState<DoodleCanvasScreen> createState() => _DoodleCanvasScreenState();
}

class _DoodleCanvasScreenState extends ConsumerState<DoodleCanvasScreen> {
  late final DoodleController _controller;
  final ScrollController _scrollController = ScrollController();
  Timer? _snapDismissTimer;

  DoodleStorage? _storage;

  /// The note's color seed loaded from the database.
  String? _noteColorSeed;

  /// Track canvas height for "extend paper" feature.
  double _canvasHeightMultiplier = 1.0;

  /// Viewport pinch-zoom scale, clamped to [0.5, 3.0].
  double _viewportScale = 1.0;

  /// Scale captured when a pinch gesture starts so cumulative pinch ratios
  /// apply linearly rather than compounding per move event.
  double _pinchBaseScale = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = DoodleController(defaultColor: Colors.black);
    _init();
    unawaited(requestHighRefreshRate());
  }

  @override
  void dispose() {
    _snapDismissTimer?.cancel();
    _suggestionDismissTimer?.cancel();
    _controller.removeListener(_onControllerUpdate);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Timer? _suggestionDismissTimer;

  void _onControllerUpdate() {
    if (_controller.hasPendingSnapToUndo) {
      _snapDismissTimer?.cancel();
      _snapDismissTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) _controller.dismissSnapNotice();
      });
    }
    if (_controller.hasPendingSuggestion) {
      _suggestionDismissTimer?.cancel();
      _suggestionDismissTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) _controller.dismissPendingSuggestion();
      });
    }
  }

  /// Scrolls the canvas from a two-finger swipe. [deltaY] is positive when the
  /// fingers move downward, which scrolls the paper up (towards the top).
  void _handleTwoFingerPan(double deltaY) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final target = position.pixels - deltaY;
    _scrollController.jumpTo(target.clamp(0.0, position.maxScrollExtent));
  }

  bool _isAutoExtending = false;

  /// Automatically extends the canvas downward when drawing reaches within
  /// 120px of the bottom edge, providing an infinite paper feel.
  void _handleNearBottomEdge() {
    if (_isAutoExtending) return;
    _isAutoExtending = true;
    HapticFeedback.selectionClick();
    setState(() {
      _canvasHeightMultiplier += 0.5;
    });
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        _isAutoExtending = false;
      }
    });
  }

  Future<DoodleStorage> _resolveStorage() async {
    final existing = _storage;
    if (existing != null) return existing;
    final storage = widget.storage ??
        DoodleStorage(
          attachments: AttachmentRepository(ref.read(databaseProvider)),
          baseDir: await getApplicationDocumentsDirectory(),
        );
    _storage = storage;
    return storage;
  }

  void _init() {
    _controller.addListener(_onControllerUpdate);
    _resolveStorage().then((storage) {
      final attachmentId = widget.attachmentId;
      return Future.wait([
        if (attachmentId != null)
          storage.loadDoodle(attachmentId)
        else
          Future.value(const DoodleData()),
        _loadNoteColorSeed(),
      ]);
    }).then((results) {
      if (!mounted) return;
      final data = results[0] as DoodleData;
      _controller.replaceStrokes(data.strokes);
      _controller.setBackground(data.background);
      _updateNoteColorSeed();
    });
  }

  Future<void> _loadNoteColorSeed() async {
    final db = ref.read(databaseProvider);
    final note = await NoteRepository(db).getNoteById(widget.noteId);
    if (!mounted) return;
    _noteColorSeed = note?.colorSeed;
  }

  void _updateNoteColorSeed() {
    final scheme = noteSchemeFor(context, _noteColorSeed);
    _controller.setCurrentColor(scheme.primary);
    setState(() {});
  }

  Future<void> _handleDone() async {
    final storage = _storage;
    if (storage == null) return;

    unawaited(HapticFeedback.mediumImpact());

    final attachmentId = widget.attachmentId ??
        await storage.attachments
            .addDoodle(noteId: widget.noteId, filePath: '');

    if (!mounted) return;

    final strokes = List<Stroke>.from(_controller.strokes);
    final background = _controller.background;

    // Persist the strokes BEFORE popping so the caller (note editor) is
    // guaranteed to find the doodle file on disk when it re-loads it.
    // Thumbnail rendering is best-effort — the editor regenerates it anyway —
    // so a thumbnail failure must not block or lose the doodle.
    try {
      await storage.saveDoodle(
        noteId: widget.noteId,
        strokes: strokes,
        background: background,
        attachmentId: attachmentId,
      );
    } catch (_) {
      nookLog(
        NookLogKey.editor,
        'Doodle save failed for ${widget.noteId}',
        LogLevel.error,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save doodle. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop(attachmentId);

    unawaited(_renderThumbnail(storage, attachmentId, strokes, background));
  }

  Future<void> _renderThumbnail(
    DoodleStorage storage,
    String attachmentId,
    List<Stroke> strokes,
    DoodleBackground background,
  ) async {
    try {
      final noteScheme = _noteColorSeed != null && _noteColorSeed!.isNotEmpty
          ? ColorScheme.fromSeed(
              seedColor: NookColors.parseHex(_noteColorSeed),
            )
          : null;
      final thumbBytes = await DoodleThumbnailRenderer.render(
        strokes,
        background: background,
        noteScheme: noteScheme,
      );
      final thumbFile =
          await File('${storage.baseDir.path}/${attachmentId}_thumb.png')
              .writeAsBytes(thumbBytes);
      await storage.attachments.updateThumbnail(attachmentId, thumbFile.path);
    } catch (_) {
      // Thumbnail generation is best-effort; don't crash on save.
    }
  }

  String _suggestionLabel(RecognizedShape? shape) {
    switch (shape) {
      case RecognizedShape.line:
        return 'line';
      case RecognizedShape.arrow:
        return 'arrow';
      case RecognizedShape.triangle:
        return 'triangle';
      case RecognizedShape.rectangle:
        return 'rectangle';
      case RecognizedShape.oval:
        return 'oval';
      case RecognizedShape.star:
        return 'star';
      case RecognizedShape.none:
      case null:
        return 'shape';
    }
  }

  Future<void> _handleClose() async {
    if (!_controller.canUndo) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    final noteScheme = noteSchemeFor(context, _noteColorSeed);
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unsaved Doodle'),
        content: const Text(
          'You have unsaved changes on your canvas. Would you like to save or discard them?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('Keep Drawing'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: noteScheme.error),
            onPressed: () => Navigator.of(dialogContext).pop('discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('save'),
            child: const Text('Save & Exit'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (action == 'discard') {
      Navigator.of(context).pop();
    } else if (action == 'save') {
      await _handleDone();
    }
  }

  void _showBackgroundSheet(BuildContext context) {
    final noteScheme = noteSchemeFor(context, _noteColorSeed);
    unawaited(HapticFeedback.lightImpact());
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: noteScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: noteScheme.outlineVariant.withValues(alpha: 0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Canvas Paper Type',
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final option in DoodleBackground.values)
                  Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: HugeIcon(
                        icon: switch (option) {
                          DoodleBackground.blank =>
                            HugeIcons.strokeRoundedFile01,
                          DoodleBackground.ruled =>
                            HugeIcons.strokeRoundedMenu01,
                          DoodleBackground.graph => HugeIcons.strokeRoundedGrid,
                          DoodleBackground.dotted =>
                            HugeIcons.strokeRoundedCircle,
                        },
                        color: option == _controller.background
                            ? noteScheme.primary
                            : noteScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      title: Text(option.name.capitalize(),
                          style: TextStyle(
                            fontWeight: option == _controller.background
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: option == _controller.background
                                ? noteScheme.primary
                                : null,
                          )),
                      trailing: option == _controller.background
                          ? HugeIcon(
                              icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                              color: noteScheme.primary,
                              size: 24)
                          : null,
                      onTap: () {
                        unawaited(HapticFeedback.selectionClick());
                        _controller.setBackground(option);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final noteScheme = noteSchemeFor(context, _noteColorSeed);

    return Scaffold(
      backgroundColor: noteScheme.surface,
      body: PopScope(
        canPop: !_controller.canUndo,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _handleClose();
        },
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final isDrawing = _controller.isDrawing;

            return Stack(
              children: [
                // 1. Interactive Scrollable Canvas (infinite vertical scroll).
                // Scrolling is driven by two-finger pans via [DoodleCanvas];
                // single-finger drags draw instead of scrolling. The scroll view
                // never claims drag gestures itself, so the first finger always
                // reaches the drawing [Listener] while a second finger can scroll.
                Positioned.fill(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const NeverScrollableScrollPhysics(),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final baseHeight = MediaQuery.sizeOf(context).height;
                        const affordanceHeight = 160.0;
                        return SizedBox(
                          height: baseHeight * _canvasHeightMultiplier +
                              affordanceHeight,
                          child: Stack(
                            children: [
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: baseHeight * _canvasHeightMultiplier,
                                child: Transform.scale(
                                  scale: _viewportScale,
                                  alignment: Alignment.center,
                                  child: DoodleCanvas(
                                    controller: _controller,
                                    noteScheme: noteScheme,
                                    policy: DoodleInputPolicy(),
                                    onTwoFingerPan: _handleTwoFingerPan,
                                    onPinchStart: () {
                                      _pinchBaseScale = _viewportScale;
                                    },
                                    onPinchScale: (scale) {
                                      setState(() {
                                        _viewportScale =
                                            (_pinchBaseScale * scale)
                                                .clamp(0.5, 3.0);
                                      });
                                    },
                                    onNearBottomEdge: _handleNearBottomEdge,
                                  ),
                                ),
                              ),
                              // Extend Paper Trigger
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: affordanceHeight,
                                child: Center(
                                  child: AnimatedOpacity(
                                    duration: AppMotion.short4,
                                    opacity: isDrawing ? 0.0 : 1.0,
                                    child: FilledButton.tonalIcon(
                                      icon: HugeIcon(
                                          icon: HugeIcons
                                              .strokeRoundedArrowDown01,
                                          size: 24,
                                          color: scheme.onSurface),
                                      label: const Text('Extend Paper'),
                                      onPressed: () {
                                        HapticFeedback.mediumImpact();
                                        setState(() {
                                          _canvasHeightMultiplier += 0.5;
                                        });
                                        _scrollController.animateTo(
                                          _scrollController
                                              .position.maxScrollExtent,
                                          duration: AppMotion.short4,
                                          curve: AppMotion.emphasizedDecelerate,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // 2. Auto-Hiding Top Bar
                AnimatedPositioned(
                  duration: AppMotion.short4,
                  curve: AppMotion.emphasizedDecelerate,
                  top:
                      isDrawing ? -100 : MediaQuery.paddingOf(context).top + 16,
                  left: 16,
                  right: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _GlassButton(
                        icon: HugeIcons.strokeRoundedCancelCircle,
                        tooltip: 'Close',
                        onTap: _handleClose,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _GlassButton(
                            icon: HugeIcons.strokeRoundedGridView,
                            tooltip: 'Background',
                            onTap: () => _showBackgroundSheet(context),
                          ),
                          const SizedBox(width: 8),
                          _GlassButton(
                            icon: HugeIcons.strokeRoundedUndo02,
                            tooltip: 'Undo',
                            isEnabled: _controller.canUndo,
                            onTap: _controller.undo,
                          ),
                          const SizedBox(width: 8),
                          _GlassButton(
                            icon: HugeIcons.strokeRoundedRedo02,
                            tooltip: 'Redo',
                            isEnabled: _controller.canRedo,
                            onTap: _controller.redo,
                          ),
                        ],
                      ),
                      FilledButton(
                        onPressed: _handleDone,
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24)),
                          elevation: 4,
                        ),
                        child: const Text('Done',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),

                // 3. Auto-Hiding Bottom Dock
                AnimatedPositioned(
                  duration: AppMotion.short4,
                  curve: AppMotion.emphasizedBack,
                  bottom: isDrawing
                      ? -120
                      : MediaQuery.paddingOf(context).bottom + 24,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: DoodleToolbar(
                      controller: _controller,
                      noteScheme: noteScheme,
                    ),
                  ),
                ),

                // 4. "Shape recognized · tap to undo" chip
                if (_controller.hasPendingSnapToUndo)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 72,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _controller.revertLastSnap();
                          _snapDismissTimer?.cancel();
                        },
                        child: AnimatedScale(
                          scale: _controller.hasPendingSnapToUndo ? 1.0 : 0.85,
                          duration: AppMotion.short4,
                          curve: AppMotion.emphasizedDecelerate,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: noteScheme.primaryContainer
                                    .withValues(alpha: 0.90),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  HugeIcon(
                                    icon: HugeIcons.strokeRoundedUndo02,
                                    size: 16,
                                    color: noteScheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Shape recognized \u00b7 tap to undo',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: noteScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // 5. "Restore freehand" chip — shown when a perfect shape is
                // selected, lets the user revert it back to freehand strokes.
                if (_controller.isShapeSelected &&
                    !_controller.hasPendingSnapToUndo &&
                    !_controller.hasPendingSuggestion)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 72,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _controller.restoreFreehand();
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: noteScheme.secondaryContainer
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                HugeIcon(
                                  icon: HugeIcons.strokeRoundedUndo02,
                                  size: 16,
                                  color: noteScheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Restore freehand',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: noteScheme.onSecondaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // 6. Mid-confidence shape suggestion chip
                if (_controller.hasPendingSuggestion &&
                    !_controller.hasPendingSnapToUndo)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 72,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: noteScheme.secondaryContainer
                                .withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Make it a ${_suggestionLabel(_controller.pendingSuggestionShape)}?',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: noteScheme.onSecondaryContainer,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  _controller.acceptPendingSuggestion();
                                  _suggestionDismissTimer?.cancel();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: noteScheme.primary,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    'Yes',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: noteScheme.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  _controller.dismissPendingSuggestion();
                                  _suggestionDismissTimer?.cancel();
                                },
                                child: Text(
                                  'No',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: noteScheme.onSecondaryContainer
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // 6. Floating Canvas Extension Indicator & Quick Scroll
                if (_canvasHeightMultiplier > 1.0)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 16,
                    right: 76,
                    child: AnimatedOpacity(
                      duration: AppMotion.short4,
                      opacity: isDrawing ? 0.0 : 1.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedDrawingMode,
                              size: 14,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_canvasHeightMultiplier.toStringAsFixed(1)}x',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.onTap,
    this.isEnabled = true,
    this.tooltip,
  });

  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  final bool isEnabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: tooltip,
      button: true,
      enabled: isEnabled,
      child: Tooltip(
        message: tooltip ?? '',
        child: Material(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.85),
          shape: const CircleBorder(),
          elevation: isEnabled ? 2 : 0,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isEnabled
                ? () {
                    HapticFeedback.lightImpact();
                    onTap();
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: HugeIcon(
                icon: icon,
                size: 22,
                color: isEnabled
                    ? scheme.onSurface
                    : scheme.onSurface.withValues(alpha: 0.3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension on String {
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}

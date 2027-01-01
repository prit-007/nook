import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/platform/home_widget_service.dart';
import '../../core/platform/widget_note_preview.dart';
import '../../core/theme/nook_tokens.dart';
import '../../core/widgets/dock_safe_area.dart';
import '../../core/widgets/safe_back_button.dart';
import '../home/widgets/home_widget_preview.dart';

/// Gallery of Nook's home-screen widgets with interactive visual mockups and
/// one-tap "Add to Home Screen" pinning (Android 8.0+).
class WidgetsGalleryScreen extends ConsumerStatefulWidget {
  const WidgetsGalleryScreen({super.key});

  @override
  ConsumerState<WidgetsGalleryScreen> createState() =>
      _WidgetsGalleryScreenState();
}

class _WidgetsGalleryScreenState extends ConsumerState<WidgetsGalleryScreen> {
  Brightness? _previewBrightness;

  Future<void> _pinWidget(String providerName, String label) async {
    unawaited(HapticFeedback.lightImpact());
    final service = ref.read(homeWidgetServiceProvider);
    final pinned = await service.requestPinWidget(providerName);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pinned
              ? 'Follow the launcher prompt to place $label on your home screen.'
              : 'Long-press your home screen → Widgets → Nook to add $label.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveBrightness =
        _previewBrightness ?? Theme.of(context).brightness;

    return Scaffold(
      appBar: AppBar(
        leading: const SafeBackButton(fallbackRoute: '/settings'),
        title: const Text('Home Screen Widgets'),
        actions: [
          IconButton(
            tooltip: 'Toggle mockup light/dark',
            onPressed: () {
              setState(() {
                _previewBrightness = effectiveBrightness == Brightness.dark
                    ? Brightness.light
                    : Brightness.dark;
              });
            },
            icon: HugeIcon(
              icon: effectiveBrightness == Brightness.dark
                  ? HugeIcons.strokeRoundedSun01
                  : HugeIcons.strokeRoundedMoon02,
              size: 20,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          NookTokens.kSpacingLg,
          NookTokens.kSpacingMd,
          NookTokens.kSpacingLg,
          NookTokens.kSpacingXl + DockSafeArea.bottomOf(context),
        ),
        children: [
          Text(
            'Pin your favorite note, a compact 5-action capture bar, or '
            'upcoming reminders right to your launcher. Locked notes never '
            'appear on the home screen.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NookTokens.kSpacingLg),
          Theme(
            data: ThemeData(
              brightness: effectiveBrightness,
              colorScheme: ColorScheme.fromSeed(
                seedColor: scheme.primary,
                brightness: effectiveBrightness,
              ),
              useMaterial3: true,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _WidgetShowcaseCard(
                  title: 'Pinned Note + Quick Capture',
                  sizeBadge: '3×2 · Resizable',
                  description:
                      'Scrollable read-only view of any selected note (prose, '
                      'checklists, images, doodles) with one-tap capture.',
                  mockup: const SizedBox(
                    height: 290,
                    child: HomeWidgetPreview(
                      noteTitle: 'Trip Plan',
                      noteType: 'checklist',
                      blocks: [
                        WidgetBlock(
                          kind: WidgetBlockKind.heading,
                          text: 'Packing list',
                        ),
                        WidgetBlock(
                          kind: WidgetBlockKind.checklist,
                          text: 'Book train tickets',
                          checked: true,
                        ),
                        WidgetBlock(
                          kind: WidgetBlockKind.checklist,
                          text: 'Pack camera & charger',
                        ),
                      ],
                    ),
                  ),
                  onAdd: () => _pinWidget(
                    HomeWidgetService.androidProviderName,
                    'Nook Note',
                  ),
                ),
                const SizedBox(height: NookTokens.kSpacingLg),
                _WidgetShowcaseCard(
                  title: 'Quick Capture Strip',
                  sizeBadge: '4×1 · Compact',
                  description:
                      'Ultra-slim dock for instant Note, Task, Sketch, Voice, '
                      'and Reminder capture from anywhere on your home screen.',
                  mockup: const QuickCaptureBarWidgetPreview(),
                  onAdd: () => _pinWidget(
                    HomeWidgetService.androidQuickCaptureProviderName,
                    'Quick Capture Strip',
                  ),
                ),
                const SizedBox(height: NookTokens.kSpacingLg),
                _WidgetShowcaseCard(
                  title: 'Upcoming Reminders',
                  sizeBadge: '3×2 · Live Vault',
                  description:
                      'See your live vault count and upcoming scheduled '
                      'reminders at a glance; tap any row to jump to its note.',
                  mockup: const RemindersWidgetPreview(),
                  onAdd: () => _pinWidget(
                    HomeWidgetService.androidRemindersProviderName,
                    'Upcoming Reminders',
                  ),
                ),
                const SizedBox(height: NookTokens.kSpacingLg),
                _WidgetShowcaseCard(
                  title: 'Nook Shelf',
                  sizeBadge: '4×2 · Mosaic',
                  description:
                      'Spotify-style 2×2 mosaic of your notebook covers and '
                      'doodle thumbnails; tap any tile to open that notebook.',
                  mockup: const _ShelfWidgetMockup(),
                  onAdd: () => _pinWidget(
                    HomeWidgetService.androidShelfProviderName,
                    'Nook Shelf',
                  ),
                ),
                const SizedBox(height: NookTokens.kSpacingLg),
                _WidgetShowcaseCard(
                  title: 'Nook Today',
                  sizeBadge: '2×2 / 4×2 · Activity',
                  description:
                      'Time-of-day greeting, notes written today, and a 7-day '
                      'activity bar strip in your accent color.',
                  mockup: const _TodayWidgetMockup(),
                  onAdd: () => _pinWidget(
                    HomeWidgetService.androidTodayProviderName,
                    'Nook Today',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WidgetShowcaseCard extends StatelessWidget {
  const _WidgetShowcaseCard({
    required this.title,
    required this.sizeBadge,
    required this.description,
    required this.mockup,
    required this.onAdd,
  });

  final String title;
  final String sizeBadge;
  final String description;
  final Widget mockup;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(NookTokens.kSpacingMd),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  sizeBadge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: TextStyle(
              fontSize: 13,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          mockup,
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onAdd,
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedAdd01,
              size: 18,
              color: scheme.onSecondaryContainer,
            ),
            label: const Text('Add to Home Screen'),
          ),
        ],
      ),
    );
  }
}

class _ShelfWidgetMockup extends StatelessWidget {
  const _ShelfWidgetMockup();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tiles = [
      ('Work', '6 notes', const Color(0xFFBF4A3F)),
      ('Journal', '12 notes', const Color(0xFF006A6A)),
      ('Ideas', '4 notes', const Color(0xFF7D5700)),
      ('Reading', '9 notes', const Color(0xFF6750A4)),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.1,
        children: [
          for (final (name, count, seed) in tiles)
            Builder(
              builder: (context) {
                final tileScheme = ColorScheme.fromSeed(
                  seedColor: seed,
                  brightness: Theme.of(context).brightness,
                );
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tileScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: tileScheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        count,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tileScheme.primary,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _TodayWidgetMockup extends StatelessWidget {
  const _TodayWidgetMockup();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const bars = [0.25, 0.5, 0.35, 0.8, 0.45, 0.65, 1.0];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Good afternoon',
            style: TextStyle(
              fontFamily: 'Playfair Display',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '3 notes today',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++) ...[
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: bars[i],
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: BoxDecoration(
                          color: i == bars.length - 1
                              ? scheme.primary
                              : scheme.primary.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                  if (i < bars.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

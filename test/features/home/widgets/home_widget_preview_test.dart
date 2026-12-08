@Tags(['golden'])
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:nook/core/platform/widget_note_preview.dart';
import 'package:nook/core/theme/app_theme.dart';
import 'package:nook/core/theme/design_tokens.dart';
import 'package:nook/features/home/widgets/home_widget_preview.dart';

/// Visual expectations for the home-screen widget.
///
/// The shipped widget is a native `RemoteViews` tree; [HomeWidgetPreview]
/// mirrors its layout, palette and typography so those expectations can be
/// asserted here.
void main() {
  Widget wrap({
    required Widget child,
    Brightness brightness = Brightness.light,
  }) {
    final seed = NookColors.seeds.first;
    return MaterialApp(
      theme: brightness == Brightness.dark
          ? buildDarkTheme(seed)
          : buildLightTheme(seed),
      home: Scaffold(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF121212)
            : const Color(0xFFF4F4F6),
        body: Center(
          child: SizedBox(
            width: 360,
            height: 380,
            child: child,
          ),
        ),
      ),
    );
  }

  const checklistBlocks = [
    WidgetBlock(kind: WidgetBlockKind.heading, text: 'Packing list'),
    WidgetBlock(kind: WidgetBlockKind.paragraph, text: 'Departure at 06:40.'),
    WidgetBlock(
        kind: WidgetBlockKind.checklist, text: 'Book train', checked: true),
    WidgetBlock(kind: WidgetBlockKind.checklist, text: 'Pack charger'),
    WidgetBlock(kind: WidgetBlockKind.image, path: '/tmp/photo.png'),
  ];

  testWidgets('light card shows the pinned note, its badge and the Open pill',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        child: const HomeWidgetPreview(
          noteTitle: 'Trip Plan',
          noteType: 'checklist',
          blocks: checklistBlocks,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeWidgetPreview), findsOneWidget);
    expect(find.text('Trip Plan'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Packing list'), findsOneWidget);
    expect(find.text('Book train'), findsOneWidget);
    expect(find.text('Pack charger'), findsOneWidget);
    expect(find.text('Departure at 06:40.'), findsOneWidget);

    // Header badge reflects the note type (checklist → task icon).
    expect(
      find.byWidgetPredicate(
        (w) => w is HugeIcon && w.icon == HugeIcons.strokeRoundedTask01,
      ),
      findsWidgets,
    );
  });

  testWidgets('dark card keeps the same structure and readable contrast',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        brightness: Brightness.dark,
        child: const HomeWidgetPreview(
          noteTitle: 'Trip Plan',
          noteType: 'checklist',
          blocks: checklistBlocks,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trip Plan'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);

    final title = tester.widget<Text>(find.text('Trip Plan'));
    expect(
      title.style?.color,
      NookWidgetColors.onSurface(Brightness.dark),
    );
  });

  testWidgets('empty state explains how to pin a note and capture a thought',
      (tester) async {
    await tester.pumpWidget(wrap(child: const HomeWidgetPreview()));
    await tester.pumpAndSettle();

    expect(find.text('No note selected'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
    expect(
      find.textContaining('Pin a note to see it here'),
      findsOneWidget,
    );
  });

  testWidgets('all five capture actions are present and tappable',
      (tester) async {
    final tapped = <WidgetCaptureAction>[];
    await tester.pumpWidget(
      wrap(
        child: HomeWidgetPreview(
          noteTitle: 'Trip Plan',
          onCapture: tapped.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final spec in WidgetCaptureActionSpec.all) {
      expect(
        find.byTooltip(spec.label),
        findsOneWidget,
        reason: 'The ${spec.label} button is missing from the widget.',
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is HugeIcon && w.icon == spec.icon,
        ),
        findsWidgets,
      );
    }

    await tester.tap(find.byTooltip('New voice note'));
    expect(tapped, [WidgetCaptureAction.voice]);
  });

  testWidgets('open button reports the tap', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      wrap(
        child: HomeWidgetPreview(
          noteTitle: 'Trip Plan',
          onOpen: () => opened = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    expect(opened, isTrue);
  });

  testWidgets('checked checklist rows are struck through', (tester) async {
    await tester.pumpWidget(
      wrap(
        child: const HomeWidgetPreview(
          noteTitle: 'Trip Plan',
          noteType: 'checklist',
          blocks: checklistBlocks,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final checked = tester.widget<Text>(find.text('Book train'));
    final unchecked = tester.widget<Text>(find.text('Pack charger'));
    expect(checked.style?.decoration, TextDecoration.lineThrough);
    expect(unchecked.style?.decoration, TextDecoration.none);
  });
}

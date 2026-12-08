import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:nook/core/widgets/app_shell.dart';
import 'package:nook/core/widgets/resizable_split_view.dart';

void main() {
  Widget buildShell({
    String initialLocation = '/home',
    double screenWidth = 400,
    double screenHeight = 800,
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, __) =>
                  const Scaffold(body: Center(child: Text('Home Content'))),
            ),
            GoRoute(
              path: '/notebooks',
              builder: (_, __) => const Scaffold(
                  body: Center(child: Text('Notebooks Content'))),
            ),
            GoRoute(
              path: '/tags',
              builder: (_, __) =>
                  const Scaffold(body: Center(child: Text('Tags Content'))),
            ),
            GoRoute(
              path: '/trash',
              builder: (_, __) =>
                  const Scaffold(body: Center(child: Text('Trash Content'))),
            ),
            GoRoute(
              path: '/sync',
              builder: (_, __) =>
                  const Scaffold(body: Center(child: Text('Sync Content'))),
            ),
            GoRoute(
              path: '/settings',
              builder: (_, __) =>
                  const Scaffold(body: Center(child: Text('Settings Content'))),
            ),
          ],
        ),
      ],
    );

    return MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: Size(screenWidth, screenHeight),
        ),
        child: child!,
      ),
    );
  }

  // ===========================================================================
  // Mobile layout (< 600px)
  // ===========================================================================
  group('Mobile layout', () {
    testWidgets('renders child content', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();
      expect(find.text('Home Content'), findsOneWidget);
    });

    testWidgets('shows floating dock with 4 items', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('dock has solid frosted surface', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // Dock uses a solid semi-transparent surface instead of BackdropFilter
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Container && widget.decoration is BoxDecoration,
        ),
        findsWidgets,
      );
    });

    testWidgets('dock has pill shape', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // Dock container uses borderRadiusPill token (fully rounded pill).
      // Multiple containers may use pill radius (dock + dock item pill);
      // verify at least one matches.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration?)?.borderRadius ==
                  BorderRadius.circular(999.0),
        ),
        findsWidgets,
      );
    });

    testWidgets('highlights selected dock item', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      final homeText = tester.widget<Text>(find.text('Home'));
      final effectiveStyle =
          DefaultTextStyle.of(tester.element(find.text('Home'))).style;
      expect(
        (homeText.style?.fontWeight ??
                effectiveStyle.fontWeight ??
                FontWeight.normal)
            .value,
        greaterThanOrEqualTo(FontWeight.w600.value),
      );
    });

    testWidgets('navigates to notebooks on dock tap', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Notebooks'));
      await tester.pumpAndSettle();

      expect(find.text('Notebooks Content'), findsOneWidget);
    });

    testWidgets('navigates to tags on dock tap', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tags'));
      await tester.pumpAndSettle();

      expect(find.text('Tags Content'), findsOneWidget);
    });

    testWidgets('navigates to settings on dock tap', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Settings Content'), findsOneWidget);
    });

    testWidgets('navigates back to home on dock tap', (tester) async {
      await tester.pumpWidget(buildShell(initialLocation: '/settings'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();

      expect(find.text('Home Content'), findsOneWidget);
    });

    testWidgets('does not show NavigationRail', (tester) async {
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsNothing);
    });
  });

  // ===========================================================================
  // Wide layout (>= 600px — tablet / desktop / web)
  // ===========================================================================
  group('Wide layout', () {
    testWidgets('shows NavigationRail instead of dock', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('renders child content', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      expect(find.text('Home Content'), findsOneWidget);
    });

    testWidgets('shows all 4 rail destinations', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('navigates via rail tap', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Notebooks'));
      await tester.pumpAndSettle();

      expect(find.text('Notebooks Content'), findsOneWidget);
    });

    testWidgets('navigates to settings via rail', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Settings Content'), findsOneWidget);
    });

    testWidgets('shows app icon in rail leading', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 800));
      await tester.pumpAndSettle();

      expect(
          find.byWidgetPredicate(
              (w) => w is HugeIcon && w.icon == HugeIcons.strokeRoundedFlash),
          findsOneWidget);
    });

    testWidgets('rail scrolls on short windows without overflow',
        (tester) async {
      await tester.pumpWidget(
        buildShell(screenWidth: 800, screenHeight: 300),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });
  });

  // ===========================================================================
  // Medium band: 600–839dp — rail + single pane (no dual-pane split)
  // ===========================================================================
  group('Medium band (700dp)', () {
    testWidgets('shows NavigationRail at 700dp', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 700));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
    });

    testWidgets('single pane at 700dp — no dual-pane split', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 700));
      await tester.pumpAndSettle();

      // ResizableSplitView is only used at >= 840dp (dual pane).
      expect(find.byType(ResizableSplitView), findsNothing);
      expect(find.text('Home Content'), findsOneWidget);
    });

    testWidgets('rail destinations render at 700dp', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 700));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Notebooks'), findsOneWidget);
      expect(find.text('Tags'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('no BackdropFilter at 700dp', (tester) async {
      await tester.pumpWidget(buildShell(screenWidth: 700));
      await tester.pumpAndSettle();

      expect(find.byType(BackdropFilter), findsNothing);
    });
  });
}

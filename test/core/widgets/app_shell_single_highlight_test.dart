import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nook/core/widgets/app_shell.dart';

void main() {
  group('AppShell single highlight on active dock tab', () {
    testWidgets('uses only gliding-dock-pill without duplicate icon box',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, __) => const SizedBox(),
              ),
              GoRoute(
                path: '/notebooks',
                builder: (_, __) => const SizedBox(),
              ),
              GoRoute(
                path: '/tags',
                builder: (_, __) => const SizedBox(),
              ),
              GoRoute(
                path: '/settings',
                builder: (_, __) => const SizedBox(),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('gliding-dock-pill')), findsOneWidget);
      // _DockItem must not add an inner AnimatedContainer highlight box.
      expect(
        find.descendant(
          of: find.byType(BottomAppBar).hitTestable(),
          matching: find.byType(AnimatedContainer),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('dock-item-highlight-box')),
        findsNothing,
      );
    });
  });
}

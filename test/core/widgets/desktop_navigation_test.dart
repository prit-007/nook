import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nook/core/providers/database_provider.dart';
import 'package:nook/core/widgets/app_shell.dart';
import 'package:nook/core/widgets/safe_back_button.dart';
import 'package:nook/data/database.dart';
import 'package:nook/data/tables/notes.dart';
import 'package:nook/features/archive/archive_screen.dart';
import 'package:nook/features/home/widgets/desktop_navigation_sidebar.dart';

void main() {
  testWidgets('SafeBackButton falls back to fallbackRoute when cannot pop',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/tasks',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, __) => const Scaffold(body: Text('Home Target')),
        ),
        GoRoute(
          path: '/tasks',
          builder: (_, __) => Scaffold(
            appBar: AppBar(
              leading: const SafeBackButton(fallbackRoute: '/home'),
              title: const Text('Tasks'),
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Tasks'), findsOneWidget);
    await tester.tap(find.byType(SafeBackButton));
    await tester.pumpAndSettle();

    expect(find.text('Home Target'), findsOneWidget);
  });

  testWidgets('AppShell wide rail exposes Archive, Sync, and Bin/Trash actions',
      (tester) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, __) => const Scaffold(body: Text('Home')),
            ),
            GoRoute(
              path: '/notebooks',
              builder: (_, __) => const Scaffold(body: Text('Notebooks')),
            ),
            GoRoute(
              path: '/tags',
              builder: (_, __) => const Scaffold(body: Text('Tags')),
            ),
            GoRoute(
              path: '/settings',
              builder: (_, __) => const Scaffold(body: Text('Settings')),
            ),
            GoRoute(
              path: '/archive',
              builder: (_, __) => const ArchiveScreen(),
            ),
            GoRoute(
              path: '/sync',
              builder: (_, __) => const Scaffold(body: Text('Sync')),
            ),
            GoRoute(
              path: '/trash',
              builder: (_, __) => const Scaffold(body: Text('Trash')),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byTooltip('Archive'), findsOneWidget);
    expect(find.byTooltip('Nearby Sync'), findsOneWidget);
    expect(find.byTooltip('Bin / Trash'), findsOneWidget);

    await tester.tap(find.byTooltip('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('No archived notes'), findsOneWidget);
  });

  testWidgets(
      'DesktopNavigationSidebar exposes Settings, Archive, Reminders, and Sync',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, __) => Scaffold(
            body: Row(
              children: [
                DesktopNavigationSidebar(
                  selectedType: null,
                  favoritesOnly: false,
                  selectedNotebookId: null,
                  counts: const {
                    null: 0,
                    NoteType.checklist: 0,
                    NoteType.doodle: 0
                  },
                  favoritesCount: 0,
                  onSelectAll: () {},
                  onSelectFavorites: (_) {},
                  onSelectType: (_) {},
                  onSelectNotebook: (_) {},
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, __) => const Scaffold(body: Text('Settings Screen')),
        ),
        GoRoute(
          path: '/archive',
          builder: (_, __) => const ArchiveScreen(),
        ),
        GoRoute(
          path: '/reminders',
          builder: (_, __) => const Scaffold(body: Text('Reminders')),
        ),
        GoRoute(
          path: '/sync',
          builder: (_, __) => const Scaffold(body: Text('Sync')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open Tasks'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Nearby Sync'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings Screen'), findsOneWidget);
  });
}

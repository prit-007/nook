import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
// Needed by third-party packages (talker_flutter, pin_code_fields) that still
// reference Flutter's legacy MaterialLocalizations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy_material
    show DefaultMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';

import 'l10n/generated/app_localizations.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/app_motion.dart';
import 'core/platform/android_intents.dart';
import 'core/platform/home_widget_service.dart';
import 'core/platform/local_reminder_scheduler.dart';
import 'core/providers/biometric_provider.dart';
import 'core/providers/database_provider.dart';
import 'core/providers/talker_provider.dart';
import 'core/providers/theme_provider.dart';
import 'core/router.dart';
import 'core/commands/command_registry.dart';
import 'core/widgets/command_palette.dart';
import 'core/widgets/inactivity_detector.dart';
import 'core/widgets/keyboard_shortcuts.dart';
import 'data/repositories/note_repository.dart';
import 'data/repositories/reminder_repository.dart';
import 'data/tables/notes.dart';
import 'features/security/frosted_shield.dart';
import 'features/templates/template_picker_sheet.dart';
import 'sync/sync_orchestrator.dart';

class NookApp extends ConsumerStatefulWidget {
  const NookApp({super.key});

  /// Global navigator key — allows system tray and global hotkey callbacks
  /// to navigate without a direct BuildContext reference.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  ConsumerState<NookApp> createState() => _NookAppState();
}

class _NookAppState extends ConsumerState<NookApp> with WidgetsBindingObserver {
  StreamSubscription<Uri?>? _widgetSub;
  StreamSubscription<AndroidIntentPayload>? _intentSub;
  final AndroidIntentService _intentService = const AndroidIntentService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindPlatformLaunches();
  }

  void _bindPlatformLaunches() {
    final widgetService = ref.read(homeWidgetServiceProvider);
    _widgetSub = widgetService.widgetClicks.listen(_handleWidgetUri);
    _intentSub = _intentService.intents.listen((payload) {
      unawaited(_handleIntentPayload(payload));
    });

    final scheduler = LocalReminderScheduler();
    unawaited(
      scheduler.initialize(
        onAction: (response) async {
          final actionId = response.actionId;
          final notifId = response.id;
          if (actionId == null || notifId == null || !mounted) return;
          final db = ref.read(databaseProvider);
          await ReminderRepository(db, scheduler: scheduler)
              .handleNotificationAction(
            notificationId: notifId,
            actionId: actionId,
          );
        },
      ).catchError((_) {}),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final initialUri = await widgetService.getInitialLaunchUri();
        if (initialUri != null) {
          _handleWidgetUri(initialUri);
          return;
        }
      } catch (_) {}

      try {
        final initialIntent = await _intentService.initialIntent();
        if (initialIntent != null) {
          await _handleIntentPayload(initialIntent);
        }
      } catch (_) {}
    });
  }

  void _handleWidgetUri(Uri? uri) {
    final route = HomeWidgetService.resolveRouteFromUri(uri);
    if (route == null || !mounted) return;
    ref.read(routerProvider).push(route);
  }

  Future<void> _handleIntentPayload(AndroidIntentPayload payload) async {
    if (!mounted) return;

    // Deep links (nook://note/<id>, nook://capture?type=…) arrive as a VIEW
    // intent. The home-widget plugin only reports its own launch action, so
    // plain deep links are resolved here.
    for (final uri in payload.uris) {
      if (!uri.startsWith('nook://')) continue;
      final route = HomeWidgetService.resolveRouteFromUri(Uri.tryParse(uri));
      if (route == null) continue;
      unawaited(ref.read(routerProvider).push(route));
      return;
    }

    if (!payload.isShare || !payload.hasContent) return;
    final db = ref.read(databaseProvider);
    final repo = NoteRepository(db);
    final rawText = (payload.text ?? '').trim();
    final uriText = payload.uris.isNotEmpty ? payload.uris.join('\n') : '';
    final combined = [
      if (rawText.isNotEmpty) rawText,
      if (uriText.isNotEmpty) uriText,
    ].join('\n\n');
    final deltaJson = jsonEncode({
      'document': {
        'type': 'page',
        'children': [
          for (final line in combined.split('\n'))
            {
              'type': 'paragraph',
              'data': {
                'delta': [
                  if (line.isNotEmpty) {'insert': line},
                ],
              },
            },
        ],
      },
    });
    final note = await repo.createNote(
      title: (payload.subject ?? payload.title ?? '').trim(),
      type: NoteType.text,
      deviceOriginId: 'local',
      deltaContent: deltaJson,
      plainText: combined,
    );
    if (!mounted) return;
    unawaited(ref.read(routerProvider).push('/note/${note.id}'));
  }

  Future<void> _refreshWidgetOnResume() async {
    try {
      final db = ref.read(databaseProvider);
      final notes = await NoteRepository(db).getAllNotes();
      await ref.read(homeWidgetServiceProvider).syncWidgetContent(
            notes: notes,
            database: db,
          );
    } catch (_) {}
  }

  @override
  void dispose() {
    _widgetSub?.cancel();
    _intentSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    talker.debug('App lifecycle → $state');
    final gate = ref.read(biometricGateProvider);
    switch (state) {
      case AppLifecycleState.resumed:
        gate.onAppResumed();
        unawaited(_refreshWidgetOnResume());
      case AppLifecycleState.paused:
        gate.onAppPaused();
        // Stop any active sync when the app is backgrounded — discovery
        // sockets, Wi-Fi Direct groups, and in-flight transfers would
        // otherwise leak resources or break silently when the OS suspends
        // network access.
        unawaited(_stopSyncIfActive());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        gate.onAppPaused();
      default:
        break;
    }
  }

  Future<void> _stopSyncIfActive() async {
    try {
      final syncState = ref.read(syncOrchestratorProvider);
      if (syncState.phase != SyncPhase.idle) {
        talker.info('Stopping active sync on app background');
        await ref.read(syncOrchestratorProvider.notifier).stop();
      }
    } catch (e) {
      talker.warning('Failed to stop sync on background: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final themePref = ref.watch(themePreferenceProvider);
    Animate.defaultDuration = themePref.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 300);
    final router = ref.watch(routerProvider);
    final seed = themePref.seedColor;
    final locale = Localizations.maybeLocaleOf(context) ??
        View.of(context).platformDispatcher.locale;

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Nook',
      theme: themePref.highContrast
          ? HighContrastTheme.build(Brightness.light, locale: locale)
          : buildLightTheme(seed, locale: locale),
      darkTheme: themePref.highContrast
          ? HighContrastTheme.build(Brightness.dark, locale: locale)
          : buildDarkTheme(
              seed,
              amoled: themePref.amoledDark,
              locale: locale,
            ),
      highContrastTheme: HighContrastTheme.build(
        Brightness.light,
        locale: locale,
      ),
      highContrastDarkTheme: HighContrastTheme.build(
        Brightness.dark,
        locale: locale,
      ),
      themeMode: themePref.themeMode,
      themeAnimationDuration:
          themePref.reduceMotion ? Duration.zero : AppMotion.medium3,
      themeAnimationCurve: AppMotion.standardEasing,
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        legacy_material.DefaultMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        AppFlowyEditorLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => NookKeyboardShortcuts(
        onOpenPalette: () {
          final commands = buildDefaultCommands(
            CommandPaletteActions(
              onCreateNote: (type) {
                context.push('/note/new?type=${type.name}');
              },
              onFromTemplate: () => showTemplatePickerSheet(context),
              onLockNow: () {
                final gate = ref.read(biometricGateProvider);
                if (gate.enabled) gate.lock();
              },
              onToggleTheme: () {
                final theme = ref.read(themePreferenceProvider);
                final next = theme.themeMode == ThemeMode.dark
                    ? ThemeMode.light
                    : ThemeMode.dark;
                theme.setThemeMode(next);
              },
            ),
          );
          unawaited(
            showCommandPalette(
              context,
              commands: commands,
              onExecute: (command, appContext) {
                final type = command.onCreateNoteType;
                if (type != null) {
                  appContext.push('/note/new?type=${type.name}');
                  return;
                }
                command.onRun?.call(appContext);
              },
            ),
          );
        },
        child: InactivityDetector(
          child: Stack(
            children: [
              child ?? const SizedBox.shrink(),
              const FrostedShield(),
            ],
          ),
        ),
      ),
    );
  }
}

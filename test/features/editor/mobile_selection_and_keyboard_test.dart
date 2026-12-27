import 'dart:async';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nook/features/editor/editor_body.dart';

void main() {
  group('Mobile selection menu & keyboard inset scrolling', () {
    Widget buildEditor({
      required EditorState editorState,
      bool readOnly = false,
    }) {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4));
      return MaterialApp(
        localizationsDelegates: const [
          AppFlowyEditorLocalizations.delegate,
        ],
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: EditorBody(
            editorState: editorState,
            note: null,
            noteScheme: scheme,
            dynamicTextTheme: Typography.material2021().black,
            paperStyle: NotePaperStyle.blank,
            readOnly: readOnly,
            onInsertDoodle: () {},
          ),
        ),
      );
    }

    testWidgets(
      'non-collapsed selection on mobile displays Copy/Cut/Paste/Select all toolbar (#109)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        final doc = Document.blank()
          ..insert([0], [paragraphNode(text: 'Hello Nook world')]);
        final editorState = EditorState(document: doc);
        addTearDown(editorState.dispose);

        await tester.pumpWidget(buildEditor(editorState: editorState));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        unawaited(editorState.updateSelectionWithReason(
          Selection(
            start: Position(path: [0], offset: 0),
            end: Position(path: [0], offset: 5),
          ),
          reason: SelectionUpdateReason.uiEvent,
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
        expect(find.text('Cut'), findsOneWidget);
        expect(find.text('Paste'), findsOneWidget);
        expect(find.text('Select all'), findsOneWidget);
      },
    );

    testWidgets(
      'read-only selection on mobile shows Copy and Select all without Cut/Paste',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        final doc = Document.blank()
          ..insert([0], [paragraphNode(text: 'Readonly note text')]);
        final editorState = EditorState(document: doc);
        addTearDown(editorState.dispose);

        await tester.pumpWidget(
          buildEditor(editorState: editorState, readOnly: true),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        unawaited(editorState.updateSelectionWithReason(
          Selection(
            start: Position(path: [0], offset: 0),
            end: Position(path: [0], offset: 8),
          ),
          reason: SelectionUpdateReason.uiEvent,
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
        expect(find.text('Select all'), findsOneWidget);
        expect(find.text('Cut'), findsNothing);
        expect(find.text('Paste'), findsNothing);
      },
    );

    testWidgets(
      'opening soft keyboard scrolls active bottom selection into view (#108)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        final nodes = List.generate(
          60,
          (i) => paragraphNode(text: 'Line $i of a long note'),
        );
        final doc = Document.blank()..insert([0], nodes);
        final editorState = EditorState(document: doc);
        addTearDown(editorState.dispose);

        tester.view.viewInsets = FakeViewPadding.zero;
        addTearDown(tester.view.resetViewInsets);

        await tester.pumpWidget(buildEditor(editorState: editorState));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Tap near the bottom of the visible 600px viewport while the keyboard
        // is closed (at y = 480, which will be covered when 320px keyboard opens).
        await tester.tapAt(const Offset(100, 480));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final offsetBeforeKeyboard =
            editorState.service.scrollService?.dy ?? 0.0;

        // Soft keyboard opens (320 logical px bottom inset).
        tester.view.viewInsets = FakeViewPadding(
          bottom: 320 * tester.view.devicePixelRatio,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();

        final offsetAfterKeyboard =
            editorState.scrollableState?.position.pixels ??
                editorState.service.scrollService?.dy ??
                0.0;
        expect(offsetAfterKeyboard, greaterThan(offsetBeforeKeyboard));
      },
    );
  });
}

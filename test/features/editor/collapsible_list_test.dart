import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nook/features/editor/editor_body.dart';
import 'package:nook/features/editor/editor_toolbar.dart';
import 'package:nook/features/editor/widgets/collapsible_block.dart';

void main() {
  group('Collapsible / Toggle Lists (#112)', () {
    Widget buildEditor(EditorState editorState) {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4));
      return MaterialApp(
        localizationsDelegates: const [
          AppFlowyEditorLocalizations.delegate,
        ],
        home: Scaffold(
          body: EditorBody(
            editorState: editorState,
            note: null,
            noteScheme: scheme,
            dynamicTextTheme: Typography.material2021().black,
            paperStyle: NotePaperStyle.blank,
            onInsertDoodle: () {},
          ),
        ),
      );
    }

    testWidgets(
        'renders nested children when expanded and hides when collapsed',
        (tester) async {
      final toggle = collapsibleNode(
        title: 'Project Tasks',
        collapsed: false,
        children: [
          paragraphNode(text: 'Draft architecture'),
          paragraphNode(text: 'Write regression tests'),
        ],
      );
      final doc = Document.blank()..insert([0], [toggle]);
      final editorState = EditorState(document: doc);
      addTearDown(editorState.dispose);

      await tester.pumpWidget(buildEditor(editorState));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('Project Tasks', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Draft architecture', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Write regression tests', findRichText: true),
        findsOneWidget,
      );

      // Tap the toggle chevron (GestureDetector inside CollapsibleBlockComponentWidget)
      await tester.tap(
        find
            .descendant(
              of: find.byType(CollapsibleBlockComponentWidget),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('Project Tasks', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Draft architecture', findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining('Write regression tests', findRichText: true),
        findsNothing,
      );
      // Collapsed count badge shows child count
      expect(find.text('2'), findsOneWidget);

      // Tap again to expand
      await tester.tap(
        find
            .descendant(
              of: find.byType(CollapsibleBlockComponentWidget),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('Draft architecture', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Write regression tests', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('NookBlocksMenu includes Toggle list and converts paragraph',
        (tester) async {
      final doc = Document.blank()..insert([0], [paragraphNode(text: 'Item')]);
      final editorState = EditorState(document: doc);
      addTearDown(editorState.dispose);

      final selection = Selection.collapsed(Position(path: [0], offset: 0));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MobileToolbarTheme(
              toolbarHeight: 54,
              borderRadius: 12,
              buttonHeight: 42,
              buttonSpacing: 10,
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              iconColor: Colors.black,
              itemHighlightColor: Colors.deepPurple,
              primaryColor: Colors.deepPurple,
              onPrimaryColor: Colors.white,
              itemOutlineColor: Colors.grey,
              child: NookBlocksMenu(
                editorState: editorState,
                selection: selection,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Toggle list'), findsOneWidget);
      await tester.tap(find.text('Toggle list'));
      await tester.pump();

      final updated = editorState.getNodeAtPath([0]);
      expect(updated?.type, equals(CollapsibleBlockKeys.type));
      expect(updated?.attributes[CollapsibleBlockKeys.collapsed], isFalse);
    });

    test('formatDoubleGreaterThanToCollapsible converts >> into toggle list',
        () async {
      final doc = Document.blank()..insert([0], [paragraphNode(text: '>>')]);
      final editorState = EditorState(document: doc);
      addTearDown(editorState.dispose);

      editorState.selection =
          Selection.collapsed(Position(path: [0], offset: 2));

      final handled =
          await formatDoubleGreaterThanToCollapsible.handler(editorState);
      expect(handled, isTrue);

      final node = editorState.getNodeAtPath([0]);
      expect(node?.type, equals(CollapsibleBlockKeys.type));
      expect(node?.children, isNotEmpty);
      expect(node?.children.first.type, equals(ParagraphBlockKeys.type));
    });
  });
}

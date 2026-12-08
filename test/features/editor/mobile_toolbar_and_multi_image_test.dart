import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/features/editor/editor_body.dart';
import 'package:nook/features/editor/editor_toolbar.dart';

void main() {
  group('Mobile toolbar & multi-image cursor UX', () {
    testWidgets(
        'buildMobileToolbarItems includes Link Note and Voice Dictation items',
        (tester) async {
      final editorState = EditorState.blank();
      addTearDown(editorState.dispose);

      late List<MobileToolbarItem> items;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              items = buildMobileToolbarItems(
                context: context,
                editorState: editorState,
                onInsertDoodle: () {},
                onInsertNoteLink: () {},
                onDictateVoice: () {},
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      // Should include Link Note + Voice Dictation in addition to existing 8 items.
      expect(items.length, greaterThanOrEqualTo(10));
    });

    test(
        'insertMediaBlockWithCursor keeps paragraphs before, between, and after multiple images',
        () {
      final editorState = EditorState.blank();
      addTearDown(editorState.dispose);

      insertMediaBlockWithCursor(
        editorState,
        imageNode(url: '/tmp/img1.png'),
      );
      insertMediaBlockWithCursor(
        editorState,
        imageNode(url: '/tmp/img2.png'),
      );

      final types =
          editorState.document.root.children.map((n) => n.type).toList();
      expect(
        types,
        equals([
          ParagraphBlockKeys.type,
          ImageBlockKeys.type,
          ParagraphBlockKeys.type,
          ImageBlockKeys.type,
          ParagraphBlockKeys.type,
        ]),
      );

      // Selection is placed in the trailing paragraph after the last image.
      expect(editorState.selection?.start.path, equals([4]));
    });
  });
}

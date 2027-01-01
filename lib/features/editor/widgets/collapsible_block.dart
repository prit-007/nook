import 'dart:async';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/note_theme_scope.dart';

/// Attribute keys for the Collapsible section block component.
class CollapsibleBlockKeys {
  const CollapsibleBlockKeys._();

  static const String type = 'collapsible';
  static const String collapsed = 'collapsed';
}

/// Creates a Collapsible section [Node].
Node collapsibleNode({
  String title = '',
  bool collapsed = false,
  Iterable<Node> children = const [],
}) {
  return Node(
    type: CollapsibleBlockKeys.type,
    attributes: {
      CollapsibleBlockKeys.collapsed: collapsed,
      blockComponentDelta: (Delta()..insert(title)).toJson(),
    },
    children: children,
  );
}

/// Character shortcut that converts `>> ` at the start of a paragraph into
/// a collapsible toggle list with an editable nested child item.
final CharacterShortcutEvent formatDoubleGreaterThanToCollapsible =
    CharacterShortcutEvent(
  key: 'format double greater-than to collapsible toggle list',
  character: ' ',
  handler: (editorState) async {
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) return false;
    final node = editorState.getNodeAtPath(selection.start.path);
    if (node == null || node.type != ParagraphBlockKeys.type) return false;
    final plain = node.delta?.toPlainText() ?? '';
    if (plain != '>>') return false;

    final transaction = editorState.transaction;
    transaction.updateNode(node, {
      CollapsibleBlockKeys.collapsed: false,
      blockComponentDelta: Delta().toJson(),
    });
    // Convert node type by replacing with a collapsible node containing
    // any existing children or a fresh child paragraph.
    final replacement = collapsibleNode(
      collapsed: false,
      children: node.children.isNotEmpty
          ? node.children.map((c) => c.deepCopy()).toList()
          : [paragraphNode()],
    );
    transaction
      ..insertNode(node.path, replacement)
      ..deleteNode(node)
      ..afterSelection = Selection.collapsed(Position(path: node.path));
    await editorState.apply(transaction);
    return true;
  },
);

/// Builder mapping collapsible nodes to [CollapsibleBlockComponentWidget].
class CollapsibleBlockComponentBuilder extends BlockComponentBuilder {
  CollapsibleBlockComponentBuilder({super.configuration});

  @override
  BlockComponentWidget build(BlockComponentContext blockComponentContext) {
    final node = blockComponentContext.node;
    return CollapsibleBlockComponentWidget(
      key: node.key,
      node: node,
      configuration: configuration,
      showActions: showActions(node),
      actionBuilder: (context, state) => actionBuilder(
        blockComponentContext,
        state,
      ),
      actionTrailingBuilder: (context, state) => actionTrailingBuilder(
        blockComponentContext,
        state,
      ),
    );
  }

  @override
  BlockComponentValidate get validate => (node) => node.delta != null;
}

class CollapsibleBlockComponentWidget extends BlockComponentStatefulWidget {
  const CollapsibleBlockComponentWidget({
    super.key,
    required super.node,
    super.showActions,
    super.actionBuilder,
    super.actionTrailingBuilder,
    super.configuration = const BlockComponentConfiguration(),
  });

  @override
  State<CollapsibleBlockComponentWidget> createState() =>
      _CollapsibleBlockComponentWidgetState();
}

class _CollapsibleBlockComponentWidgetState
    extends State<CollapsibleBlockComponentWidget>
    with
        SelectableMixin,
        DefaultSelectableMixin,
        BlockComponentConfigurable,
        BlockComponentBackgroundColorMixin,
        NestedBlockComponentStatefulWidgetMixin,
        BlockComponentTextDirectionMixin,
        BlockComponentAlignMixin {
  @override
  final forwardKey = GlobalKey(debugLabel: 'collapsible_rich_text');

  @override
  GlobalKey<State<StatefulWidget>> get containerKey => widget.node.key;

  @override
  GlobalKey<State<StatefulWidget>> blockComponentKey = GlobalKey(
    debugLabel: CollapsibleBlockKeys.type,
  );

  @override
  BlockComponentConfiguration get configuration => widget.configuration;

  @override
  Node get node => widget.node;

  @override
  Widget build(BuildContext context) {
    final isCollapsed =
        node.attributes[CollapsibleBlockKeys.collapsed] as bool? ?? false;
    if (node.children.isEmpty || isCollapsed) {
      return buildComponent(context, withBackgroundColor: true);
    }
    return buildComponentWithChildren(context);
  }

  @override
  Widget buildComponent(
    BuildContext context, {
    bool withBackgroundColor = true,
  }) {
    final scheme = NoteThemeScope.of(context);
    final isCollapsed =
        node.attributes[CollapsibleBlockKeys.collapsed] as bool? ?? false;
    final childCount = node.children.length;
    final textDir = calculateTextDirection(
      layoutDirection: Directionality.maybeOf(context),
    );

    Widget child = Container(
      decoration: withBackgroundColor ? decoration : null,
      key: blockComponentKey,
      padding: padding,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              final transaction = editorState.transaction;
              transaction.updateNode(node, {
                CollapsibleBlockKeys.collapsed: !isCollapsed,
              });
              unawaited(editorState.apply(transaction));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: HugeIcon(
                icon: isCollapsed
                    ? HugeIcons.strokeRoundedArrowRight01
                    : HugeIcons.strokeRoundedArrowDown01,
                size: 18,
                color: scheme.primary,
              ),
            ),
          ),
          Expanded(
            child: AppFlowyRichText(
              key: forwardKey,
              delegate: this,
              node: widget.node,
              editorState: editorState,
              textAlign: alignment?.toTextAlign ?? textAlign,
              placeholderText: 'Toggle list...',
              textSpanDecorator: (textSpan) => textSpan.updateTextStyle(
                textStyleWithTextSpan(textSpan: textSpan).copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              placeholderTextSpanDecorator: (textSpan) =>
                  textSpan.updateTextStyle(
                placeholderTextStyleWithTextSpan(textSpan: textSpan),
              ),
              textDirection: textDir,
              cursorColor: editorState.editorStyle.cursorColor,
              selectionColor: editorState.editorStyle.selectionColor,
              cursorWidth: editorState.editorStyle.cursorWidth,
            ),
          ),
          if (isCollapsed && childCount > 0)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$childCount',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    child = BlockSelectionContainer(
      node: node,
      delegate: this,
      listenable: editorState.selectionNotifier,
      remoteSelection: editorState.remoteSelections,
      blockColor: editorState.editorStyle.selectionColor,
      supportTypes: const [BlockSelectionType.block],
      child: child,
    );

    return child;
  }
}

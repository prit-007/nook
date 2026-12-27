import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nook/features/doodle/doodle_canvas.dart';
import 'package:nook/features/doodle/doodle_canvas_screen.dart';
import 'package:nook/features/doodle/doodle_controller.dart';
import 'package:nook/features/doodle/doodle_input_policy.dart';

Widget buildCanvas(DoodleController controller,
    {required ValueChanged<double> onPinchScale}) {
  return MaterialApp(
    home: Scaffold(
      body: DoodleCanvas(
        controller: controller,
        policy: DoodleInputPolicy(),
        onPinchScale: onPinchScale,
      ),
    ),
  );
}

void main() {
  group('Pinch-zoom', () {
    testWidgets('pinch-in increases scale', (tester) async {
      final controller = DoodleController();
      addTearDown(controller.dispose);

      double lastScale = 1.0;
      await tester.pumpWidget(
        buildCanvas(controller, onPinchScale: (s) => lastScale = s),
      );

      // Two fingers start 100px apart, move to 150px apart -> scale 1.5
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 1,
          position: Offset(50, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 2,
          position: Offset(150, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 1,
          position: Offset(25, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 2,
          position: Offset(175, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      // Distance went from 100 to 150 -> ratio 1.5
      expect(lastScale, closeTo(1.5, 0.01));
    });

    testWidgets('pinch-out decreases scale', (tester) async {
      final controller = DoodleController();
      addTearDown(controller.dispose);

      double lastScale = 1.0;
      await tester.pumpWidget(
        buildCanvas(controller, onPinchScale: (s) => lastScale = s),
      );

      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 1,
          position: Offset(50, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 2,
          position: Offset(150, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 1,
          position: Offset(75, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 2,
          position: Offset(125, 50),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      // Distance went from 100 to 50 -> ratio 0.5
      expect(lastScale, closeTo(0.5, 0.01));
    });

    testWidgets(
        'DoodleCanvasScreen pinch does not compound across move events or get stuck',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DoodleCanvasScreen(noteId: 'note-zoom-test'),
          ),
        ),
      );
      await tester.pump();

      double currentTransformScale() {
        final transform = tester.widget<Transform>(
          find
              .ancestor(
                of: find.byType(DoodleCanvas),
                matching: find.byType(Transform),
              )
              .first,
        );
        return transform.transform.getMaxScaleOnAxis();
      }

      expect(currentTransformScale(), closeTo(1.0, 0.001));

      // Two fingers start 100px apart near the center of the canvas.
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 1,
          position: Offset(350, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 2,
          position: Offset(450, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      // Spread gradually across 5 move events from 100px to 150px (ratio 1.5).
      for (var step = 1; step <= 5; step++) {
        final halfExpand = step * 5.0; // +10px total per step
        tester.binding.handlePointerEvent(
          PointerMoveEvent(
            pointer: 1,
            position: Offset(350 - halfExpand, 300),
            kind: PointerDeviceKind.touch,
          ),
        );
        tester.binding.handlePointerEvent(
          PointerMoveEvent(
            pointer: 2,
            position: Offset(450 + halfExpand, 300),
            kind: PointerDeviceKind.touch,
          ),
        );
        await tester.pump();
      }

      // Should settle smoothly at 1.5 (NOT compound exponentially to 3.0).
      expect(currentTransformScale(), closeTo(1.5, 0.02));

      // Reverse direction immediately back to 110px (ratio 1.1) -> no deadzone.
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 1,
          position: Offset(345, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 2,
          position: Offset(455, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      expect(currentTransformScale(), closeTo(1.1, 0.02));

      // Release both pointers, then start a second pinch from 1.1x.
      tester.binding.handlePointerEvent(
        const PointerUpEvent(pointer: 1, position: Offset(345, 300)),
      );
      tester.binding.handlePointerEvent(
        const PointerUpEvent(pointer: 2, position: Offset(455, 300)),
      );
      await tester.pump();

      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 3,
          position: Offset(350, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerDownEvent(
          pointer: 4,
          position: Offset(450, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      // Double distance (ratio 2.0) from base 1.1 -> 2.2x.
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 3,
          position: Offset(300, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      tester.binding.handlePointerEvent(
        const PointerMoveEvent(
          pointer: 4,
          position: Offset(500, 300),
          kind: PointerDeviceKind.touch,
        ),
      );
      await tester.pump();

      expect(currentTransformScale(), closeTo(2.2, 0.02));
    });
  });
}

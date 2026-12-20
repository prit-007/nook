import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';

/// A back button that pops the current route when possible, or falls back to
/// [fallbackRoute] via `context.go` so users are never stranded without a back
/// target (e.g. after `context.go`, command-palette jumps, or deep links).
class SafeBackButton extends StatelessWidget {
  const SafeBackButton({
    super.key,
    this.fallbackRoute = '/home',
    this.color,
    this.tooltip = 'Back',
  });

  final String fallbackRoute;
  final Color? color;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: HugeIcon(
        icon: HugeIcons.strokeRoundedArrowLeft01,
        size: 24,
        color: color ?? Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: () {
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          if (router.canPop()) {
            router.pop();
          } else {
            router.go(fallbackRoute);
          }
          return;
        }
        Navigator.maybeOf(context)?.maybePop();
      },
    );
  }
}

/// Centers [child] within [maxWidth] on wide tablet/desktop viewports so
/// single-column screens remain readable instead of stretching edge-to-edge.
class DesktopConstrainedBody extends StatelessWidget {
  const DesktopConstrainedBody({
    super.key,
    required this.child,
    this.maxWidth = 760,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

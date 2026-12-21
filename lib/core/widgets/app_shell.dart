import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';

import 'dart:math';
import 'dart:ui';

import '../adaptive_breakpoints.dart';
import '../theme/app_motion.dart';
import '../theme/nook_tokens.dart';
import 'animated_squircle.dart';
import 'dock_safe_area.dart';

/// Material 3 window size class based on width.

/// Responsive navigation shell with magical micro-animations.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/home')) return 0;
    if (location.startsWith('/notebooks')) return 1;
    if (location.startsWith('/tags')) return 2;
    if (location.startsWith('/settings') ||
        location.startsWith('/trash') ||
        location.startsWith('/archive') ||
        location.startsWith('/reminders') ||
        location.startsWith('/tasks') ||
        location.startsWith('/sync')) {
      return 3;
    }
    return 0;
  }

  void _onTap(BuildContext context, int index) {
    HapticFeedback.selectionClick();
    switch (index) {
      case 0:
        context.go('/home');
      case 1:
        context.go('/notebooks');
      case 2:
        context.go('/tags');
      case 3:
        context.go('/settings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final sizeClass = _windowSizeClass(width);
    final isWide = sizeClass != WindowSizeClass.compact;
    final isThreePane = AdaptiveBreakpoints.supportsThreePane(context);
    final location = GoRouterState.of(context).matchedLocation;
    final isHomeThreePane = isThreePane && location.startsWith('/home');
    final selectedIndex = _currentIndex(context);
    final displayFeatures = MediaQuery.displayFeaturesOf(context);

    if (isHomeThreePane) {
      // Three-pane desktop layout: DesktopNavigationSidebar in HomeScreen replaces NavigationRail
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(child: child),
      );
    }

    if (isWide) {
      return _WideShell(
        selectedIndex: selectedIndex,
        onTap: (i) => _onTap(context, i),
        displayFeatures: displayFeatures,
        child: child,
      );
    }

    return _MobileShell(
      selectedIndex: selectedIndex,
      onTap: (i) => _onTap(context, i),
      child: child,
    );
  }

  /// Material 3 window size class based on width.
  WindowSizeClass _windowSizeClass(double width) {
    if (width < 600) return WindowSizeClass.compact;
    if (width < 840) return WindowSizeClass.medium;
    if (width < 1200) return WindowSizeClass.expanded;
    return WindowSizeClass.large;
  }
}

// ---------------------------------------------------------------------------
// Mobile: Floating Glassmorphism Dock with Spring Physics
// ---------------------------------------------------------------------------

class _MobileShell extends StatelessWidget {
  const _MobileShell({
    required this.selectedIndex,
    required this.onTap,
    required this.child,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final dockHeight = 72.0 + 24.0 + bottomInset;

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: DockSafeArea(
        bottom: dockHeight,
        child: child,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
          child: RepaintBoundary(
            child: Container(
              height: 72,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.85),
                borderRadius: context.tokens.borderRadiusPill,
                border: Border.all(
                  color: context.tokens.dockBorder,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: context.tokens.dockShadow,
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedAlign(
                    key: const ValueKey('gliding-dock-pill'),
                    alignment: Alignment(-1.0 + (2.0 * selectedIndex / 3.0), 0),
                    duration: AppMotion.standard,
                    curve: AppMotion.emphasizedDecelerate,
                    child: FractionallySizedBox(
                      widthFactor: 0.25,
                      child: Center(
                        child: Container(
                          height: 44,
                          width: 64,
                          decoration: ShapeDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            shape: const SquircleBorder(
                              cornerRadius: NookTokens.kRadiusMd,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      _DockItem(
                        icon: HugeIcons.strokeRoundedHome01,
                        activeIcon: HugeIcons.strokeRoundedHome02,
                        label: 'Home',
                        isSelected: selectedIndex == 0,
                        onTap: () => onTap(0),
                      ),
                      _DockItem(
                        icon: HugeIcons.strokeRoundedBook01,
                        activeIcon: HugeIcons.strokeRoundedBook02,
                        label: 'Notebooks',
                        isSelected: selectedIndex == 1,
                        onTap: () => onTap(1),
                      ),
                      _DockItem(
                        icon: HugeIcons.strokeRoundedTag01,
                        activeIcon: HugeIcons.strokeRoundedTag02,
                        label: 'Tags',
                        isSelected: selectedIndex == 2,
                        onTap: () => onTap(2),
                      ),
                      _DockItem(
                        icon: HugeIcons.strokeRoundedSettings01,
                        activeIcon: HugeIcons.strokeRoundedSettings02,
                        label: 'Settings',
                        isSelected: selectedIndex == 3,
                        onTap: () => onTap(3),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatefulWidget {
  const _DockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final List<List<dynamic>> activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_DockItem> createState() => _DockItemState();
}

class _DockItemState extends State<_DockItem> {
  static const _selectionDuration = AppMotion.medium1;
  static const _iconSwapDuration = AppMotion.short4;

  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = widget.isSelected ? widget.activeIcon : widget.icon;

    return Expanded(
      child: Semantics(
        label: widget.label,
        button: true,
        selected: widget.isSelected,
        onTap: widget.onTap,
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: widget.onTap,
            onTapDown: (_) => setState(() => _isPressed = true),
            onTapUp: (_) => setState(() => _isPressed = false),
            onTapCancel: () => setState(() => _isPressed = false),
            radius: 36,
            highlightShape: BoxShape.rectangle,
            borderRadius: context.tokens.borderRadiusPill,
            splashColor: scheme.primary.withValues(alpha: 0.12),
            highlightColor: scheme.primary.withValues(alpha: 0.08),
            focusColor: scheme.primary.withValues(alpha: 0.15),
            hoverColor: scheme.primary.withValues(alpha: 0.06),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: AnimatedScale(
                scale: _isPressed ? 0.92 : 1.0,
                duration: AppMotion.short3,
                curve: AppMotion.emphasizedDecelerate,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      child: AnimatedSwitcher(
                        duration: _iconSwapDuration,
                        switchInCurve: AppMotion.emphasizedDecelerate,
                        switchOutCurve: AppMotion.emphasizedAccelerate,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.7, end: 1.0)
                                .animate(animation),
                            child: child,
                          ),
                        ),
                        child: HugeIcon(
                          key: ValueKey(icon),
                          icon: icon,
                          size: 24,
                          color: widget.isSelected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedDefaultTextStyle(
                          duration: _selectionDuration,
                          curve: AppMotion.emphasizedDecelerate,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: widget.isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: widget.isSelected
                                ? scheme.primary
                                : scheme.onSurfaceVariant
                                    .withValues(alpha: 0.8),
                            letterSpacing: 0.2,
                          ),
                          child: Text(widget.label, maxLines: 1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wide (tablet / desktop / web): Fluid NavigationRail
// ---------------------------------------------------------------------------

class _WideShell extends StatelessWidget {
  const _WideShell({
    required this.selectedIndex,
    required this.onTap,
    required this.child,
    this.displayFeatures = const [],
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;
  final Widget child;
  final List<DisplayFeature> displayFeatures;

  static const _destinations = [
    NavigationRailDestination(
      icon: HugeIcon(icon: HugeIcons.strokeRoundedHome01, size: 26),
      selectedIcon: HugeIcon(icon: HugeIcons.strokeRoundedHome02, size: 26),
      label: Text('Home'),
    ),
    NavigationRailDestination(
      icon: HugeIcon(icon: HugeIcons.strokeRoundedBook01, size: 26),
      selectedIcon: HugeIcon(icon: HugeIcons.strokeRoundedBook02, size: 26),
      label: Text('Notebooks'),
    ),
    NavigationRailDestination(
      icon: HugeIcon(icon: HugeIcons.strokeRoundedTag01, size: 26),
      selectedIcon: HugeIcon(icon: HugeIcons.strokeRoundedTag02, size: 26),
      label: Text('Tags'),
    ),
    NavigationRailDestination(
      icon: HugeIcon(icon: HugeIcons.strokeRoundedSettings01, size: 26),
      selectedIcon: HugeIcon(icon: HugeIcons.strokeRoundedSettings02, size: 26),
      label: Text('Settings'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Foldable/hinge awareness: pad content away from display features.
    final featurePadding = EdgeInsets.only(
      right: displayFeatures.where((f) {
        final type = f.type;
        return type == DisplayFeatureType.fold ||
            type == DisplayFeatureType.hinge;
      }).fold<double>(
        0,
        (prev, f) {
          final bounds = f.bounds;
          return max(prev, bounds.width);
        },
      ),
    );

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  right: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(
                        child: NavigationRail(
                          minWidth: 80,
                          selectedIndex: selectedIndex,
                          onDestinationSelected: onTap,
                          backgroundColor: Colors.transparent,
                          indicatorColor:
                              scheme.primary.withValues(alpha: 0.12),
                          indicatorShape: RoundedRectangleBorder(
                            borderRadius: context.tokens.borderRadiusMd,
                          ),
                          selectedIconTheme:
                              IconThemeData(color: scheme.primary),
                          unselectedIconTheme:
                              IconThemeData(color: scheme.onSurfaceVariant),
                          selectedLabelTextStyle: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            fontSize: 13,
                          ),
                          unselectedLabelTextStyle: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          labelType: NavigationRailLabelType.all,
                          leading: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.primary.withValues(alpha: 0.2),
                                ),
                              ),
                              child: HugeIcon(
                                icon: HugeIcons.strokeRoundedFlash,
                                size: 28,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          destinations: _destinations,
                          trailing: Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const HugeIcon(
                                        icon: HugeIcons.strokeRoundedWifi01,
                                        size: 22,
                                      ),
                                      tooltip: 'Nearby Sync',
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        context.push('/sync');
                                      },
                                    ),
                                    const SizedBox(height: 4),
                                    IconButton(
                                      icon: const HugeIcon(
                                        icon: HugeIcons.strokeRoundedArchive,
                                        size: 22,
                                      ),
                                      tooltip: 'Archive',
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        context.push('/archive');
                                      },
                                    ),
                                    const SizedBox(height: 4),
                                    IconButton(
                                      icon: const HugeIcon(
                                        icon: HugeIcons.strokeRoundedDelete01,
                                        size: 22,
                                      ),
                                      tooltip: 'Bin / Trash',
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        context.push('/trash');
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: Padding(
                padding: featurePadding,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

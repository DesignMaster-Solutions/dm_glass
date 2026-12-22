import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'glass_surface.dart';

/// One tab of a [GlassTabBar].
class GlassNavItem {
  const GlassNavItem({required this.icon, required this.label, this.selectedIcon});

  final Widget icon;
  final Widget? selectedIcon;
  final String label;
}

/// Tab bar on glass with ONE bubble that flows from the current tab to the
/// next one, like the system tab bars: a spring carries it (with a little
/// overshoot), it stretches along the way and lifts while dragged, and the
/// icon under it takes the selected color as it passes.
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.selectedColor,
    this.axis = Axis.horizontal,
    this.showLabels,
    this.foreground,
    this.tint,
    super.key,
  });

  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Brand color of the bubble and of the selected icon/label.
  final Color selectedColor;
  final Axis axis;

  /// Labels under the icons. Default: on for horizontal, off for vertical.
  final bool? showLabels;

  /// Color of the unselected icons/labels. Default: onSurface.
  final Color? foreground;

  /// Fill of the glass. Default: see [GlassSurface].
  final Color? tint;

  /// Main-axis size of each tab in a vertical bar.
  static const double verticalItemExtent = 52;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> with SingleTickerProviderStateMixin {
  // Bubble position in tab units (0 = first tab), fractional while moving.
  late final AnimationController _pos = AnimationController.unbounded(
    vsync: this,
    value: widget.currentIndex.toDouble(),
  );
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 27);
  bool _dragging = false;
  double _dragVelocity = 0;
  int _hover = 0;

  bool get _vertical => widget.axis == Axis.vertical;

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (!_dragging && widget.currentIndex != old.currentIndex) _flowTo(widget.currentIndex);
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _flowTo(int index, {double velocity = 0}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pos.value = index.toDouble();
      return;
    }
    _pos.animateWith(SpringSimulation(_spring, _pos.value, index.toDouble(), velocity));
  }

  void _select(int index) {
    if (index != widget.currentIndex) HapticFeedback.selectionClick();
    // The bubble moves when the parent hands back the new currentIndex
    // (didUpdateWidget); if it keeps the tab, the bubble stays put.
    widget.onSelected(index);
  }

  double _toUnits(double local, double extent) => (local / extent - 0.5).clamp(-0.25, widget.items.length - 0.75);

  void _dragStart(double local, double extent) {
    _pos.stop();
    setState(() => _dragging = true);
    _pos.value = _toUnits(local, extent);
    _hover = _pos.value.round();
  }

  void _dragUpdate(double local, double delta, double extent) {
    _pos.value = _toUnits(local, extent);
    _dragVelocity = delta / extent * 60;
    final hover = _pos.value.round().clamp(0, widget.items.length - 1);
    if (hover != _hover) {
      _hover = hover;
      HapticFeedback.selectionClick();
    }
  }

  void _dragEnd(double velocity, double extent) {
    setState(() => _dragging = false);
    _dragVelocity = 0;
    final target = _pos.value.round().clamp(0, widget.items.length - 1);
    _flowTo(target, velocity: velocity / extent);
    if (target != widget.currentIndex) widget.onSelected(target);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    final showLabels = widget.showLabels ?? !_vertical;
    final fg = widget.foreground ?? Theme.of(context).colorScheme.onSurface;
    final crossSize = _vertical ? 50.0 : (showLabels ? 62.0 : 54.0);

    return GlassSurface(
      tint: widget.tint,
      child: LayoutBuilder(
        builder: (context, box) {
          final main = _vertical ? GlassTabBar.verticalItemExtent * n : box.maxWidth;
          final extent = main / n;
          double local(Offset p) => _vertical ? p.dy : p.dx;
          void onStart(DragStartDetails d) => _dragStart(local(d.localPosition), extent);
          void onUpdate(DragUpdateDetails d) => _dragUpdate(local(d.localPosition), d.primaryDelta ?? 0, extent);
          void onEnd(DragEndDetails d) => _dragEnd(d.primaryVelocity ?? 0, extent);

          final bar = AnimatedBuilder(
            animation: _pos,
            builder: (context, _) => Stack(
              children: [
                _bubble(extent, crossSize),
                Flex(
                  direction: widget.axis,
                  children: [
                    for (var i = 0; i < n; i++)
                      SizedBox(
                        width: _vertical ? crossSize : extent,
                        height: _vertical ? extent : crossSize,
                        child: _tab(i, fg, showLabels),
                      ),
                  ],
                ),
              ],
            ),
          );

          return Semantics(
            role: SemanticsRole.tabBar,
            container: true,
            explicitChildNodes: true,
            child: SizedBox(
              width: _vertical ? crossSize : main,
              height: _vertical ? main : crossSize,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Dragging is a pointer nicety; screen readers use each tab's tap.
                excludeFromSemantics: true,
                onHorizontalDragStart: _vertical ? null : onStart,
                onHorizontalDragUpdate: _vertical ? null : onUpdate,
                onHorizontalDragEnd: _vertical ? null : onEnd,
                onVerticalDragStart: _vertical ? onStart : null,
                onVerticalDragUpdate: _vertical ? onUpdate : null,
                onVerticalDragEnd: _vertical ? onEnd : null,
                child: bar,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bubble(double extent, double crossSize) {
    const inset = 4.0;
    final speed = (_dragging ? _dragVelocity : _pos.velocity).abs();
    // Stretches along the way and thins a little across, like a drop.
    final stretch = 1 + (speed * 0.06).clamp(0.0, 0.42);
    final lift = _dragging ? 1.12 : 1.0;
    final along = (extent - inset * 2) * stretch * lift;
    final across = (crossSize - inset * 2) * (1 - (stretch - 1) * 0.3) * lift;
    final center = (_pos.value + 0.5) * extent;
    final c = widget.selectedColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      left: _vertical ? (crossSize - across) / 2 : center - along / 2,
      top: _vertical ? center - along / 2 : (crossSize - across) / 2,
      width: _vertical ? across : along,
      height: _vertical ? along : across,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            // Lifted it turns into a clear lens; resting it carries the brand.
            color: c.withValues(alpha: _dragging ? 0.10 : (dark ? 0.26 : 0.18)),
            border: Border.all(
              color: Colors.white.withValues(alpha: _dragging ? 0.85 : (dark ? 0.28 : 0.75)),
              width: _dragging ? 1.2 : 0.8,
            ),
            boxShadow: _dragging
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))]
                : null,
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, Color fg, bool showLabels) {
    final item = widget.items[i];
    // 1 under the bubble, 0 one tab away: color and lens zoom follow it.
    final t = (1 - (_pos.value - i).abs()).clamp(0.0, 1.0);
    final color = Color.lerp(fg, widget.selectedColor, t)!;
    final zoom = 1 + (_dragging ? 0.14 : 0.0) * t;
    final selected = i == widget.currentIndex;
    return Semantics(
      role: SemanticsRole.tab,
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      onTap: () => _select(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(i),
        child: Transform.scale(
          scale: zoom,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconTheme.merge(
                data: IconThemeData(color: color, size: _vertical ? 22 : 24),
                child: t > 0.5 ? (item.selectedIcon ?? item.icon) : item.icon,
              ),
              if (showLabels) ...[
                const SizedBox(height: 2),
                // A gap between neighbours and clear of the round ends: with five tabs and a large system font
                // the labels filled their slots edge to edge and the last one was cut by the capsule.
                CustomSingleChildLayout(
                  delegate: _LabelSlot(
                    // Never taller than what the icon leaves in the tab (rail 52, capsule 62): at 200% the rail overflowed.
                    height: (MediaQuery.textScalerOf(context).scale(10.5) * 1.4).clamp(0, _vertical ? 28 : 36),
                    left: !_vertical && i == 0 ? 9 : 2,
                    right: !_vertical && i == widget.items.length - 1 ? 9 : 2,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      style: TextStyle(
                        color: color,
                        fontSize: 10.5,
                        fontWeight: t > 0.5 ? FontWeight.w700 : FontWeight.w500,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The label stays centered under its icon and only moves in when it would cross [left]/[right]
/// (the round end of the capsule or the next label); too wide for both, it shrinks (FittedBox).
class _LabelSlot extends SingleChildLayoutDelegate {
  const _LabelSlot({required this.height, required this.left, required this.right});
  final double height;
  final double left;
  final double right;

  @override
  Size getSize(BoxConstraints constraints) => Size(constraints.maxWidth, height);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: (constraints.maxWidth - left - right).clamp(0, double.infinity), maxHeight: height);

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    // No room (0-wide first frame on Android): stay at left; clamp throws when its upper limit is below the lower.
    ((size.width - child.width) / 2).clamp(left, math.max(left, size.width - right - child.width)),
    (size.height - child.height) / 2,
  );

  @override
  bool shouldRelayout(_LabelSlot old) => old.height != height || old.left != left || old.right != right;
}

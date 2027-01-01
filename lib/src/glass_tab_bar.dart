import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'glass_surface.dart';

/// One tab of a [GlassTabBar].
class GlassNavItem {
  const GlassNavItem({required this.icon, required this.label, this.selectedIcon, this.semanticLabel});

  final Widget icon;
  final Widget? selectedIcon;
  final String label;

  /// Said in place of [label] by a screen reader: what a badge on the icon only shows ("Messages, 2 new"). Start it
  /// with [label], so that Voice Control still finds the tab by the name on it.
  final String? semanticLabel;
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
    this.behind,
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

  /// See [GlassSurface.behind].
  final Widget? behind;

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

  /// The tab where the keys are, for who moves by them.
  int? _ring;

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
    // Android and browsers ask with the first, an iPhone's "Reduce Motion" only with the second.
    if (MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context)) {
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

  double _toUnits(double local, _Slots slots) => slots.unitsAt(local).clamp(-0.25, widget.items.length - 0.75);

  void _dragStart(double local, _Slots slots) {
    _pos.stop();
    setState(() => _dragging = true);
    _pos.value = _toUnits(local, slots);
    _hover = _pos.value.round();
  }

  void _dragUpdate(double local, double delta, _Slots slots) {
    _pos.value = _toUnits(local, slots);
    _dragVelocity = delta / slots.mean * 60;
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
      behind: widget.behind,
      child: LayoutBuilder(
        builder: (context, box) {
          final main = _vertical ? GlassTabBar.verticalItemExtent * n : box.maxWidth;
          final labelSize = MediaQuery.textScalerOf(context).scale(_labelSize);
          final slots = _vertical
              ? _Slots.even(main, n, labelSize)
              : _Slots.fit(main, showLabels ? _labelWidths(context, labelSize) : List.filled(n, 0), labelSize);
          double local(Offset p) => _vertical ? p.dy : p.dx;
          void onStart(DragStartDetails d) => _dragStart(local(d.localPosition), slots);
          void onUpdate(DragUpdateDetails d) => _dragUpdate(local(d.localPosition), d.primaryDelta ?? 0, slots);
          void onEnd(DragEndDetails d) => _dragEnd(d.primaryVelocity ?? 0, slots.mean);

          final bar = AnimatedBuilder(
            animation: _pos,
            builder: (context, _) => Stack(
              children: [
                _bubble(slots, crossSize),
                Flex(
                  direction: widget.axis,
                  children: [
                    for (var i = 0; i < n; i++)
                      SizedBox(
                        width: _vertical ? crossSize : slots.extents[i],
                        height: _vertical ? slots.extents[i] : crossSize,
                        child: _tab(i, fg, showLabels, slots.labelSize),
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

  Widget _bubble(_Slots slots, double crossSize) {
    const inset = 4.0;
    final speed = (_dragging ? _dragVelocity : _pos.velocity).abs();
    // Stretches along the way and thins a little across, like a drop.
    final stretch = 1 + (speed * 0.06).clamp(0.0, 0.42);
    final lift = _dragging ? 1.12 : 1.0;
    final along = (slots.extentAt(_pos.value) - inset * 2) * stretch * lift;
    final across = (crossSize - inset * 2) * (1 - (stretch - 1) * 0.3) * lift;
    final center = slots.centerAt(_pos.value);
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

  static const _labelSize = 10.5;

  TextStyle _labelStyle(double size, FontWeight weight) =>
      TextStyle(fontSize: size, fontWeight: weight, letterSpacing: 0);

  /// Each label's width in bold (the selected weight), so picking a tab never moves the others.
  List<double> _labelWidths(BuildContext context, double size) {
    final style = DefaultTextStyle.of(context).style.merge(_labelStyle(size, FontWeight.w700));
    return [
      for (final item in widget.items)
        TextPainter.computeWidth(
          text: TextSpan(text: item.label, style: style),
          textDirection: Directionality.of(context),
          maxLines: 1,
        ),
    ];
  }

  Widget _tab(int i, Color fg, bool showLabels, double labelSize) {
    final item = widget.items[i];
    // 1 under the bubble, 0 one tab away: color and lens zoom follow it.
    final t = (1 - (_pos.value - i).abs()).clamp(0.0, 1.0);
    final color = Color.lerp(fg, widget.selectedColor, t)!;
    final zoom = 1 + (_dragging ? 0.14 : 0.0) * t;
    final selected = i == widget.currentIndex;
    final go = CallbackAction<Intent>(onInvoke: (_) => _select(i));
    return FocusableActionDetector(
      // In a browser Enter comes as the second.
      actions: {ActivateIntent: go, ButtonActivateIntent: go},
      onShowFocusHighlight: (on) => setState(() => _ring = on ? i : (_ring == i ? null : _ring)),
      child: Semantics(
        role: SemanticsRole.tab,
        selected: selected,
        button: true,
        label: item.semanticLabel ?? item.label,
        excludeSemantics: true,
        onTap: () => _select(i),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _select(i),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            // Right around the bubble.
            decoration: _ring == i
                ? ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: fg, width: 2, strokeAlign: -3)))
                : const BoxDecoration(),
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
                        // Never taller than what the icon leaves in the tab: at 200% the rail (52) overflowed, and in
                        // the capsule (62) the icon stuck out of the bubble.
                        height: (labelSize * 1.4).clamp(0, 28),
                        left: !_vertical && i == 0 ? _Slots.end : _Slots.side,
                        right: !_vertical && i == widget.items.length - 1 ? _Slots.end : _Slots.side,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item.label,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling, // labelSize already carries the system font
                          style: _labelStyle(
                            labelSize,
                            t > 0.5 ? FontWeight.w700 : FontWeight.w500,
                          ).copyWith(color: color),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where each tab sits along the bar. Even tabs whenever every label fits; when a long one does not
/// ("Financeiro" beside "Hoje" on a 360 px phone), it takes width the short ones leave over, and only if
/// that is still not enough all labels go down together, so one never reads smaller than the others.
class _Slots {
  _Slots._(this.extents, this.labelSize);

  _Slots.even(double main, int n, double labelSize) : this._(List.filled(n, main / n), labelSize);

  factory _Slots.fit(double main, List<double> labels, double labelSize) {
    final n = labels.length;
    final even = main / n;
    final floor = math.min(_minTab, even);
    // Room to sit inside the bubble first; it goes before the letters get smaller.
    var room = end;
    double need(int i, double k) =>
        math.max(floor, labels[i] * k + 1 + (i == 0 ? end : room) + (i == n - 1 ? end : room));
    List<double> needs(double k) => [for (var i = 0; i < n; i++) need(i, k)];
    double total(List<double> sizes) => sizes.fold(0, (a, b) => a + b);
    var k = 1.0;
    while (room > side && total(needs(k)) > main + 0.01) {
      room -= 1;
    }
    while (k > 0.02 && total(needs(k)) > main + 0.01) {
      k -= 0.02;
    }
    final sizes = needs(k);
    if (total(sizes) > main + 0.01) return _Slots.even(main, n, labelSize * k); // a first frame with no width
    // The tabs that need more than an even share keep their need; the rest split what is left.
    final wide = <int>{};
    var share = even;
    while (wide.length < n) {
      final more = [
        for (var i = 0; i < n; i++)
          if (!wide.contains(i) && sizes[i] > share + 0.01) i,
      ];
      if (more.isEmpty) break;
      wide.addAll(more);
      share = (main - wide.fold(0.0, (a, i) => a + sizes[i])) / math.max(1, n - wide.length);
    }
    return _Slots._([for (var i = 0; i < n; i++) wide.contains(i) ? sizes[i] : share], labelSize * k);
  }

  /// Room beside a label: the round end of the capsule and the gap to the next label.
  static const end = 9.0, side = 2.0;
  static const _minTab = 40.0;

  final List<double> extents;
  final double labelSize;

  late final double mean = extents.fold(0.0, (a, b) => a + b) / extents.length;
  late final List<double> _centers = () {
    var start = 0.0;
    return [for (final e in extents) (start += e) - e / 2];
  }();

  /// Tab units (0 = middle of the first tab) to pixels and back, straight between the middles.
  double centerAt(double units) {
    if (extents.length < 2) return (units + 0.5) * mean;
    final a = units.floor().clamp(0, extents.length - 2);
    return _centers[a] + (_centers[a + 1] - _centers[a]) * (units - a);
  }

  double unitsAt(double px) {
    if (extents.length < 2) return px / mean - 0.5;
    var a = 0;
    while (a < extents.length - 2 && px > _centers[a + 1]) {
      a++;
    }
    return a + (px - _centers[a]) / (_centers[a + 1] - _centers[a]);
  }

  double extentAt(double units) {
    final a = units.floor().clamp(0, extents.length - 1);
    final b = math.min(a + 1, extents.length - 1);
    return extents[a] + (extents[b] - extents[a]) * (units - a).clamp(0.0, 1.0);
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

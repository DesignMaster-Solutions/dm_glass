import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass_tab_bar.dart';

/// What a [GlassNavScaffold] asks the frame to show in the Duo column.
@immutable
class DuoRailSpec {
  const DuoRailSpec({
    required this.owner,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.selectedColor,
    this.foreground,
    this.tint,
    this.behind,
    this.barBuilder,
  });

  final Object owner;
  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Color selectedColor;
  final Color? foreground;
  final Color? tint;
  final Widget? behind;
  final Widget Function(BuildContext context, Widget bar)? barBuilder;
}

/// Put it once in `MaterialApp.builder`, around everything the app draws
/// (navigator, banners, floating buttons):
///
/// ```dart
/// builder: (context, child) => GlassDuoFrame(child: child!),
/// ```
///
/// On the iPhone Duo the system keeps a status column on the right edge.
/// The frame makes EVERY screen (and every overlay of the app) end where the
/// column starts, and shows there, under the clock, the glass rail of the
/// [GlassNavScaffold] that is on screen. Anywhere else it does nothing.
class GlassDuoFrame extends StatefulWidget {
  const GlassDuoFrame({required this.child, this.background, this.fullBleed = false, super.key});

  final Widget child;

  /// Edge to edge, like the status bar on top: the app keeps the full width
  /// and `padding.right` = column, so backgrounds, images and scrolling run
  /// under the column and the glass rail floats on top. Every screen must then
  /// keep its texts and buttons out of the column (SafeArea, AppBar and the
  /// Scaffold FAB already do; the [GlassNavScaffold] body is held left of it).
  /// Off (default): everything ends where the column starts and the column
  /// shows [background].
  final bool fullBleed;

  /// What the Duo column shows behind the rail. Defaults to the theme's
  /// `scaffoldBackgroundColor`, so the app's surface runs to the edge (with
  /// nothing there the column is black and hides a dark clock). An app that
  /// paints its own background around the frame (a gradient) passes
  /// `Colors.transparent` to let it show through.
  final Color? background;

  /// Width of the iPhone Duo side column, 0 on any other device. iPhones in
  /// landscape pad both sides (camera on either), so only a right-only
  /// inset means the Duo status column.
  static double sideColumn(EdgeInsets p) => p.right >= 40 && p.left < 20 ? p.right : 0;

  /// The frame above [context] when it is drawing a Duo column, else null.
  static GlassDuoFrameState? activeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_DuoScope>();
    return scope != null && scope.column > 0 ? scope.state : null;
  }

  @override
  State<GlassDuoFrame> createState() => GlassDuoFrameState();
}

class GlassDuoFrameState extends State<GlassDuoFrame> {
  final ValueNotifier<DuoRailSpec?> _rail = ValueNotifier(null);

  /// See [GlassDuoFrame.fullBleed].
  bool get fullBleed => widget.fullBleed;

  /// Shows [spec] in the column (last caller wins).
  void show(DuoRailSpec spec) => _rail.value = spec;

  /// Takes the rail out, if [owner] is the one showing it. Runs after the
  /// current frame: it is called from build and dispose, where the tree is
  /// locked and the rail cannot rebuild.
  void hide(Object owner) {
    if (_rail.value?.owner != owner) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rail.value?.owner == owner) _rail.value = null;
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _rail.dispose();
    super.dispose();
  }

  /// iOS: a screen with no AppBar says nothing about the clock, which then kept
  /// the color of the previous screen (white on a light page). Any AppBar or
  /// AnnotatedRegion inside still wins.
  @override
  Widget build(BuildContext context) => defaultTargetPlatform != TargetPlatform.iOS
      ? _frame(context)
      : AnnotatedRegion<SystemUiOverlayStyle>(
          // From the page's own background: an app on material_ui has another Theme class, always light here.
          // A clear one says nothing (and measures as black: white clock on a light page).
          value: ThemeData.estimateBrightnessForColor(
                    widget.background != null && widget.background!.a > 0
                        ? widget.background!
                        : Theme.of(context).scaffoldBackgroundColor,
                  ) ==
                  Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: _frame(context),
        );

  Widget _frame(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final column = GlassDuoFrame.sideColumn(padding);
    final scoped = _DuoScope(state: this, column: column, child: widget.child);
    if (column == 0) return scoped;
    final rail = Positioned(
      right: 0,
      width: column,
      // Same breathing room as the system apps: a bit into the home indicator zone.
      bottom: padding.bottom > 16 ? padding.bottom - 8 : 8,
      child: ValueListenableBuilder<DuoRailSpec?>(
        valueListenable: _rail,
        builder: (context, spec, _) => spec == null
            ? const SizedBox.shrink()
            // The frame sits above the Navigator: give the bar a Material
            // ancestor for its text and ink.
            : Material(
                type: MaterialType.transparency,
                child: Center(
                  child: Builder(
                    builder: (context) {
                      final bar = GlassTabBar(
                        items: spec.items,
                        currentIndex: spec.currentIndex,
                        onSelected: spec.onSelected,
                        selectedColor: spec.selectedColor,
                        foreground: spec.foreground,
                        tint: spec.tint,
                        behind: spec.behind,
                        axis: Axis.vertical,
                      );
                      return spec.barBuilder?.call(context, bar) ?? bar;
                    },
                  ),
                ),
              ),
      ),
    );
    if (widget.fullBleed) {
      return Stack(
        textDirection: TextDirection.ltr,
        children: [
          Positioned.fill(child: scoped),
          rail,
        ],
      );
    }
    final background = widget.background ?? Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        if (background.a > 0)
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: column,
            child: ColoredBox(color: background),
          ),
        Positioned.fill(
          right: column,
          child: MediaQuery.removePadding(context: context, removeRight: true, child: scoped),
        ),
        rail,
      ],
    );
  }
}

class _DuoScope extends InheritedWidget {
  const _DuoScope({required this.state, required this.column, required super.child});

  final GlassDuoFrameState state;
  final double column;

  @override
  bool updateShouldNotify(_DuoScope old) => old.column != column || old.state != state;
}

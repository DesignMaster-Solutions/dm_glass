import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A [Scaffold] whose app bar sits BESIDE the clock on the iPhone Duo open and
/// upright. There iOS reports a top safe area as tall as the clock (82) across
/// the whole width, but the clock only takes the right corner, so a plain
/// Scaffold wastes an empty strip above the bar.
///
/// Anywhere else, and on a screen with no [appBar], it is exactly a Scaffold.
/// A `GlobalKey<ScaffoldState>` goes in [scaffoldKey], not in `key`.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    this.scaffoldKey,
    this.appBar,
    this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.floatingActionButtonAnimator,
    this.persistentFooterButtons,
    this.persistentFooterAlignment = AlignmentDirectional.centerEnd,
    this.drawer,
    this.onDrawerChanged,
    this.endDrawer,
    this.onEndDrawerChanged,
    this.bottomNavigationBar,
    this.bottomSheet,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.primary = true,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.drawerScrimColor,
    this.drawerEdgeDragWidth,
    this.drawerEnableOpenDragGesture = true,
    this.endDrawerEnableOpenDragGesture = true,
  });

  final Key? scaffoldKey;
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final FloatingActionButtonAnimator? floatingActionButtonAnimator;
  final List<Widget>? persistentFooterButtons;
  final AlignmentDirectional persistentFooterAlignment;
  final Widget? drawer;
  final DrawerCallback? onDrawerChanged;
  final Widget? endDrawer;
  final DrawerCallback? onEndDrawerChanged;
  final Widget? bottomNavigationBar;
  final Widget? bottomSheet;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;
  final bool primary;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final Color? drawerScrimColor;
  final double? drawerEdgeDragWidth;
  final bool drawerEnableOpenDragGesture;
  final bool endDrawerEnableOpenDragGesture;

  /// Width of the corner iOS reserves for the clock and the battery ring.
  static const double clockWidth = 144;

  /// Top inset that centers a toolbar on the clock.
  static const double _barTop = 20;

  /// Where the clock's drawing is over: the page, full width, starts here or lower.
  static const double _clockBottom = 78;

  /// True on the iPhone Duo open and upright, where the clock takes only the
  /// top right corner. No other iPhone is this wide under a tall top inset,
  /// and an iPad's is at most 32.
  // shortcut: measured on iOS 27.3; ask UIView.reservedRegions if Apple ships another size.
  static bool clockInCorner(BuildContext context) {
    final p = MediaQuery.paddingOf(context);
    return defaultTargetPlatform == TargetPlatform.iOS &&
        p.top >= 70 &&
        p.left == 0 &&
        p.right == 0 &&
        MediaQuery.sizeOf(context).width >= 600;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final beside = appBar != null && primary && clockInCorner(context);
    // A short bar goes a little lower, so the page does not start under the clock.
    final top = beside
        ? math.max(_barTop, _clockBottom - AppBar.preferredHeightFor(context, appBar!.preferredSize))
        : 0.0;
    // The wrappers stay when nothing changes: folding the phone must not
    // rebuild the screen from scratch.
    return MediaQuery(
      data: beside ? mq.copyWith(padding: mq.padding.copyWith(top: top)) : mq,
      child: Scaffold(
        key: scaffoldKey,
        appBar: appBar == null ? null : _ClockBar(beside: beside, child: appBar!),
        body: body,
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        floatingActionButtonAnimator: floatingActionButtonAnimator,
        persistentFooterButtons: persistentFooterButtons,
        persistentFooterAlignment: persistentFooterAlignment,
        drawer: drawer,
        onDrawerChanged: onDrawerChanged,
        // It opens under the clock: it keeps the full top inset.
        endDrawer: endDrawer == null ? null : MediaQuery(data: mq, child: endDrawer!),
        onEndDrawerChanged: onEndDrawerChanged,
        bottomNavigationBar: bottomNavigationBar,
        bottomSheet: bottomSheet,
        backgroundColor: backgroundColor,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        primary: primary,
        extendBody: extendBody,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        drawerScrimColor: drawerScrimColor,
        drawerEdgeDragWidth: drawerEdgeDragWidth,
        drawerEnableOpenDragGesture: drawerEnableOpenDragGesture,
        endDrawerEnableOpenDragGesture: endDrawerEnableOpenDragGesture,
      ),
    );
  }
}

/// Tells the bar (and a SafeArea in its flexibleSpace) that the clock is on its right.
class _ClockBar extends StatelessWidget implements PreferredSizeWidget {
  const _ClockBar({required this.beside, required this.child});

  final bool beside;
  final PreferredSizeWidget child;

  // The child's own object: Scaffold reads the theme's toolbar height from its type.
  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: beside ? mq.copyWith(padding: mq.padding.copyWith(right: GlassScaffold.clockWidth)) : mq,
      child: child,
    );
  }
}

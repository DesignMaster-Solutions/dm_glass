import 'package:flutter/material.dart';

import 'glass_duo_frame.dart';
import 'glass_tab_bar.dart';

/// Scaffold with the tabs on glass, placed where the device gives room:
///
/// * iPhone Duo: the system keeps a status column on the right edge. The tabs
///   become a vertical glass rail inside that column, at the bottom, like the
///   system apps; the content ends where the column starts. With a
///   [GlassDuoFrame] in the app builder the frame draws the rail (and hides it
///   while another route covers this one); without it, this scaffold does.
/// * Everywhere else: a floating glass capsule over the content at the
///   bottom (centered, at most [maxBarWidth] wide on tablets).
class GlassNavScaffold extends StatefulWidget {
  const GlassNavScaffold({
    required this.body,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.selectedColor,
    this.foreground,
    this.tint,
    this.behind,
    this.backgroundColor,
    this.floatingActionButton,
    this.maxBarWidth = 560,
    this.barBuilder,
    this.bleedBody = false,
    super.key,
  });

  final Widget body;
  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Color selectedColor;
  final Color? foreground;
  final Color? tint;

  /// See [GlassTabBar.behind]. Only for an app whose body stops above the bar.
  final Widget? behind;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final double maxBarWidth;

  /// Wraps the bar wherever it is drawn (bottom capsule or Duo rail), e.g. to
  /// dim it and drop its semantics while a sheet is open.
  final Widget Function(BuildContext context, Widget bar)? barBuilder;

  /// With [GlassDuoFrame.fullBleed]: the tab content also runs under the Duo
  /// column (bands, headers, images to the edge) and gets `padding.right` =
  /// column; the screens keep texts and buttons out of it (SafeArea). Off:
  /// the content stops left of the column.
  final bool bleedBody;

  /// See [GlassDuoFrame.sideColumn].
  static double sideColumn(EdgeInsets p) => GlassDuoFrame.sideColumn(p);

  @override
  State<GlassNavScaffold> createState() => _GlassNavScaffoldState();
}

class _GlassNavScaffoldState extends State<GlassNavScaffold> {
  GlassDuoFrameState? _frame;

  @override
  void dispose() {
    _frame?.hide(this);
    super.dispose();
  }

  Widget _bar(Axis axis) {
    final bar = GlassTabBar(
      items: widget.items,
      currentIndex: widget.currentIndex,
      onSelected: widget.onSelected,
      selectedColor: widget.selectedColor,
      foreground: widget.foreground,
      tint: widget.tint,
      behind: widget.behind,
      axis: axis,
    );
    return widget.barBuilder?.call(context, bar) ?? bar;
  }

  @override
  Widget build(BuildContext context) {
    // By keys, the whole page comes before the tabs, also what is still under them.
    final body = FocusTraversalGroup(policy: FocusTraversalGroup.maybeOf(context), child: widget.body);
    final frame = GlassDuoFrame.activeOf(context);
    if (_frame != frame) _frame?.hide(this);
    _frame = frame;

    if (frame != null) {
      // Covered by another route (detail, paywall...): no tabs in the column.
      final visible = ModalRoute.of(context)?.isCurrent ?? true;
      final spec = DuoRailSpec(
        owner: this,
        items: widget.items,
        currentIndex: widget.currentIndex,
        onSelected: widget.onSelected,
        selectedColor: widget.selectedColor,
        foreground: widget.foreground,
        tint: widget.tint,
        behind: widget.behind,
        barBuilder: widget.barBuilder,
      );
      // The frame rebuilds above us: tell it after this frame, not mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _frame != frame) return;
        visible ? frame.show(spec) : frame.hide(this);
      });
      // Edge to edge: the Scaffold background runs under the column, the tab
      // content stays left of it (the rail floats there).
      final column = frame.fullBleed && !widget.bleedBody ? GlassDuoFrame.sideColumn(MediaQuery.paddingOf(context)) : 0.0;
      return Scaffold(
        backgroundColor: widget.backgroundColor,
        floatingActionButton: widget.floatingActionButton,
        body: column == 0
            ? body
            : Padding(
                padding: EdgeInsets.only(right: column),
                child: MediaQuery.removePadding(context: context, removeRight: true, child: body),
              ),
      );
    }

    final column = GlassDuoFrame.sideColumn(MediaQuery.paddingOf(context));
    if (column > 0) {
      final bottom = MediaQuery.paddingOf(context).bottom;
      return Scaffold(
        backgroundColor: widget.backgroundColor,
        floatingActionButton: widget.floatingActionButton,
        body: Stack(
          children: [
            Positioned.fill(
              right: column,
              child: MediaQuery.removePadding(context: context, removeRight: true, child: body),
            ),
            Positioned(
              right: 0,
              width: column,
              bottom: bottom > 16 ? bottom - 8 : 8,
              child: Center(child: _bar(Axis.vertical)),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: widget.backgroundColor,
      // The content runs under the glass; scroll views get the bar height as
      // bottom padding from the Scaffold, so nothing stays hidden.
      extendBody: true,
      floatingActionButton: widget.floatingActionButton,
      // The Scaffold lifts padding.bottom over the bar, but an inner Scaffold
      // places its FAB by viewPadding: lift that too, or the FAB lands under the glass.
      body: Builder(
        builder: (context) {
          final mq = MediaQuery.of(context);
          final lift = mq.padding.bottom > mq.viewPadding.bottom ? mq.padding.bottom : mq.viewPadding.bottom;
          return MediaQuery(
            data: mq.copyWith(viewPadding: mq.viewPadding.copyWith(bottom: lift)),
            child: body,
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxBarWidth),
            child: _bar(Axis.horizontal),
          ),
        ),
      ),
    );
  }
}

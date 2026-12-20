import 'package:flutter/material.dart';

import 'glass_tab_bar.dart';

/// Scaffold with the tabs on glass, placed where the device gives room:
///
/// * iPhone Duo: the system keeps a status column on the right edge (the
///   only device with the right inset and no left one). The tabs become a
///   vertical glass rail inside that column, at the bottom, like the system
///   apps; the content ends where the column starts.
/// * Everywhere else: a floating glass capsule over the content at the
///   bottom (centered, at most [maxBarWidth] wide on tablets).
class GlassNavScaffold extends StatelessWidget {
  const GlassNavScaffold({
    required this.body,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.selectedColor,
    this.foreground,
    this.tint,
    this.backgroundColor,
    this.floatingActionButton,
    this.maxBarWidth = 560,
    super.key,
  });

  final Widget body;
  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Color selectedColor;
  final Color? foreground;
  final Color? tint;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final double maxBarWidth;

  /// Width of the iPhone Duo side column, 0 on any other device. iPhones in
  /// landscape pad both sides (camera on either), so only a right-only
  /// inset means the Duo status column.
  static double sideColumn(EdgeInsets p) => p.right >= 40 && p.left < 20 ? p.right : 0;

  @override
  Widget build(BuildContext context) {
    final column = sideColumn(MediaQuery.paddingOf(context));
    GlassTabBar bar(Axis axis) => GlassTabBar(
          items: items,
          currentIndex: currentIndex,
          onSelected: onSelected,
          selectedColor: selectedColor,
          foreground: foreground,
          tint: tint,
          axis: axis,
        );

    if (column > 0) {
      final bottom = MediaQuery.paddingOf(context).bottom;
      return Scaffold(
        backgroundColor: backgroundColor,
        floatingActionButton: floatingActionButton,
        body: Stack(
          children: [
            Positioned.fill(
              right: column,
              child: MediaQuery.removePadding(context: context, removeRight: true, child: body),
            ),
            Positioned(
              right: 0,
              width: column,
              // Same breathing room as the system apps: a bit into the home indicator zone.
              bottom: bottom > 16 ? bottom - 8 : 8,
              child: Center(child: bar(Axis.vertical)),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      // The content runs under the glass; scroll views get the bar height as
      // bottom padding from the Scaffold, so nothing stays hidden.
      extendBody: true,
      floatingActionButton: floatingActionButton,
      body: body,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBarWidth),
            child: bar(Axis.horizontal),
          ),
        ),
      ),
    );
  }
}

import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Five tabs on a 320 px phone with the system font at 130% (Representante, 21/12/2026): each label
/// filled its slot to the edge, so "Pedidos" and "Carteira" read as one word and the last label was cut
/// by the round end of the capsule. Labels keep a gap between them and clear of the ends.
void main() {
  const labels = ['Hoje', 'Rota', 'Pedidos', 'Carteira', 'Financeiro'];
  for (final scale in [1.0, 1.3]) {
    testWidgets('rótulos separados e longe das pontas a 248 px com letra $scale', (t) async {
      t.view.physicalSize = const Size(248, 120);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(248, 120), textScaler: TextScaler.linear(scale)),
            child: Material(
              child: Align(
                child: GlassTabBar(
                  items: [for (final l in labels) GlassNavItem(icon: const Icon(Icons.circle), label: l)],
                  currentIndex: 4,
                  onSelected: (_) {},
                  selectedColor: Colors.amber,
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final bar = t.getRect(find.byType(GlassTabBar));
      final rects = [for (final l in labels) t.getRect(find.text(l))];
      expect(rects.first.left - bar.left, greaterThanOrEqualTo(8), reason: 'primeiro rótulo longe da ponta redonda');
      expect(bar.right - rects.last.right, greaterThanOrEqualTo(8), reason: 'último rótulo longe da ponta redonda');
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].left - rects[i - 1].right,
          greaterThanOrEqualTo(3.9),
          reason: '${labels[i - 1]} | ${labels[i]}',
        );
      }
    });
  }

  for (final axis in Axis.values) {
    testWidgets('rótulo com letra a 200% e 300% cabe na aba, eixo $axis', (t) async {
      for (final scale in [2.0, 3.0]) {
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: const Size(360, 640), textScaler: TextScaler.linear(scale)),
              child: Material(
                child: Center(
                  child: GlassTabBar(
                    axis: axis,
                    showLabels: true,
                    items: [for (final l in labels) GlassNavItem(icon: const Icon(Icons.circle), label: l)],
                    currentIndex: 0,
                    onSelected: (_) {},
                    selectedColor: Colors.amber,
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$scale');
        if (axis == Axis.horizontal) {
          // An iPad at the largest text size (A Good Month, 29/12/2026): the icons stuck out of the top of the bubble.
          expect(
            t.getRect(find.byIcon(Icons.circle).first).top - t.getRect(find.byType(GlassTabBar)).top,
            greaterThanOrEqualTo(4),
            reason: 'ícone dentro da bolha, letra $scale',
          );
        }
        if (axis == Axis.vertical) {
          final x = t.getCenter(find.byType(GlassTabBar)).dx;
          for (final l in labels) {
            expect(t.getCenter(find.text(l)).dx, closeTo(x, 0.5), reason: '$l centrado no trilho');
          }
        }
      }
    });
  }

  // Production, 22/12/2026 01:03 (Android, Representante): "Invalid argument(s): 9.0" and "2.0" from the clamp.
  // The first frame of a cold start can be 0 wide, and a label that fills its slot leaves no room to move.
  testWidgets('barra sem largura ou com rótulo que enche a vaga não estoura', (t) async {
    final failed = <String>[];
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final width in [0.0, 5.0, 20.0, for (var w = 200.0; w <= 420; w += 0.7) w]) {
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: const Size(800, 600), textScaler: TextScaler.linear(scale)),
              child: Material(
                child: Center(
                  child: SizedBox(
                    width: width,
                    child: GlassTabBar(
                      items: [for (final l in labels) GlassNavItem(icon: const Icon(Icons.circle), label: l)],
                      currentIndex: 4,
                      onSelected: (_) {},
                      selectedColor: Colors.amber,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final e = t.takeException();
        if (e != null) failed.add('$width px/$scale: ${'$e'.split('\n').first}');
      }
    }
    expect(failed, isEmpty);
  });

  Widget bar(double width, double scale, List<String> names, int current, ValueChanged<int> onSelected) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: const Size(800, 600), textScaler: TextScaler.linear(scale)),
      child: Material(
        child: Center(
          child: SizedBox(
            width: width,
            child: GlassTabBar(
              items: [for (final l in names) GlassNavItem(icon: const Icon(Icons.circle), label: l)],
              currentIndex: current,
              onSelected: onSelected,
              selectedColor: Colors.amber,
            ),
          ),
        ),
      ),
    ),
  );

  // Representante, 22/12/2026: at 360 px "Financeiro" shrank alone and read much smaller than its neighbours.
  for (final width in [226.0, 266.0, 296.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('nomes no mesmo corpo a $width px com letra $scale, aba com 40 px ou mais', (t) async {
        final taps = <int>[];
        await t.pumpWidget(bar(width, scale, labels, 4, taps.add));
        await t.pumpAndSettle();
        final heights = [for (final l in labels) t.getRect(find.text(l)).height];
        for (var i = 0; i < labels.length; i++) {
          expect(heights[i], closeTo(heights.first, 0.6), reason: labels[i]);
          await t.tap(find.text(labels[i]));
        }
        expect(taps, [0, 1, 2, 3, 4]);
        final tabs = [
          for (final l in labels)
            t.getSize(find.ancestor(of: find.text(l), matching: find.byType(GestureDetector)).first).width,
        ];
        expect(tabs.reduce((a, b) => a < b ? a : b), greaterThanOrEqualTo(39.9));
        expect(tabs.reduce((a, b) => a + b), closeTo(width, 0.01));
        // The bubble rests on the active tab, whatever the tab's width.
        final bubble = t.getRect(find.byWidgetPredicate((w) => w is Positioned));
        final active = t.getRect(find.ancestor(of: find.text(labels[4]), matching: find.byType(GestureDetector)).first);
        expect(bubble.center.dx, closeTo(active.center.dx, 0.5));
        expect(bubble.width, closeTo(active.width - 8, 0.5));
        // Room left over goes around the long label, which sat across the edge of the bubble.
        if (width == 296 && scale == 1) {
          final label = t.getRect(find.text(labels[4]));
          expect(label.center.dx, closeTo(bubble.center.dx, 4));
        }
      });
    }
  }

  testWidgets('nomes que cabem deixam as abas iguais; arrastar solta na aba sob o dedo', (t) async {
    const short = ['A', 'B', 'C', 'D', 'E'];
    await t.pumpWidget(bar(300, 1, short, 0, (_) {}));
    for (final l in short) {
      expect(t.getSize(find.ancestor(of: find.text(l), matching: find.byType(GestureDetector)).first).width, 60);
    }
    final taps = <int>[];
    await t.pumpWidget(bar(266, 1, labels, 0, taps.add));
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getCenter(find.text('Hoje')));
    for (final l in ['Rota', 'Pedidos', 'Carteira']) {
      await g.moveTo(t.getCenter(find.text(l)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(taps, [3]);
  });
}

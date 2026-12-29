import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  GlassNavItem(icon: Icon(Icons.home_outlined), label: 'Início'),
  GlassNavItem(icon: Icon(Icons.fitness_center), label: 'Treinos'),
  GlassNavItem(icon: Icon(Icons.person_outline), label: 'Perfil'),
];

class _Host extends StatefulWidget {
  const _Host({this.padding = EdgeInsets.zero, this.reduceMotion = false});
  final EdgeInsets padding;
  final bool reduceMotion;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int index = 0;
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: MediaQueryData(size: const Size(466, 678), padding: widget.padding, reduceMotion: widget.reduceMotion),
          child: GlassNavScaffold(
            body: const ColoredBox(key: Key('body'), color: Colors.teal),
            items: _items,
            currentIndex: index,
            onSelected: (i) => setState(() => index = i),
            selectedColor: Colors.green,
          ),
        ),
      );
}

/// Center of the bubble (the only DecoratedBox under IgnorePointer in the bar).
Offset _bubble(WidgetTester t) => t.getCenter(
      find.descendant(
        of: find.descendant(of: find.byType(GlassTabBar), matching: find.byType(IgnorePointer)),
        matching: find.byType(DecoratedBox),
      ),
    );

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(466, 678);
    view.devicePixelRatio = 1;
  });

  testWidgets('a bolha viaja da aba atual até a tocada, passando pelo meio', (t) async {
    await t.pumpWidget(const _Host());
    final start = _bubble(t);
    final target = t.getCenter(find.text('Perfil'));

    await t.tap(find.text('Perfil'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final mid = _bubble(t);
    expect(mid.dx, greaterThan(start.dx + 20), reason: 'saiu da aba de origem');
    expect(mid.dx, lessThan(target.dx - 20), reason: 'ainda a caminho, não pulou');

    await t.pumpAndSettle();
    expect(_bubble(t).dx, moreOrLessEquals(target.dx, epsilon: 1));
  });

  // An iPhone says it in reduceMotion, and leaves disableAnimations alone.
  testWidgets('"Reduzir Movimento" do iPhone: a bolha já aparece na aba tocada', (t) async {
    await t.pumpWidget(const _Host(reduceMotion: true));
    await t.tap(find.text('Perfil'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(_bubble(t).dx, moreOrLessEquals(t.getCenter(find.text('Perfil')).dx, epsilon: 1));
  });

  testWidgets('o leitor de tela ouve o semanticLabel, e o label quando não há', (t) async {
    await t.pumpWidget(MaterialApp(
      home: GlassTabBar(
        items: const [
          GlassNavItem(icon: Icon(Icons.home_outlined), label: 'Início'),
          GlassNavItem(icon: Icon(Icons.chat), label: 'Chat', semanticLabel: 'Chat, 2 novas'),
        ],
        currentIndex: 0,
        onSelected: (_) {},
        selectedColor: Colors.green,
      ),
    ));
    expect(find.bySemanticsLabel('Início'), findsOneWidget);
    expect(find.bySemanticsLabel('Chat, 2 novas'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
  });

  testWidgets('arrastar a bolha escolhe a aba onde ela é solta', (t) async {
    await t.pumpWidget(const _Host());
    final from = t.getCenter(find.text('Início'));
    final to = t.getCenter(find.text('Treinos'));
    await t.dragFrom(from, Offset(to.dx - from.dx, 0));
    await t.pumpAndSettle();
    expect(t.state<_HostState>(find.byType(_Host)).index, 1);
  });

  group('pelo teclado', () {
    final rings = find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is ShapeDecoration);
    String here(WidgetTester t) {
      final node = FocusManager.instance.primaryFocus!.context! as Element;
      return t.widget<Text>(find.descendant(of: find.byElementPredicate((e) => e == node), matching: find.byType(Text))).data!;
    }

    testWidgets('Tab passa por cada aba com o anel, e Enter ou espaço troca de tela', (t) async {
      await t.pumpWidget(const _Host());
      expect(rings, findsNothing);
      for (final (i, item) in _items.indexed) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
        expect(here(t), item.label);
        expect(find.descendant(of: rings, matching: find.text(item.label)), findsOneWidget);
        await t.sendKeyEvent(i.isEven ? LogicalKeyboardKey.enter : LogicalKeyboardKey.space);
        await t.pump();
        expect(t.state<_HostState>(find.byType(_Host)).index, i);
      }
      expect(
        t.getSemantics(find.text('Perfil')),
        isSemantics(label: 'Perfil', isFocusable: true, isFocused: true, hasTapAction: true, hasFocusAction: true),
      );
    });

    testWidgets('quem toca não vê o anel', (t) async {
      await t.pumpWidget(const _Host());
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(rings, findsOneWidget);
      await t.tap(find.text('Perfil'));
      await t.pumpAndSettle();
      expect(rings, findsNothing);
    });

    testWidgets('a página vem inteira antes das abas, mesmo mais alta que a tela', (t) async {
      final lines = [for (var i = 0; i < 30; i++) 'linha $i'];
      await t.pumpWidget(
        MaterialApp(
          home: GlassNavScaffold(
            body: SingleChildScrollView(
              child: Column(children: [for (final line in lines) TextButton(onPressed: () {}, child: Text(line))]),
            ),
            items: _items,
            currentIndex: 0,
            onSelected: (_) {},
            selectedColor: Colors.green,
          ),
        ),
      );
      final order = <String>[];
      while (order.length < lines.length + _items.length) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        order.add(here(t));
      }
      expect(order, [...lines, for (final item in _items) item.label]);
    });
  });

  testWidgets('iPhone Duo: abas viram trilho vertical na coluna da direita', (t) async {
    await t.pumpWidget(const _Host(padding: EdgeInsets.only(top: 20, right: 85, bottom: 20)));
    final home = t.getCenter(find.byIcon(Icons.home_outlined));
    final profile = t.getCenter(find.byIcon(Icons.person_outline));
    expect(home.dx, moreOrLessEquals(profile.dx, epsilon: 0.5), reason: 'empilhadas');
    expect(home.dx, greaterThan(466 - 85), reason: 'dentro da coluna');
    expect(t.getRect(find.byKey(const Key('body'))).right, 466 - 85, reason: 'conteúdo para antes da coluna');
  });

  testWidgets('botão flutuante de um Scaffold dentro da aba fica acima do vidro', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(466, 678), padding: EdgeInsets.only(bottom: 34), viewPadding: EdgeInsets.only(bottom: 34)),
          child: GlassNavScaffold(
            body: Scaffold(
              body: const SizedBox.expand(),
              floatingActionButton: FloatingActionButton(key: const Key('fab'), onPressed: () {}),
            ),
            items: _items,
            currentIndex: 0,
            onSelected: (_) {},
            selectedColor: Colors.green,
          ),
        ),
      ),
    );
    expect(t.getRect(find.byKey(const Key('fab'))).bottom, lessThanOrEqualTo(t.getRect(find.byType(GlassTabBar)).top));
  });

  test('coluna lateral só com recuo só à direita', () {
    expect(GlassNavScaffold.sideColumn(const EdgeInsets.only(right: 85)), 85);
    expect(GlassNavScaffold.sideColumn(const EdgeInsets.only(left: 59, right: 59)), 0, reason: 'iPhone deitado');
    expect(GlassNavScaffold.sideColumn(const EdgeInsets.only(top: 59, bottom: 34)), 0);
  });
}

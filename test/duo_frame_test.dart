import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  GlassNavItem(icon: Icon(Icons.home_outlined), label: 'Início'),
  GlassNavItem(icon: Icon(Icons.person_outline), label: 'Perfil'),
];

final _nav = GlobalKey<NavigatorState>();
final _showTabs = ValueNotifier(true);

Widget _app(EdgeInsets padding) => MaterialApp(
      navigatorKey: _nav,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: padding),
        child: GlassDuoFrame(
          child: Stack(
            children: [
              child!,
              const Positioned(right: 8, bottom: 8, child: SizedBox(key: Key('fab'), width: 40, height: 40)),
            ],
          ),
        ),
      ),
      home: ValueListenableBuilder<bool>(
        valueListenable: _showTabs,
        builder: (context, show, _) => show
            ? GlassNavScaffold(
                body: const SizedBox.expand(key: Key('tabs')),
                items: _items,
                currentIndex: 0,
                onSelected: (_) {},
                selectedColor: Colors.green,
              )
            : const SizedBox.expand(),
      ),
    );

void main() {
  setUp(() {
    _showTabs.value = true;
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(466, 678);
    view.devicePixelRatio = 1;
  });

  testWidgets('Duo: telas e botões do app terminam antes da coluna; trilho só na tela de abas', (t) async {
    await t.pumpWidget(_app(const EdgeInsets.only(right: 85, bottom: 34)));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('tabs'))).right, 381);
    expect(t.getRect(find.byKey(const Key('fab'))).right, 381 - 8, reason: 'botão flutuante fora da coluna');
    expect(find.byType(GlassTabBar), findsOneWidget);
    expect(t.getCenter(find.byType(GlassTabBar)).dx, greaterThan(381));

    _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SizedBox.expand(key: Key('detalhe'))));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(const Key('detalhe'))).right, 381, reason: 'tela empilhada também respeita a coluna');
    expect(find.byType(GlassTabBar), findsNothing, reason: 'abas somem com a tela coberta');

    _nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.byType(GlassTabBar), findsOneWidget, reason: 'voltam ao voltar');
  });

  testWidgets('Duo: sair da tela de abas (dispose) tira o trilho sem erro', (t) async {
    await t.pumpWidget(_app(const EdgeInsets.only(right: 85, bottom: 34)));
    await t.pump();
    expect(find.byType(GlassTabBar), findsOneWidget);
    // Same route, the tab screen leaves the tree while it owns the rail (a
    // shell that swaps its child, like go_router on a non-tab route).
    _showTabs.value = false;
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byType(GlassTabBar), findsNothing);
  });

  testWidgets('barBuilder envolve a barra na cápsula e no trilho da moldura', (t) async {
    Widget app(EdgeInsets p) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: p),
            child: GlassDuoFrame(child: child!),
          ),
          home: GlassNavScaffold(
            body: const SizedBox.expand(),
            items: _items,
            currentIndex: 0,
            onSelected: (_) {},
            selectedColor: Colors.green,
            barBuilder: (context, bar) => KeyedSubtree(key: const Key('embrulho'), child: bar),
          ),
        );
    await t.pumpWidget(app(const EdgeInsets.only(bottom: 34)));
    expect(find.descendant(of: find.byKey(const Key('embrulho')), matching: find.byType(GlassTabBar)), findsOneWidget);
    await t.pumpWidget(app(const EdgeInsets.only(right: 85, bottom: 34)));
    await t.pump();
    expect(find.descendant(of: find.byKey(const Key('embrulho')), matching: find.byType(GlassTabBar)), findsOneWidget);
  });

  testWidgets('behind: o app desenha o que há atrás da barra e nada é filtrado, na cápsula e no trilho', (t) async {
    Widget app(EdgeInsets p, Widget? behind) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: p),
            child: GlassDuoFrame(child: child!),
          ),
          home: GlassNavScaffold(
            body: const SizedBox.expand(),
            items: _items,
            currentIndex: 0,
            onSelected: (_) {},
            selectedColor: Colors.green,
            behind: behind,
          ),
        );
    for (final p in const [EdgeInsets.only(bottom: 34), EdgeInsets.only(right: 85, bottom: 34)]) {
      await t.pumpWidget(app(p, null));
      await t.pump();
      expect(find.byType(BackdropFilter), findsOneWidget, reason: 'sem a opção, igual a antes');
      final size = t.getSize(find.byType(GlassTabBar));
      await t.pumpWidget(app(p, const ColoredBox(key: Key('atrás'), color: Colors.red)));
      await t.pump();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(t.getSize(find.byKey(const Key('atrás'))), size);
      expect(t.getSize(find.byType(GlassTabBar)), size);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Duo: a coluna mostra o fundo do app, nunca preto', (t) async {
    const fundo = Color(0xFFFBF9F6);
    Widget app({Color? background}) => MaterialApp(
          theme: ThemeData(scaffoldBackgroundColor: fundo),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(right: 85, bottom: 34)),
            child: GlassDuoFrame(background: background, child: child!),
          ),
          home: const SizedBox.expand(),
        );
    Finder coluna(Color c) => find.byWidgetPredicate((w) => w is ColoredBox && w.color == c);

    await t.pumpWidget(app());
    expect(coluna(fundo), findsOneWidget, reason: 'sem nada atrás da moldura a coluna saía preta');
    expect(t.getRect(coluna(fundo)), const Rect.fromLTRB(381, 0, 466, 678));

    // App que pinta o próprio fundo (degradê) em volta da moldura pede transparente.
    await t.pumpWidget(app(background: Colors.transparent));
    expect(coluna(fundo), findsNothing);
  });

  testWidgets('Duo fullBleed: o app vai de fora a fora, o trilho flutua por cima e o conteúdo das abas para antes', (t) async {
    late EdgeInsets visto;
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(right: 85, bottom: 34)),
        child: GlassDuoFrame(
          fullBleed: true,
          child: Builder(builder: (context) {
            visto = MediaQuery.paddingOf(context);
            return KeyedSubtree(key: const Key('app'), child: child!);
          }),
        ),
      ),
      home: GlassNavScaffold(
        body: const SizedBox.expand(key: Key('tabs')),
        items: _items,
        currentIndex: 0,
        onSelected: (_) {},
        selectedColor: Colors.green,
      ),
    ));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('app'))).right, 466, reason: 'largura toda, fundo passa por baixo da coluna');
    expect(visto.right, 85, reason: 'a coluna chega às telas como recuo, igual à status bar');
    expect(t.getRect(find.byType(Scaffold)).right, 466);
    expect(t.getRect(find.byKey(const Key('tabs'))).right, 381, reason: 'conteúdo das abas fora do relógio');
    expect(t.getCenter(find.byType(GlassTabBar)).dx, greaterThan(381));
    expect(find.byWidgetPredicate((w) => w is ColoredBox && w.color == ThemeData().scaffoldBackgroundColor), findsNothing,
        reason: 'sem faixa pintada à parte');
  });

  testWidgets('Duo fullBleed + bleedBody: faixa das abas vai até a borda e recebe o recuo da coluna', (t) async {
    late EdgeInsets visto;
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(right: 85, bottom: 34)),
        child: GlassDuoFrame(fullBleed: true, child: child!),
      ),
      home: GlassNavScaffold(
        bleedBody: true,
        body: Builder(builder: (context) {
          visto = MediaQuery.paddingOf(context);
          return const SizedBox.expand(key: Key('tabs'));
        }),
        items: _items,
        currentIndex: 0,
        onSelected: (_) {},
        selectedColor: Colors.green,
      ),
    ));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('tabs'))).right, 466);
    expect(visto.right, 85, reason: 'a tela sabe onde está o relógio');
  });

  testWidgets('fora do Duo a moldura não muda nada: cápsula embaixo', (t) async {
    await t.pumpWidget(_app(const EdgeInsets.only(top: 59, bottom: 34)));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('tabs'))).right, 466);
    expect(t.widget<GlassTabBar>(find.byType(GlassTabBar)).axis, Axis.horizontal);
  });
}

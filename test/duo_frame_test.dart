import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _items = [
  GlassNavItem(icon: Icon(Icons.home_outlined), label: 'Início'),
  GlassNavItem(icon: Icon(Icons.person_outline), label: 'Perfil'),
];

final _nav = GlobalKey<NavigatorState>();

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
      home: GlassNavScaffold(
        body: const SizedBox.expand(key: Key('tabs')),
        items: _items,
        currentIndex: 0,
        onSelected: (_) {},
        selectedColor: Colors.green,
      ),
    );

void main() {
  setUp(() {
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

  testWidgets('fora do Duo a moldura não muda nada: cápsula embaixo', (t) async {
    await t.pumpWidget(_app(const EdgeInsets.only(top: 59, bottom: 34)));
    await t.pump();
    expect(t.getRect(find.byKey(const Key('tabs'))).right, 466);
    expect(t.widget<GlassTabBar>(find.byType(GlassTabBar)).axis, Axis.horizontal);
  });
}

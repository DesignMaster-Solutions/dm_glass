import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// iPhone Duo open and upright, measured on iOS 27.3: 669x951, safe area 82 on
// top, and the clock only takes the 144x82 top right corner.
const _clock = Rect.fromLTWH(525, 0, 144, 82);

Widget _app(Widget home, {double top = 82, ThemeData? theme}) => MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: EdgeInsets.only(top: top, bottom: 34)),
        child: GlassDuoFrame(child: child!),
      ),
      home: home,
    );

final _bar = AppBar(
  title: const Text('Clientes'),
  actions: [IconButton(key: const Key('add'), onPressed: () {}, icon: const Icon(Icons.add))],
);

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(669, 951);
    view.devicePixelRatio = 1;
  });
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('Duo open upright: the bar sits beside the clock, never under it', (t) async {
    await t.pumpWidget(_app(GlassScaffold(appBar: _bar, body: const SizedBox.expand(key: Key('body')))));
    final add = t.getRect(find.byKey(const Key('add')));
    expect(add.bottom, lessThanOrEqualTo(_clock.bottom), reason: 'on the clock row');
    expect(add.right, lessThanOrEqualTo(_clock.left));
    expect(add.center.dy, closeTo(48, 2), reason: 'centered on the clock');
    expect(t.getRect(find.byKey(const Key('body'))).top, 78, reason: 'the page wins the room');
  }, variant: ios);

  testWidgets('a short bar does not pull the page under the clock', (t) async {
    await t.pumpWidget(_app(GlassScaffold(
      appBar: AppBar(toolbarHeight: 44),
      body: const SizedBox.expand(key: Key('body')),
    )));
    expect(t.getRect(find.byKey(const Key('body'))).top, greaterThanOrEqualTo(78));
  }, variant: ios);

  testWidgets('a screen with no bar keeps its safe area', (t) async {
    await t.pumpWidget(_app(const GlassScaffold(body: SafeArea(child: SizedBox.expand(key: Key('body'))))));
    expect(t.getRect(find.byKey(const Key('body'))).top, 82);
  }, variant: ios);

  testWidgets('a bar inside another screen is not pushed aside', (t) async {
    await t.pumpWidget(_app(GlassScaffold(
      appBar: AppBar(),
      body: GlassScaffold(appBar: _bar),
    )));
    expect(t.getRect(find.byKey(const Key('add'))).right, 669);
  }, variant: ios);

  testWidgets('the drawer on the right stays below the clock', (t) async {
    await t.pumpWidget(_app(GlassScaffold(
      appBar: AppBar(),
      endDrawer: const Drawer(child: SafeArea(child: SizedBox.expand(key: Key('drawer')))),
    )));
    t.state<ScaffoldState>(find.byType(Scaffold)).openEndDrawer();
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(const Key('drawer'))).top, 82);
  }, variant: ios);

  testWidgets('iPhone and iPad: same as Scaffold', (t) async {
    for (final (size, top) in [(const Size(440, 956), 62.0), (const Size(744, 1133), 24.0)]) {
      t.view.physicalSize = size;
      await t.pumpWidget(_app(GlassScaffold(appBar: _bar), top: top));
      final add = t.getRect(find.byKey(const Key('add')));
      expect(add.right, size.width);
      expect(add.center.dy, top + 28);
    }
  }, variant: ios);

  testWidgets('folding keeps what the person typed', (t) async {
    Widget page(double top) => _app(top: top, GlassScaffold(appBar: _bar, body: const TextField()));
    await t.pumpWidget(page(82));
    await t.enterText(find.byType(TextField), 'oi');
    t.view.physicalSize = const Size(466, 678);
    await t.pumpWidget(page(0));
    expect(find.text('oi'), findsOneWidget);
  }, variant: ios);

  testWidgets('no bar on screen: the clock follows the theme, not the last bar', (t) async {
    for (final (theme, bar, icons) in [
      (ThemeData.light(), Colors.black, Brightness.dark),
      (ThemeData.dark(), Colors.white, Brightness.light),
    ]) {
      await t.pumpWidget(_app(GlassScaffold(appBar: AppBar(backgroundColor: bar)), theme: theme));
      await t.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, isNot(icons), reason: 'a bar still rules its clock');
      t.state<NavigatorState>(find.byType(Navigator)).push(
            PageRouteBuilder<void>(pageBuilder: (_, _, _) => const GlassScaffold(body: SizedBox.expand())),
          );
      await t.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons);
      await t.pumpWidget(const SizedBox());
    }
  }, variant: ios);

  testWidgets('dark page under another Theme class (material_ui): the clock is white', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData.fromView(t.view),
        child: const GlassDuoFrame(background: Color(0xFF111111), child: SizedBox.expand()),
      ),
    ));
    final region = t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first);
    expect(region.value, SystemUiOverlayStyle.light);
  }, variant: ios);

  testWidgets('a clear background says nothing: on a light theme the clock stays dark', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: ThemeData.light(),
      builder: (_, _) => const GlassDuoFrame(background: Colors.transparent, child: SizedBox.expand()),
    ));
    final region = t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first);
    expect(region.value, SystemUiOverlayStyle.dark);
  }, variant: ios);
}

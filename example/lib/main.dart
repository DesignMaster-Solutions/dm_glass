import 'package:dm_glass/dm_glass.dart';
import 'package:flutter/material.dart';

void main() => runApp(const Demo());

class Demo extends StatefulWidget {
  const Demo({super.key});
  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  int tab = 0;
  static const tabs = [
    GlassNavItem(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: 'Hoje'),
    GlassNavItem(icon: Icon(Icons.eco_outlined), selectedIcon: Icon(Icons.eco), label: 'Saúde'),
    GlassNavItem(icon: Icon(Icons.park_outlined), selectedIcon: Icon(Icons.park), label: 'Rotina'),
    GlassNavItem(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        // Light theme shows the Duo column problem best: it must not be black.
        theme: ThemeData(colorSchemeSeed: const Color(0xFF00BFA5), scaffoldBackgroundColor: const Color(0xFFF3F7F5)),
        builder: (context, child) => GlassDuoFrame(fullBleed: true, child: child!),
        home: Builder(
          builder: (context) => GlassNavScaffold(
            items: tabs,
            currentIndex: tab,
            onSelected: (i) => setState(() => tab = i),
            selectedColor: const Color(0xFF3DDC97),
            body: _Feed(title: tabs[tab].label),
          ),
        ),
      );
}

class _Feed extends StatelessWidget {
  const _Feed({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    const colors = [Color(0xFF4A2338), Color(0xFF1F3B36), Color(0xFF2B2F4F), Color(0xFF4B3A1C)];
    return ListView(
      padding: EdgeInsets.fromLTRB(16, mq.padding.top + 12, 16, mq.padding.bottom + 16),
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        Text(
          'tela ${mq.size.width.round()}x${mq.size.height.round()} · recuo '
          'E${mq.padding.left.round()} D${mq.padding.right.round()} '
          'C${mq.padding.top.round()} B${mq.padding.bottom.round()}',
          key: const Key('metrics'),
        ),
        for (var i = 0; i < 8; i++)
          Container(
            height: 150,
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(colors: [colors[i % 4], colors[(i + 1) % 4]]),
            ),
            child: Text('Cartão ${i + 1}', style: Theme.of(context).textTheme.titleLarge),
          ),
      ],
    );
  }
}

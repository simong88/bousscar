import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_controller.dart';
import '../core/hunt.dart';
import 'compass_page.dart';
import 'map_page.dart';
import 'theme.dart';

class BousscarApp extends StatelessWidget {
  const BousscarApp({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bousscar',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: HomeShell(controller: controller),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({required this.controller, super.key});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  /// La carte n'est créée qu'à sa première ouverture : une simple boussole
  /// n'a pas besoin de réseau.
  bool _mapOpened = false;
  HuntPhase _lastPhase = HuntPhase.none;
  late final AppLifecycleListener _lifecycle;

  AppController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastPhase = _controller.hunt.phase;
    _controller.addListener(_onChange);
    _lifecycle = AppLifecycleListener(
      onHide: _controller.pause,
      onShow: _controller.resume,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final phase = _controller.hunt.phase;
    final justFound =
        phase == HuntPhase.found && _lastPhase == HuntPhase.hunting;
    _lastPhase = phase;
    if (justFound) _celebrate();
  }

  Future<void> _celebrate() async {
    HapticFeedback.heavyImpact();
    final seeMap = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          Icons.emoji_events,
          size: 56,
          color: CompassColors.of(context).treasure,
        ),
        title: const Text('Trésor trouvé !'),
        content: const Text(
          'Bravo, tu y es. Le trésor est de nouveau visible sur la carte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Voir la carte'),
          ),
        ],
      ),
    );
    if (seeMap ?? false) _open(1);
  }

  void _open(int tab) {
    if (!mounted) return;
    setState(() {
      _tab = tab;
      _mapOpened = _mapOpened || tab == 1;
    });
    // La carte et le trésor n'ont de sens qu'avec la position.
    if (tab == 1 && _controller.location == LocationStatus.off) {
      _controller.enableLocation();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _tab,
      children: [
        CompassPage(controller: _controller, openMap: () => _open(1)),
        if (_mapOpened)
          MapPage(controller: _controller, openCompass: () => _open(0))
        else
          const SizedBox.shrink(),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _open,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.explore_outlined),
          selectedIcon: Icon(Icons.explore),
          label: 'Boussole',
        ),
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          selectedIcon: Icon(Icons.map),
          label: 'Carte',
        ),
      ],
    ),
  );
}

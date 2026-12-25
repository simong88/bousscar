import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_controller.dart';
import '../core/geo.dart';
import '../core/hunt.dart';
import 'location_notice.dart';
import 'theme.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    required this.controller,
    required this.openCompass,
    super.key,
  });

  final AppController controller;
  final VoidCallback openCompass;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const _france = LatLng(46.6, 2.4);
  static const _closeZoom = 17.0;

  /// En dessous, un doigt couvre plusieurs rues : trop vague pour un trésor.
  static const _minPlacingZoom = 15.0;

  final _map = MapController();
  late double _zoom;
  late bool _centeredOnUser;
  late HuntPhase _lastPhase;

  AppController get _controller => widget.controller;

  /// Le trésor, sauf pendant la chasse où il doit rester secret.
  LatLng? get _visibleTreasure => _controller.hunt.phase == HuntPhase.hunting
      ? null
      : _controller.hunt.treasure;

  LatLng? get _startPoint => _visibleTreasure ?? _controller.fix?.point;

  @override
  void initState() {
    super.initState();
    _zoom = _startPoint == null ? 5 : _closeZoom;
    _centeredOnUser = _startPoint != null;
    _lastPhase = _controller.hunt.phase;
    _controller.addListener(_onChange);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    _map.dispose();
    super.dispose();
  }

  void _onChange() {
    final justFound =
        _controller.hunt.phase == HuntPhase.found &&
        _lastPhase != HuntPhase.found;
    _lastPhase = _controller.hunt.phase;
    if (justFound) {
      _map.move(_controller.hunt.treasure!, _closeZoom);
      return;
    }
    if (_centeredOnUser || _controller.fix == null) return;
    _centeredOnUser = true;
    _centerOnUser();
  }

  void _centerOnUser() {
    if (_controller.fix case final fix?) {
      _map.move(fix.point, max(_map.camera.zoom, _closeZoom));
    }
  }

  void _place() => _controller.placeTreasure(_map.camera.center);

  Future<void> _start() async {
    final showDistance = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _StartDialog(showDistance: _controller.hunt.showDistance),
    );
    if (showDistance == null || !mounted) return;
    _controller.startHunt(showDistance: showDistance);
    // La carte est souvent centrée sur le trésor : la laisser là trahirait
    // sa cachette.
    _centerOnUser();
    widget.openCompass();
  }

  Future<void> _stop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Arrêter la chasse ?'),
        content: const Text('Le trésor réapparaîtra sur la carte.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuer à chercher'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Arrêter'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) _controller.stopHunt();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final fix = _controller.fix;
      final placing = _controller.hunt.phase == HuntPhase.none;
      return Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                _buildMap(),
                if (placing)
                  // La pointe de l'épingle est au centre exact de la carte.
                  Center(
                    child: IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 48),
                        child: _pin(context),
                      ),
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: LocationNotice(controller: _controller),
                  ),
                ),
                if (fix != null)
                  Positioned(
                    right: 12,
                    bottom: 32,
                    child: FloatingActionButton.small(
                      onPressed: _centerOnUser,
                      tooltip: 'Centrer sur ma position',
                      child: const Icon(Icons.my_location),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildPanel(context),
          ),
        ],
      );
    },
  );

  Widget _buildMap() {
    final fix = _controller.fix;
    final treasure = _visibleTreasure;
    final scheme = Theme.of(context).colorScheme;
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: _startPoint ?? _france,
        initialZoom: _zoom,
        minZoom: 3,
        maxZoom: 19,
        // Le nord reste en haut : la carte et la boussole se lisent ensemble.
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onPositionChanged: (camera, _) {
          final crossed =
              (camera.zoom >= _minPlacingZoom) != (_zoom >= _minPlacingZoom);
          _zoom = camera.zoom;
          if (crossed) {
            // Appelé parfois pendant la construction de la carte.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() {});
            });
          }
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'dev.bousscar.bousscar',
          maxNativeZoom: 19,
        ),
        if (fix != null) ...[
          CircleLayer(
            circles: [
              CircleMarker(
                point: fix.point,
                radius: fix.accuracy,
                useRadiusInMeter: true,
                color: scheme.primary.withValues(alpha: 0.12),
                borderColor: scheme.primary.withValues(alpha: 0.4),
                borderStrokeWidth: 1,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: fix.point,
                width: 40,
                height: 40,
                child: _UserMarker(controller: _controller),
              ),
            ],
          ),
        ],
        if (treasure != null)
          MarkerLayer(
            markers: [
              Marker(
                point: treasure,
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: _pin(context),
              ),
            ],
          ),
        SimpleAttributionLayer(builder: (_) => const Text('© OpenStreetMap')),
      ],
    );
  }

  Widget _pin(BuildContext context) => Icon(
    Icons.place,
    size: 48,
    color: CompassColors.light.north,
    shadows: const [Shadow(blurRadius: 6, color: Colors.black45)],
    semanticLabel: 'Trésor',
  );

  Widget _buildPanel(BuildContext context) {
    final distance = _controller.treasureDistance;
    final away = distance == null ? '' : ' à ${formatDistance(distance)}';
    return switch (_controller.hunt.phase) {
      HuntPhase.none => _Panel(
        title: 'Où cacher le trésor ?',
        message: _zoom < _minPlacingZoom
            ? 'Zoome sur la carte pour choisir un endroit précis.'
            : "Déplace la carte pour amener l'épingle sur la cachette.",
        actions: [
          FilledButton(
            onPressed: _zoom < _minPlacingZoom ? null : _place,
            child: const Text('Cacher le trésor ici'),
          ),
        ],
      ),
      HuntPhase.placed => _Panel(
        title: 'Trésor caché$away',
        message: 'Lance la chasse, puis passe le téléphone à qui le cherche.',
        actions: [
          OutlinedButton(
            onPressed: _controller.clearHunt,
            child: const Text('Déplacer'),
          ),
          FilledButton(
            onPressed: _controller.fix == null ? null : _start,
            child: const Text('Lancer la chasse'),
          ),
        ],
      ),
      HuntPhase.hunting => _Panel(
        title: 'Chasse en cours',
        message: "Le trésor n'est plus sur la carte. Suis la boussole !",
        actions: [
          TextButton(onPressed: _stop, child: const Text('Arrêter')),
          FilledButton(
            onPressed: widget.openCompass,
            child: const Text('Voir la boussole'),
          ),
        ],
      ),
      HuntPhase.found => _Panel(
        title: 'Trésor trouvé !',
        message: 'Voici où il était caché.',
        actions: [
          FilledButton(
            onPressed: _controller.clearHunt,
            child: const Text('Nouvelle chasse'),
          ),
        ],
      ),
    };
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.message,
    required this.actions,
  });

  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 4),
      Text(message),
      const SizedBox(height: 12),
      Row(
        spacing: 12,
        children: [for (final action in actions) Expanded(child: action)],
      ),
    ],
  );
}

/// La position du joueur, avec une flèche dans la direction du téléphone.
class _UserMarker extends StatelessWidget {
  const _UserMarker({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller.magneticHeading,
    builder: (context, magnetic, _) {
      final scheme = Theme.of(context).colorScheme;
      return Transform.rotate(
        angle: magnetic == null
            ? 0
            : controller.trueHeading(magnetic) * pi / 180,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
            border: Border.all(color: scheme.onPrimary, width: 2),
          ),
          child: Icon(
            magnetic == null ? Icons.person : Icons.navigation,
            size: 22,
            color: scheme.onPrimary,
          ),
        ),
      );
    },
  );
}

class _StartDialog extends StatefulWidget {
  const _StartDialog({required this.showDistance});

  final bool showDistance;

  @override
  State<_StartDialog> createState() => _StartDialogState();
}

class _StartDialogState extends State<_StartDialog> {
  late bool _showDistance = widget.showDistance;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Lancer la chasse'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Le trésor va disparaître de la carte : seule la boussole '
          "l'indiquera.",
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Afficher la distance'),
          value: _showDistance,
          onChanged: (value) => setState(() => _showDistance = value),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _showDistance),
        child: const Text("C'est parti"),
      ),
    ],
  );
}

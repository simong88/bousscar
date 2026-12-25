import 'dart:math';

import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../core/geo.dart';
import '../core/hunt.dart';
import 'compass_dial.dart';
import 'location_notice.dart';
import 'theme.dart';

class CompassPage extends StatelessWidget {
  const CompassPage({
    required this.controller,
    required this.openMap,
    super.key,
  });

  final AppController controller;
  final VoidCallback openMap;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        const padding = EdgeInsets.fromLTRB(24, 16, 24, 16);
        // Sur un petit écran, la page défile plutôt que de déborder.
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - padding.vertical,
            ),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Répartit l'espace libre : un tiers en haut, le reste en
                  // bas.
                  const SizedBox.shrink(),
                  ValueListenableBuilder(
                    valueListenable: controller.magneticHeading,
                    builder: (context, magnetic, _) => _Reading(
                      controller: controller,
                      magnetic: magnetic,
                      dialSize: min(
                        constraints.maxWidth - padding.horizontal,
                        constraints.maxHeight * 0.52,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Column(
                    children: [
                      _Notice(controller: controller),
                      _Footer(controller: controller, openMap: openMap),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Tout ce qui bouge avec le téléphone : cap, cadran et consigne.
class _Reading extends StatelessWidget {
  const _Reading({
    required this.controller,
    required this.magnetic,
    required this.dialSize,
  });

  final AppController controller;
  final double? magnetic;
  final double dialSize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CompassColors.of(context);
    final heading = switch (magnetic) {
      final value? => controller.displayHeading(value),
      null => null,
    };
    final angle = switch ((magnetic, controller.treasureBearing)) {
      // Trésor trouvé : l'aiguille du nord reprend sa place.
      _ when controller.hunt.phase == HuntPhase.found => null,
      (final value?, final bearing?) => turnAngle(
        controller.trueHeading(value),
        bearing,
      ),
      _ => null,
    };
    final hunt = controller.hunt;
    final distance = controller.treasureDistance;
    final distanceVisible =
        distance != null &&
        (hunt.phase == HuntPhase.placed ||
            hunt.phase == HuntPhase.hunting && hunt.showDistance);

    return Column(
      children: [
        Text(
          heading == null
              ? '– –'
              : '${heading.round() % 360}° ${cardinal(heading)}',
          style: text.displayMedium?.copyWith(
            color: colors.ink,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        TextButton(
          onPressed: controller.fix == null ? null : controller.toggleNorth,
          child: Text(
            controller.trueNorth ? 'Nord géographique' : 'Nord magnétique',
          ),
        ),
        const SizedBox(height: 8),
        SizedBox.square(
          dimension: dialSize,
          child: CompassDial(heading: heading, treasureAngle: angle),
        ),
        if (hunt.treasure != null) ...[
          const SizedBox(height: 12),
          if (distanceVisible)
            Text(
              formatDistance(distance),
              style: text.headlineMedium?.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          Text(
            hunt.phase == HuntPhase.found
                ? 'Trésor trouvé !'
                : angle == null
                ? 'Recherche de la direction…'
                : _guidance(angle),
            style: text.titleMedium,
          ),
        ],
      ],
    );
  }

  static String _guidance(double angle) => switch (angle) {
    > 150 || < -150 => 'Le trésor est derrière toi',
    > 10 => 'Tourne à droite',
    < -10 => 'Tourne à gauche',
    _ => 'Tout droit !',
  };
}

/// Un problème de capteur ou de position, s'il y en a un.
class _Notice extends StatelessWidget {
  const _Notice({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final child = switch (controller.sensor) {
      SensorStatus.needsPermission => NoticeCard(
        icon: Icons.explore_off,
        message: 'Le navigateur demande ton accord pour lire la boussole.',
        action: 'Autoriser',
        onAction: controller.enableSensor,
      ),
      SensorStatus.unavailable => const NoticeCard(
        icon: Icons.explore_off,
        message: "Aucune boussole n'a été détectée sur cet appareil.",
      ),
      _ when controller.needsCalibration => const NoticeCard(
        icon: Icons.all_inclusive,
        message:
            'Boussole imprécise. Éloigne-toi du métal et dessine un 8 en '
            "l'air avec le téléphone.",
      ),
      _ when controller.hunt.treasure != null => LocationNotice(
        controller: controller,
      ),
      _ => null,
    };
    return child == null
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(bottom: 12), child: child);
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.controller, required this.openMap});

  final AppController controller;
  final VoidCallback openMap;

  @override
  Widget build(BuildContext context) {
    final fix = controller.fix;
    final distance = controller.treasureDistance;
    return switch (controller.hunt.phase) {
      HuntPhase.none => Column(
        children: [
          if (fix != null) ...[
            Text(
              '${_coordinate(fix.point.latitude, 'N', 'S')}   '
              '${_coordinate(fix.point.longitude, 'E', 'O')}',
            ),
            Text(
              [
                if (fix.altitude case final altitude?)
                  'Altitude ${altitude.round()} m',
                'Précision ± ${fix.accuracy.round()} m',
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: openMap,
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Cacher un trésor'),
          ),
        ],
      ),
      HuntPhase.placed => FilledButton.tonal(
        onPressed: openMap,
        child: const Text('Préparer la chasse sur la carte'),
      ),
      // Le GPS peut se tromper de quelques mètres : quand le chercheur voit le
      // trésor, il peut le dire lui-même.
      HuntPhase.hunting => FilledButton.icon(
        onPressed: distance != null && distance <= 50
            ? controller.markFound
            : null,
        icon: const Icon(Icons.emoji_events_outlined),
        label: const Text("Je l'ai trouvé !"),
      ),
      HuntPhase.found => FilledButton(
        onPressed: controller.clearHunt,
        child: const Text('Terminer cette chasse'),
      ),
    };
  }

  static String _coordinate(double value, String positive, String negative) =>
      '${value.abs().toStringAsFixed(5).replaceAll('.', ',')}° '
      '${value >= 0 ? positive : negative}';
}

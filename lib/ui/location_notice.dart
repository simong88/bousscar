import 'package:flutter/material.dart';

import '../app_controller.dart';

class NoticeCard extends StatelessWidget {
  const NoticeCard({
    required this.icon,
    required this.message,
    this.action,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
            if (action case final action?)
              TextButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }
}

/// Explique pourquoi la position manque et propose d'y remédier. Vide quand
/// tout va bien.
class LocationNotice extends StatelessWidget {
  const LocationNotice({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) => switch (controller.location) {
    LocationStatus.active => const SizedBox.shrink(),
    LocationStatus.searching => const NoticeCard(
      icon: Icons.gps_not_fixed,
      message: 'Recherche de ta position…',
    ),
    LocationStatus.off || LocationStatus.denied => NoticeCard(
      icon: Icons.location_off,
      message: "L'accès à ta position est nécessaire pour la chasse.",
      action: 'Autoriser',
      onAction: controller.enableLocation,
    ),
    LocationStatus.deniedForever => NoticeCard(
      icon: Icons.location_off,
      message: "L'accès à ta position est bloqué dans les réglages.",
      action: 'Réglages',
      onAction: controller.openLocationSettings,
    ),
    LocationStatus.serviceDisabled => NoticeCard(
      icon: Icons.location_off,
      message: 'La localisation est coupée. Active-la, puis réessaie.',
      action: 'Réessayer',
      onAction: controller.enableLocation,
    ),
  };
}

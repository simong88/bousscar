import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_rotation_sensor/flutter_rotation_sensor.dart';

import '../core/heading.dart';

class HeadingReading {
  const HeadingReading(this.degrees, this.timestamp, {this.accuracy});

  /// Cap par rapport au nord magnétique.
  final double degrees;
  final Duration timestamp;

  /// Marge d'erreur en degrés, si le téléphone la donne.
  final double? accuracy;
}

/// Source du cap. Interface séparée pour tester l'application sans capteur.
abstract interface class HeadingSource {
  /// Vrai si l'utilisateur doit d'abord toucher un bouton pour autoriser
  /// l'accès au capteur (Safari sur iPhone).
  bool get needsPermission;

  /// À appeler directement depuis un appui sur un bouton.
  Future<bool> requestPermission();

  Stream<HeadingReading> get readings;
}

class RotationHeadingSource implements HeadingSource {
  RotationHeadingSource() {
    RotationSensor.samplingPeriod = SensorInterval.gameInterval;
    RotationSensor.referenceFrame = ReferenceFrame.magneticNorth;
  }

  @override
  bool get needsPermission => RotationSensor.shouldRequestPermission;

  @override
  Future<bool> requestPermission() async =>
      await RotationSensor.requestPermission() == .granted;

  @override
  Stream<HeadingReading> get readings =>
      RotationSensor.orientationStream.map((event) {
        // Colonnes de la matrice : axes de l'appareil dans le repère terrestre.
        final m = event.rotationMatrix;
        return HeadingReading(
          headingFromAxes(
            yEast: m.b,
            yNorth: m.e,
            yUp: m.h,
            zEast: m.c,
            zNorth: m.f,
          ),
          Duration(microseconds: event.timestamp ~/ 1000),
          accuracy: event.accuracy < 0 ? null : event.accuracy * 180 / pi,
        );
      });
}

/// Aucun capteur sur cette plateforme.
class NoHeadingSource implements HeadingSource {
  @override
  bool get needsPermission => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Stream<HeadingReading> get readings => Stream.error(
    UnsupportedError('Pas de capteur sur $defaultTargetPlatform'),
  );
}

HeadingSource createHeadingSource() => RotationSensor.isPlatformSupported
    ? RotationHeadingSource()
    : NoHeadingSource();

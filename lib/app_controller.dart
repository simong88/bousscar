import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geomag/geomag.dart';
import 'package:latlong2/latlong.dart';

import 'core/geo.dart';
import 'core/heading.dart';
import 'core/hunt.dart';
import 'services/heading_source.dart';
import 'services/hunt_store.dart';
import 'services/location_source.dart';

enum SensorStatus { waiting, needsPermission, active, unavailable }

enum LocationStatus {
  /// Pas encore demandée.
  off,

  /// Autorisée, en attente du premier point.
  searching,
  active,
  denied,
  deniedForever,
  serviceDisabled,
}

/// Relie capteurs, chasse et interface.
class AppController extends ChangeNotifier {
  AppController({
    required this._headingSource,
    required this._locationSource,
    required this._store,
    this.sensorTimeout = const Duration(seconds: 4),
  });

  final HeadingSource _headingSource;
  final LocationSource _locationSource;
  final HuntStore _store;

  /// Délai sans mesure au bout duquel on considère le capteur absent.
  final Duration sensorTimeout;

  /// Au-delà de cette marge d'erreur, on propose de calibrer la boussole.
  static const poorAccuracy = 20.0;

  final _smoother = HeadingSmoother();
  StreamSubscription<HeadingReading>? _headingSubscription;
  StreamSubscription<Fix>? _locationSubscription;
  Timer? _sensorTimer;
  bool _locationWanted = false;
  bool _requestingLocation = false;
  Future<void> _lastSave = Future.value();

  /// Cap magnétique lissé. À part du reste, car il change des dizaines de fois
  /// par seconde et ne concerne que le cadran.
  final magneticHeading = ValueNotifier<double?>(null);

  SensorStatus sensor = SensorStatus.waiting;
  bool needsCalibration = false;
  LocationStatus location = LocationStatus.off;
  Fix? fix;
  Hunt hunt = Hunt.empty;

  /// Écart entre nord magnétique et nord géographique, à la position actuelle.
  double declination = 0;
  bool _trueNorth = false;

  /// Le cadran indique-t-il le nord géographique ? Il faut connaître la
  /// position pour le calculer.
  bool get trueNorth => _trueNorth && fix != null;

  /// Cap à afficher, selon le nord choisi.
  double displayHeading(double magnetic) =>
      trueNorth ? trueHeading(magnetic) : magnetic;

  double trueHeading(double magnetic) =>
      normalizeDegrees(magnetic + declination);

  double? get treasureDistance => switch ((fix, hunt.treasure)) {
    (final fix?, final treasure?) => distanceMeters(fix.point, treasure),
    _ => null,
  };

  /// Direction du trésor par rapport au nord géographique.
  double? get treasureBearing => switch ((fix, hunt.treasure)) {
    (final fix?, final treasure?) => bearingDegrees(fix.point, treasure),
    _ => null,
  };

  Future<void> start() async {
    if (_headingSource.needsPermission) {
      sensor = SensorStatus.needsPermission;
    } else {
      _listenHeading();
    }
    hunt = await _store.load();
    notifyListeners();
    if (await _locationSource.alreadyGranted) await enableLocation();
  }

  /// Coupe les capteurs quand l'application passe à l'arrière-plan.
  void pause() {
    _sensorTimer?.cancel();
    _headingSubscription?.cancel();
    _headingSubscription = null;
    _locationSubscription?.cancel();
    _locationSubscription = null;
  }

  void resume() {
    if (sensor != SensorStatus.needsPermission) _listenHeading();
    if (_locationWanted) _listenLocation();
  }

  Future<void> enableSensor() async {
    if (await _headingSource.requestPermission()) {
      sensor = SensorStatus.waiting;
      _listenHeading();
    } else {
      sensor = SensorStatus.unavailable;
    }
    notifyListeners();
  }

  void _listenHeading() {
    if (_headingSubscription != null) return;
    _sensorTimer?.cancel();
    _sensorTimer = Timer(sensorTimeout, () {
      if (sensor == SensorStatus.waiting) _setSensor(SensorStatus.unavailable);
    });
    _headingSubscription = _headingSource.readings.listen(
      (reading) {
        _sensorTimer?.cancel();
        magneticHeading.value = _smoother.add(
          reading.degrees,
          reading.timestamp,
        );
        final poor = (reading.accuracy ?? 0) > poorAccuracy;
        if (sensor != SensorStatus.active || poor != needsCalibration) {
          needsCalibration = poor;
          _setSensor(SensorStatus.active);
        }
      },
      onError: (Object _) {
        // Une mesure ratée ne condamne pas un capteur qui fonctionnait.
        if (sensor != SensorStatus.active) {
          _setSensor(SensorStatus.unavailable);
        }
      },
    );
  }

  void _setSensor(SensorStatus status) {
    sensor = status;
    notifyListeners();
  }

  /// Demande l'accès à la position si besoin, puis la suit.
  Future<void> enableLocation() async {
    if (_locationSubscription != null || _requestingLocation) return;
    _requestingLocation = true;
    final LocationAccess access;
    try {
      access = await _locationSource.requestAccess();
    } finally {
      _requestingLocation = false;
    }
    location = switch (access) {
      LocationAccess.granted => LocationStatus.searching,
      LocationAccess.denied => LocationStatus.denied,
      LocationAccess.deniedForever => LocationStatus.deniedForever,
      LocationAccess.serviceDisabled => LocationStatus.serviceDisabled,
    };
    if (access == LocationAccess.granted) {
      _locationWanted = true;
      _listenLocation();
    }
    notifyListeners();
  }

  Future<void> openLocationSettings() => _locationSource.openSettings();

  void _listenLocation() {
    if (_locationSubscription != null) return;
    _locationSubscription = _locationSource.fixes.listen(
      _onFix,
      onError: (Object error) {
        if (error is LocationStopped) {
          // On oublie le dernier point : il ferait pointer la boussole dans
          // une direction périmée.
          _locationSubscription?.cancel();
          _locationSubscription = null;
          fix = null;
          location = LocationStatus.serviceDisabled;
        } else {
          location = LocationStatus.searching;
        }
        notifyListeners();
      },
    );
  }

  void _onFix(Fix value) {
    fix = value;
    location = LocationStatus.active;
    declination = GeoMag()
        .calculate(value.point.latitude, value.point.longitude)
        .dec;
    _change(_withPosition(hunt));
  }

  /// Fait avancer la chasse selon la position actuelle, si elle est connue.
  Hunt _withPosition(Hunt value) => switch ((fix, value.treasure)) {
    (final fix?, final treasure?) => value.move(
      distance: distanceMeters(fix.point, treasure),
      accuracy: fix.accuracy,
    ),
    _ => value,
  };

  void toggleNorth() {
    _trueNorth = !_trueNorth;
    notifyListeners();
  }

  void placeTreasure(LatLng point) => _change(hunt.place(point));
  void startHunt({required bool showDistance}) =>
      _change(_withPosition(hunt.start(showDistance: showDistance)));
  void stopHunt() => _change(hunt.stop());
  void markFound() => _change(hunt.markFound());
  void clearHunt() => _change(Hunt.empty);

  void _change(Hunt value) {
    _setHunt(value);
    notifyListeners();
  }

  void _setHunt(Hunt value) {
    if (identical(value, hunt)) return;
    hunt = value;
    // L'une après l'autre, pour que le dernier état soit bien celui gardé.
    _lastSave = _lastSave.then((_) => _store.save(value)).catchError((
      Object error,
    ) {
      debugPrint('Chasse non enregistrée : $error');
    });
  }

  @override
  void dispose() {
    pause();
    magneticHeading.dispose();
    super.dispose();
  }
}

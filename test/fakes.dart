import 'dart:async';

import 'package:bousscar/app_controller.dart';
import 'package:bousscar/core/hunt.dart';
import 'package:bousscar/services/heading_source.dart';
import 'package:bousscar/services/hunt_store.dart';
import 'package:bousscar/services/location_source.dart';
import 'package:latlong2/latlong.dart';

class FakeHeading implements HeadingSource {
  final _readings = StreamController<HeadingReading>.broadcast(sync: true);
  int _seconds = 0;
  bool get listened => _readings.hasListener;

  /// Une seconde entre deux mesures : le lissage a le temps de converger.
  void emit(double degrees, {double? accuracy}) => _readings.add(
    HeadingReading(
      degrees,
      Duration(seconds: 5 * _seconds++),
      accuracy: accuracy,
    ),
  );
  void fail() => _readings.addError(Exception('pas de capteur'));

  @override
  bool needsPermission = false;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Stream<HeadingReading> get readings => _readings.stream;
}

class FakeLocation implements LocationSource {
  final _fixes = StreamController<Fix>.broadcast(sync: true);
  LocationAccess access = LocationAccess.granted;
  bool get listened => _fixes.hasListener;

  void emit(LatLng point, {double accuracy = 5}) =>
      _fixes.add(Fix(point, accuracy: accuracy, altitude: 35));
  void fail([Object error = const LocationStopped()]) => _fixes.addError(error);

  @override
  Future<bool> alreadyGranted = Future.value(false);

  @override
  Future<LocationAccess> requestAccess() async => access;

  @override
  Stream<Fix> get fixes => _fixes.stream;

  @override
  Future<void> openSettings() async {}
}

class FakeStore implements HuntStore {
  FakeStore([this.saved = Hunt.empty]);

  Hunt saved;

  @override
  Future<Hunt> load() async => saved;

  @override
  Future<void> save(Hunt hunt) async => saved = hunt;
}

class Bench {
  Bench({Hunt saved = Hunt.empty}) : store = FakeStore(saved);

  final heading = FakeHeading();
  final location = FakeLocation();
  final FakeStore store;
  late final controller = AppController(
    headingSource: heading,
    locationSource: location,
    store: store,
  );
}

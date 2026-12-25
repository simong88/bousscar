import 'package:bousscar/core/geo.dart';
import 'package:bousscar/core/heading.dart';
import 'package:bousscar/core/hunt.dart';
import 'package:flutter_rotation_sensor/flutter_rotation_sensor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const paris = LatLng(48.8566, 2.3522);
const lyon = LatLng(45.7640, 4.8357);

/// Cap calculé pour un téléphone orienté selon ces angles, en degrés.
double headingFor(double azimuth, double pitch, [double roll = 0]) {
  final m = EulerAngles(
    azimuth * pi / 180,
    pitch * pi / 180,
    roll * pi / 180,
  ).toRotationMatrix();
  return headingFromAxes(
    yEast: m.b,
    yNorth: m.e,
    yUp: m.h,
    zEast: m.c,
    zNorth: m.f,
  );
}

void main() {
  group('géographie', () {
    test('distance et direction Paris - Lyon', () {
      expect(distanceMeters(paris, lyon), closeTo(391499, 1));
      expect(bearingDegrees(paris, lyon), closeTo(150.51, 0.01));
    });

    test('les quatre directions', () {
      const here = LatLng(0, 0);
      expect(bearingDegrees(here, const LatLng(1, 0)), closeTo(0, 1e-9));
      expect(bearingDegrees(here, const LatLng(0, 1)), closeTo(90, 1e-9));
      expect(bearingDegrees(here, const LatLng(-1, 0)), closeTo(180, 1e-9));
      expect(bearingDegrees(here, const LatLng(0, -1)), closeTo(270, 1e-9));
    });

    test('le plus court chemin passe par le nord', () {
      expect(turnAngle(350, 10), 20);
      expect(turnAngle(10, 350), -20);
      expect(turnAngle(0, 180), 180);
    });

    test('points cardinaux et distances', () {
      expect(cardinal(359), 'N');
      expect(cardinal(270), 'O');
      expect(cardinal(-45), 'NO');
      expect(formatDistance(42.4), '42 m');
      expect(formatDistance(999.7), '1,0 km');
      expect(formatDistance(1540), '1,5 km');
    });
  });

  group('cap', () {
    test('identique à plat, incliné ou tenu droit', () {
      for (final azimuth in [0.0, 60.0, 180.0, 300.0]) {
        for (final pitch in [-30.0, 0.0, 30.0, 50.0, 70.0, 89.0]) {
          final error = turnAngle(azimuth, headingFor(azimuth, pitch));
          expect(error, closeTo(0, 0.1), reason: '$azimuth° / $pitch°');
        }
      }
    });

    test("pencher le téléphone à plat sur le côté ne change pas le cap", () {
      expect(headingFor(90, 10, 25), closeTo(90, 0.1));
    });

    test('le lissage autour du nord ne passe pas par le sud', () {
      final smoother = HeadingSmoother();
      for (var i = 0; i < 100; i++) {
        final value = smoother.add(
          i.isEven ? 358 : 2,
          Duration(milliseconds: 20 * i),
        );
        expect(turnAngle(0, value).abs(), lessThanOrEqualTo(2.01));
      }
    });

    test('le lissage finit par rejoindre le cap', () {
      final smoother = HeadingSmoother()..add(0, Duration.zero);
      expect(smoother.add(90, const Duration(seconds: 2)), closeTo(90, 0.1));
    });
  });

  group('chasse', () {
    Hunt started() => Hunt.empty.place(paris).start(showDistance: true);

    test('approcher à moins de 10 m gagne', () {
      var hunt = started().move(distance: 100, accuracy: 5);
      expect(hunt.phase, HuntPhase.hunting);
      hunt = hunt.move(distance: 11, accuracy: 5);
      expect(hunt.phase, HuntPhase.hunting);
      expect(hunt.move(distance: 9, accuracy: 5).phase, HuntPhase.found);
    });

    test("lancée à côté du trésor, elle n'est pas gagnée aussitôt", () {
      var hunt = started().move(distance: 3, accuracy: 5);
      expect(hunt.phase, HuntPhase.hunting);
      hunt = hunt.move(distance: 60, accuracy: 5);
      expect(hunt.move(distance: 3, accuracy: 5).phase, HuntPhase.found);
    });

    test('un GPS imprécis élargit le rayon, sans excès', () {
      expect(Hunt.foundRadius(3), 10);
      expect(Hunt.foundRadius(18), 18);
      expect(Hunt.foundRadius(500), 25);
    });

    test('hors chasse, se déplacer ne change rien', () {
      final hunt = Hunt.empty.place(paris);
      expect(identical(hunt.move(distance: 1, accuracy: 5), hunt), isTrue);
    });

    test('enregistrement et relecture', () {
      final hunt = Hunt.empty
          .place(paris)
          .start(showDistance: false)
          .move(distance: 100, accuracy: 5);
      final copy = Hunt.fromJson(hunt.toJson());
      expect(copy.toJson(), hunt.toJson());
      expect(copy.treasure, paris);
      expect(copy.armed, isTrue);
    });

    test('des données illisibles donnent une chasse vide', () {
      for (final json in [
        null,
        'x',
        {'phase': 'hunting'},
        {...started().toJson(), 'phase': 'inconnue'},
        {...started().toJson(), 'lat': 123},
      ]) {
        expect(Hunt.fromJson(json).phase, HuntPhase.none);
      }
    });
  });
}

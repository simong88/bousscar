import 'dart:math';

import 'geo.dart';

/// Cap magnétique, en degrés, déduit de l'orientation du téléphone.
///
/// ([yEast], [yNorth], [yUp]) est l'axe Y de l'appareil (le haut de l'écran)
/// et ([zEast], [zNorth]) la partie horizontale de son axe Z (qui sort de
/// l'écran), dans le repère est / nord / haut.
///
/// Téléphone à plat, le cap est la direction du haut de l'écran. Tenu droit
/// devant soi, le haut de l'écran vise le ciel : le cap devient celui du dos
/// de l'appareil. Entre les deux, on passe progressivement de l'un à l'autre.
double headingFromAxes({
  required double yEast,
  required double yNorth,
  required double yUp,
  required double zEast,
  required double zNorth,
}) {
  final t = ((yUp.abs() - 0.6) / 0.25).clamp(0.0, 1.0);
  final upright = t * t * (3 - 2 * t);
  // Écran vers le bas et haut de l'écran vers le sol : le dos regarde derrière.
  final back = yUp >= 0 ? -1.0 : 1.0;

  final yLength = max(sqrt(yEast * yEast + yNorth * yNorth), 1e-9);
  final zLength = max(sqrt(zEast * zEast + zNorth * zNorth), 1e-9);
  final east =
      (1 - upright) * yEast / yLength + upright * back * zEast / zLength;
  final north =
      (1 - upright) * yNorth / yLength + upright * back * zNorth / zLength;
  return normalizeDegrees(atan2(east, north) * 180 / pi);
}

/// Lisse le cap pour que l'aiguille ne tremble pas. Le calcul se fait sur un
/// vecteur : une moyenne d'angles se tromperait autour du nord (359° et 1°).
class HeadingSmoother {
  HeadingSmoother({this.timeConstant = const Duration(milliseconds: 150)});

  final Duration timeConstant;
  double? _x;
  double _y = 0;
  Duration _last = Duration.zero;

  double add(double degrees, Duration timestamp) {
    final x = cos(degrees * pi / 180);
    final y = sin(degrees * pi / 180);
    final previous = _x;
    final elapsed = (timestamp - _last).inMicroseconds;
    _last = timestamp;
    if (previous == null || elapsed < 0) {
      _x = x;
      _y = y;
    } else {
      final k = 1 - exp(-elapsed / timeConstant.inMicroseconds);
      _x = previous + (x - previous) * k;
      _y += (y - _y) * k;
    }
    return normalizeDegrees(atan2(_y, _x!) * 180 / pi);
  }
}

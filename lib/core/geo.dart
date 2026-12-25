import 'dart:math';

import 'package:latlong2/latlong.dart';

/// Rayon moyen de la Terre, en mètres.
const _earthRadius = 6371008.8;

double _rad(double degrees) => degrees * pi / 180;
double _deg(double radians) => radians * 180 / pi;

/// Ramène un angle en degrés dans [0, 360[.
double normalizeDegrees(double degrees) {
  final result = degrees % 360;
  // Un tout petit angle négatif peut s'arrondir à 360 exactement.
  return result >= 360 ? 0 : result;
}

/// Plus court angle pour aller de [from] à [to], dans ]-180, 180].
/// Positif vers la droite (sens horaire).
double turnAngle(double from, double to) {
  final delta = normalizeDegrees(to - from);
  return delta > 180 ? delta - 360 : delta;
}

/// Distance à vol d'oiseau entre deux points, en mètres.
double distanceMeters(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final h =
      pow(sin(dLat / 2), 2) +
      cos(_rad(a.latitude)) * cos(_rad(b.latitude)) * pow(sin(dLng / 2), 2);
  return 2 * _earthRadius * asin(sqrt(min(1, h)));
}

/// Direction de [to] vue depuis [from], en degrés par rapport au nord
/// géographique.
double bearingDegrees(LatLng from, LatLng to) {
  final lat1 = _rad(from.latitude);
  final lat2 = _rad(to.latitude);
  final dLng = _rad(to.longitude - from.longitude);
  final y = sin(dLng) * cos(lat2);
  final x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLng);
  return normalizeDegrees(_deg(atan2(y, x)));
}

const _cardinals = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];

/// Point cardinal le plus proche, en français (O pour ouest).
String cardinal(double degrees) =>
    _cardinals[(normalizeDegrees(degrees) / 45).round() % 8];

String formatDistance(double meters) => meters.round() < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

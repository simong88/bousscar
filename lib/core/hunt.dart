import 'package:latlong2/latlong.dart';

enum HuntPhase {
  /// Aucun trésor : l'application est une simple boussole.
  none,

  /// Trésor placé, visible sur la carte. On prépare la chasse.
  placed,

  /// Chasse en cours : le trésor n'apparaît plus sur la carte.
  hunting,

  /// Trésor trouvé, de nouveau visible sur la carte.
  found,
}

/// État de la chasse. Immuable, et enregistré à chaque changement.
class Hunt {
  const Hunt._(this.phase, this.treasure, this.showDistance, this.armed);

  static const empty = Hunt._(HuntPhase.none, null, true, false);

  final HuntPhase phase;
  final LatLng? treasure;

  /// Le chercheur voit-il la distance, ou seulement la direction ?
  final bool showDistance;

  /// Vrai dès que le chercheur s'est trouvé hors du rayon de découverte. Sans
  /// cela, une chasse lancée à côté du trésor serait gagnée aussitôt.
  final bool armed;

  Hunt place(LatLng point) =>
      Hunt._(HuntPhase.placed, point, showDistance, false);

  Hunt start({required bool showDistance}) => phase == HuntPhase.placed
      ? Hunt._(HuntPhase.hunting, treasure, showDistance, false)
      : this;

  /// Arrête la chasse sans perdre le trésor.
  Hunt stop() => phase == HuntPhase.hunting
      ? Hunt._(HuntPhase.placed, treasure, showDistance, false)
      : this;

  Hunt markFound() => phase == HuntPhase.hunting
      ? Hunt._(HuntPhase.found, treasure, showDistance, false)
      : this;

  /// Rayon de découverte : 10 m, élargi jusqu'à 25 m quand le GPS est imprécis.
  static double foundRadius(double accuracy) =>
      accuracy.isFinite ? accuracy.clamp(10, 25).toDouble() : 25;

  /// Prend en compte la nouvelle [distance] entre le chercheur et le trésor.
  Hunt move({required double distance, required double accuracy}) {
    if (phase != HuntPhase.hunting) return this;
    final inside = distance <= foundRadius(accuracy);
    if (inside && armed) return markFound();
    if (!inside && !armed) return Hunt._(phase, treasure, showDistance, true);
    return this;
  }

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'lat': treasure?.latitude,
    'lng': treasure?.longitude,
    'showDistance': showDistance,
    'armed': armed,
  };

  /// Relit un état enregistré. Des données illisibles donnent [empty].
  static Hunt fromJson(Object? json) {
    if (json
        case {
          'phase': final String name,
          'lat': final num lat,
          'lng': final num lng,
          'showDistance': final bool showDistance,
          'armed': final bool armed,
        }
        when lat.abs() <= 90 && lng.abs() <= 180) {
      final phase = HuntPhase.values.asNameMap()[name];
      if (phase != null && phase != HuntPhase.none) {
        final point = LatLng(lat.toDouble(), lng.toDouble());
        return Hunt._(phase, point, showDistance, armed);
      }
    }
    return empty;
  }
}

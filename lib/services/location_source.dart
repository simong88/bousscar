import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

class Fix {
  const Fix(this.point, {required this.accuracy, this.altitude});

  final LatLng point;

  /// Marge d'erreur en mètres.
  final double accuracy;
  final double? altitude;
}

/// La position ne reviendra pas toute seule : localisation coupée ou accès
/// retiré. Toute autre erreur est passagère (tunnel, intérieur…).
class LocationStopped implements Exception {
  const LocationStopped();
}

/// Source de la position. Interface séparée pour tester sans GPS.
abstract interface class LocationSource {
  /// L'accès est-il déjà accordé ? N'affiche aucune demande.
  Future<bool> get alreadyGranted;

  Future<LocationAccess> requestAccess();

  /// Émet [LocationStopped] si le suivi s'arrête pour de bon.
  Stream<Fix> get fixes;

  Future<void> openSettings();
}

class GeolocatorSource implements LocationSource {
  static bool _isGranted(LocationPermission permission) =>
      permission == LocationPermission.always ||
      permission == LocationPermission.whileInUse;

  @override
  Future<bool> get alreadyGranted async {
    try {
      return _isGranted(await Geolocator.checkPermission());
    } on Exception {
      // Certains navigateurs ne savent pas répondre : on demandera.
      return false;
    }
  }

  @override
  Future<LocationAccess> requestAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    final permission = await Geolocator.requestPermission();
    if (_isGranted(permission)) return LocationAccess.granted;
    return permission == LocationPermission.deniedForever
        ? LocationAccess.deniedForever
        : LocationAccess.denied;
  }

  static bool _isFinal(Object? error) =>
      error is LocationServiceDisabledException ||
      error is PermissionDeniedException;

  @override
  Stream<Fix> get fixes =>
      Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
            ),
          )
          .handleError(
            (Object _) => throw const LocationStopped(),
            test: _isFinal,
          )
          .map(
            (position) => Fix(
              LatLng(position.latitude, position.longitude),
              accuracy: position.accuracy,
              // Sans altitude connue, geolocator renvoie 0 avec une précision de 0.
              altitude: position.altitudeAccuracy > 0
                  ? position.altitude
                  : null,
            ),
          );

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }
}

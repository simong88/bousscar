import 'package:bousscar/app_controller.dart';
import 'package:bousscar/core/hunt.dart';
import 'package:bousscar/services/location_source.dart';
import 'package:bousscar/ui/app.dart';
import 'package:bousscar/ui/compass_dial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'fakes.dart';

const paris = LatLng(48.8566, 2.3522);

/// Environ 200 m à l'est de [paris].
const east = LatLng(48.8566, 2.35493);

Future<void> open(WidgetTester tester, Bench bench) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(BousscarApp(controller: bench.controller));
  await bench.controller.start();
  await tester.pump();
}

/// Comme [testWidgets], en coupant les capteurs à la fin.
void testApp(
  String description,
  Future<void> Function(WidgetTester tester, Bench bench) body, {
  Hunt saved = Hunt.empty,
}) => testWidgets(description, (tester) async {
  final bench = Bench(saved: saved);
  await body(tester, bench);
  bench.controller.pause();
});

/// La carte anime en continu : on avance le temps sans attendre le repos.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

CompassDial dial(WidgetTester tester) =>
    tester.widget(find.byType(CompassDial, skipOffstage: false));

LatLng mapCenter(WidgetTester tester) => tester
    .widget<FlutterMap>(find.byType(FlutterMap, skipOffstage: false))
    .mapController!
    .camera
    .center;

Finder get treasureMarker => find.descendant(
  of: find.byType(MarkerLayer, skipOffstage: false),
  matching: find.byIcon(Icons.place, skipOffstage: false),
  skipOffstage: false,
);

void main() {
  testApp('boussole simple, sans carte ni position', (tester, bench) async {
    await open(tester, bench);
    bench.heading.emit(270);
    await tester.pump();

    expect(find.text('270° O'), findsOneWidget);
    expect(find.text('Nord magnétique'), findsOneWidget);
    expect(dial(tester).treasureAngle, isNull);
    expect(find.byType(FlutterMap, skipOffstage: false), findsNothing);
    expect(bench.location.listened, isFalse);
  });

  testApp('capteur absent ou muet : on le dit', (tester, bench) async {
    await open(tester, bench);
    await tester.pump(const Duration(seconds: 5));
    expect(find.textContaining('Aucune boussole'), findsOneWidget);

    // Il se réveille finalement.
    bench.heading.emit(10);
    await tester.pump();
    expect(find.textContaining('Aucune boussole'), findsNothing);
  });

  testApp('boussole imprécise : on propose de calibrer', (tester, bench) async {
    await open(tester, bench);
    bench.heading.emit(10, accuracy: 45);
    await tester.pump();
    expect(find.textContaining('dessine un 8'), findsOneWidget);
    bench.heading.emit(10, accuracy: 5);
    await tester.pump();
    expect(find.textContaining('dessine un 8'), findsNothing);
  });

  testApp('chasse complète', (tester, bench) async {
    await open(tester, bench);
    bench.heading.emit(0);
    await tester.tap(find.text('Cacher un trésor'));
    await settle(tester);

    // Carte de France : trop loin pour placer un trésor précisément.
    FilledButton placeButton() => tester.widget(
      find.widgetWithText(FilledButton, 'Cacher le trésor ici'),
    );
    expect(placeButton().onPressed, isNull);

    // La première position recentre la carte.
    bench.location.emit(east);
    await settle(tester);
    expect(mapCenter(tester).longitude, closeTo(east.longitude, 1e-6));
    expect(placeButton().onPressed, isNotNull);
    await tester.tap(find.text('Cacher le trésor ici'));
    await settle(tester);
    expect(treasureMarker, findsOneWidget);
    expect(bench.store.saved.phase, HuntPhase.placed);

    // Celui qui cache s'éloigne vers l'ouest, puis lance la chasse.
    bench.location.emit(paris);
    await settle(tester);
    expect(find.text('Trésor caché à 200 m'), findsOneWidget);
    await tester.tap(find.text('Lancer la chasse'));
    await settle(tester);
    await tester.tap(find.text("C'est parti"));
    await settle(tester);

    // Le trésor est masqué, et la carte n'est plus centrée dessus.
    expect(treasureMarker, findsNothing);
    expect(mapCenter(tester).longitude, closeTo(paris.longitude, 1e-6));

    // De retour sur la boussole : trésor à l'est, téléphone au nord.
    expect(find.text('200 m'), findsOneWidget);
    expect(find.text('Tourne à droite'), findsOneWidget);
    final declination = bench.controller.declination;
    expect(declination, inInclusiveRange(1, 4));
    expect(dial(tester).treasureAngle, closeTo(90 - declination, 0.1));
    bench.heading.emit(90 - declination);
    await tester.pump();
    expect(find.text('Tout droit !'), findsOneWidget);

    bench.location.emit(const LatLng(48.8566, 2.35488));
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(bench.store.saved.phase, HuntPhase.found);
    expect(find.textContaining('Tourne'), findsNothing);
    await tester.tap(find.text('Voir la carte'));
    await settle(tester);
    expect(treasureMarker, findsOneWidget);
    await tester.tap(find.text('Nouvelle chasse'));
    await settle(tester);
    expect(bench.store.saved.phase, HuntPhase.none);
  });

  testApp(
    'distance masquée, et trésor déclaré trouvé',
    saved: Hunt.empty.place(east).start(showDistance: false),
    (tester, bench) async {
      await open(tester, bench);
      await bench.controller.enableLocation();
      bench.heading.emit(0);
      bench.location.emit(paris);
      await tester.pump();
      expect(find.text('200 m'), findsNothing);
      expect(find.text('Tourne à droite'), findsOneWidget);

      // Trop loin pour prétendre l'avoir trouvé.
      await tester.tap(find.text("Je l'ai trouvé !"));
      expect(bench.controller.hunt.phase, HuntPhase.hunting);
      bench.location.emit(const LatLng(48.8566, 2.35450));
      await tester.pump();
      await tester.tap(find.text("Je l'ai trouvé !"));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
    },
  );

  testApp(
    'chasse reprise après redémarrage : la carte ne trahit rien',
    saved: Hunt.empty.place(east).start(showDistance: true),
    (tester, bench) async {
      await open(tester, bench);
      await tester.tap(find.text('Carte'));
      await settle(tester);
      expect(treasureMarker, findsNothing);
      expect(mapCenter(tester).longitude, isNot(closeTo(east.longitude, 0.01)));
    },
  );

  testApp('position refusée, puis accordée', (tester, bench) async {
    bench.location.access = LocationAccess.denied;
    await open(tester, bench);
    await tester.tap(find.text('Carte'));
    await settle(tester);
    expect(find.textContaining('est nécessaire'), findsOneWidget);
    bench.location.access = LocationAccess.granted;
    await tester.tap(find.text('Autoriser'));
    await settle(tester);
    bench.location.emit(paris);
    await settle(tester);
    expect(find.textContaining('est nécessaire'), findsNothing);
    expect(bench.controller.location, LocationStatus.active);
  });

  testApp(
    'petit écran et grand texte : rien ne déborde',
    saved: Hunt.empty.place(east),
    (tester, bench) async {
      await open(tester, bench);
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await bench.controller.enableLocation();
      bench.heading.emit(0, accuracy: 45);
      bench.location.emit(paris);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Carte'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    },
  );

  test('en arrière-plan, les capteurs sont coupés puis repris', () async {
    final bench = Bench();
    await bench.controller.start();
    await bench.controller.enableLocation();
    bench.controller.pause();
    expect(bench.heading.listened || bench.location.listened, isFalse);
    bench.controller.resume();
    expect(bench.heading.listened && bench.location.listened, isTrue);
    bench.location
      ..emit(paris)
      ..fail();
    expect(bench.controller.fix, isNull);
    expect(bench.controller.location, LocationStatus.serviceDisabled);
    bench.controller.dispose();
  });

  test('une perte passagère du GPS se répare toute seule', () async {
    final bench = Bench();
    await bench.controller.start();
    await bench.controller.enableLocation();
    bench.location
      ..emit(paris)
      ..fail(Exception('tunnel'));
    expect(bench.controller.location, LocationStatus.searching);
    expect(bench.controller.fix, isNotNull);
    bench.location.emit(east);
    expect(bench.controller.location, LocationStatus.active);
    expect(bench.controller.fix!.point, east);
    bench.controller.dispose();
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'services/heading_source.dart';
import 'services/hunt_store.dart';
import 'services/location_source.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final controller = AppController(
    headingSource: createHeadingSource(),
    locationSource: GeolocatorSource(),
    store: HuntStore(),
  );
  runApp(BousscarApp(controller: controller));
  await controller.start();
}

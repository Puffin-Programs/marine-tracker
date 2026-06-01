// lib/main.dart
//
// Marine Tracker — desktop entry point.
// Configures the desktop window via window_manager, wires Provider state,
// and launches the map screen.
//
// Quick-start:
//   1. flutter pub get
//   2. flutter run -d macos  (or windows / linux)
//   3. App launches in Demo mode — no API key needed.
//   4. Open Settings (gear icon) → choose AISStream → paste your API key
//      → click APPLY & CONNECT for live vessel data.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'models/api_provider.dart';
import 'screens/map_screen.dart';
import 'theme/theme.dart';
import 'viewmodels/tracker_viewmodel.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // === Window configuration ===
  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    size: Size(1200, 760),
    minimumSize: Size(800, 600),
    center: true,
    backgroundColor: MarineColours.hull,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.normal,
    title: 'Marine Tracker — AIS Vessel Monitoring',
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  // === Default settings ===
  final settings = TrackerSettings(
    activeProvider: ApiProvider.demo,
    darkMode: true,
    showVesselLabels: true,
    showVesselTracks: true,
    // UK + North Sea bounding box
    minLat: 49.0,
    maxLat: 61.5,
    minLon: -8.0,
    maxLon: 2.5,
  );

  runApp(MarineTrackerApp(settings: settings));
}

class MarineTrackerApp extends StatelessWidget {
  final TrackerSettings settings;

  const MarineTrackerApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TrackerViewModel(settings: settings),
      child: MaterialApp(
        title: 'Marine Tracker',
        debugShowCheckedModeBanner: false,
        theme: buildMarineTheme(),
        home: const MapScreen(),
      ),
    );
  }
}

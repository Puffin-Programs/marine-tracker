// lib/services/demo_service.dart
//
// Simulates a small fleet of vessels moving around Scottish coastal waters.
// Used as the default provider — no API key required.

import 'dart:async';
import 'dart:math';

import 'package:latlong2/latlong.dart';

import '../models/vessel.dart';
import 'marine_types.dart';

class _SimVessel {
  final Vessel vessel;
  final List<LatLng> waypoints;
  int    currentWaypoint = 0;
  double progress        = 0.0;
  final  double speedKnots;

  _SimVessel({
    required this.vessel,
    required this.waypoints,
    this.speedKnots = 12.0,
  });
}

class DemoService {
  Timer? _timer;
  final List<_SimVessel> _fleet = [];
  final _rng = Random();

  VesselUpdateCallback? onVesselUpdate;
  StatusCallback?       onStatusChange;

  AisConnectionState _state = AisConnectionState.disconnected;
  AisConnectionState get state => _state;

  void start() {
    stop();
    _buildFleet();
    _setState(AisConnectionState.connected);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _fleet.clear();
    _setState(AisConnectionState.disconnected);
  }

  void _setState(AisConnectionState s) {
    _state = s;
    onStatusChange?.call(s);
  }

  void _tick() {
    for (final sv in _fleet) {
      _advanceVessel(sv);
      onVesselUpdate?.call(sv.vessel);
    }
  }

  void _advanceVessel(_SimVessel sv) {
    final wps = sv.waypoints;
    if (wps.length < 2) return;

    final from = wps[sv.currentWaypoint];
    final to   = wps[(sv.currentWaypoint + 1) % wps.length];

    final dlat    = to.latitude  - from.latitude;
    final dlon    = to.longitude - from.longitude;
    final distDeg = sqrt(dlat * dlat + dlon * dlon);
    final distNm  = distDeg * 60;

    final tickHours      = 2.0 / 3600.0;
    final distCoveredNm  = sv.speedKnots * tickHours;
    final delta          = distNm > 0 ? distCoveredNm / distNm : 0.01;

    sv.progress += delta;
    if (sv.progress >= 1.0) {
      sv.progress        = 0.0;
      sv.currentWaypoint = (sv.currentWaypoint + 1) % wps.length;
    }

    final t   = sv.progress;
    final lat = from.latitude  + (to.latitude  - from.latitude)  * t;
    final lon = from.longitude + (to.longitude - from.longitude) * t;
    final cog = _bearing(from, to);
    final sog = sv.speedKnots + (_rng.nextDouble() - 0.5) * 0.5;

    sv.vessel.applyPositionReport(
      latitude:         lat,
      longitude:        lon,
      cog:              cog,
      sog:              sog,
      heading:          cog,
      navigationStatus: NavigationStatus.underWayUsingEngine,
    );
  }

  double _bearing(LatLng from, LatLng to) {
    final lat1 = from.latitude  * pi / 180;
    final lat2 = to.latitude    * pi / 180;
    final dlon = (to.longitude - from.longitude) * pi / 180;
    final y    = sin(dlon) * cos(lat2);
    final x    = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dlon);
    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  void _buildFleet() {
    _fleet.addAll([
      _SimVessel(
        vessel: Vessel(mmsi: 232000001)
          ..applyStaticData(name: 'CALEDONIAN STAR', callSign: 'MGXF', shipType: 61, destination: 'LEITH'),
        speedKnots: 14.0,
        waypoints: [
          LatLng(56.00, -3.18), LatLng(56.05, -3.00),
          LatLng(56.08, -2.70), LatLng(56.10, -2.40),
          LatLng(56.05, -2.60), LatLng(56.02, -2.90),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000002)
          ..applyStaticData(name: 'NORDIC CARRIER', callSign: 'MHKP2', shipType: 70, destination: 'ABERDEEN', draught: 7.2),
        speedKnots: 11.0,
        waypoints: [
          LatLng(57.14, -2.07), LatLng(57.40, -1.50),
          LatLng(57.70, -0.80), LatLng(58.00,  0.20),
          LatLng(57.60, -0.50), LatLng(57.20, -1.80),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000003)
          ..applyStaticData(name: 'SKYE PRINCESS', callSign: 'MJLQ', shipType: 61, destination: 'ULLAPOOL'),
        speedKnots: 16.0,
        waypoints: [
          LatLng(57.89, -5.16), LatLng(57.80, -5.60),
          LatLng(57.70, -6.00), LatLng(57.70, -6.50),
          LatLng(57.78, -6.20), LatLng(57.85, -5.40),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000004)
          ..applyStaticData(name: 'FORTH EXPLORER', callSign: 'MHPQ1', shipType: 80, destination: 'GRANGEMOUTH', draught: 9.5, length: 183.0, beam: 28.0),
        speedKnots: 8.0,
        waypoints: [
          LatLng(56.02, -3.72), LatLng(55.99, -3.50),
          LatLng(55.98, -3.20), LatLng(55.97, -3.00),
          LatLng(55.98, -3.30), LatLng(56.00, -3.55),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000005)
          ..applyStaticData(name: 'PETERHEAD LASS', callSign: 'MH4321', shipType: 30),
        speedKnots: 6.5,
        waypoints: [
          LatLng(57.50, -1.80), LatLng(57.55, -1.40),
          LatLng(57.60, -0.90), LatLng(57.58, -1.20),
          LatLng(57.52, -1.60),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 244000001)
          ..applyStaticData(name: 'ROTTERDAM DIRECT', callSign: 'PDKG3', shipType: 71, destination: 'ROTTERDAM', draught: 11.2, length: 225.0, beam: 32.0),
        speedKnots: 13.0,
        waypoints: [
          LatLng(56.50, -2.80), LatLng(56.00, -1.50),
          LatLng(55.50,  0.00), LatLng(55.00,  1.50),
          LatLng(55.30,  0.80), LatLng(55.90, -0.80),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000006)
          ..applyStaticData(name: 'ABERDEEN SUPPLY', callSign: 'MGRS5', shipType: 55, destination: 'FORTIES ALPHA'),
        speedKnots: 10.0,
        waypoints: [
          LatLng(57.14, -2.07), LatLng(57.40, -1.20),
          LatLng(57.70, -0.30), LatLng(57.60, -0.10),
          LatLng(57.30, -0.80), LatLng(57.10, -1.60),
        ],
      ),
      _SimVessel(
        vessel: Vessel(mmsi: 232000007)
          ..applyStaticData(name: 'FORTH SENTINEL', callSign: 'MHRQ9', shipType: 52)
          ..applyPositionReport(latitude: 56.06, longitude: -3.55, sog: 0.0, cog: 0.0, navigationStatus: NavigationStatus.atAnchor),
        speedKnots: 0.0,
        waypoints: [LatLng(56.06, -3.55), LatLng(56.06, -3.55)],
      ),
    ]);
  }
}

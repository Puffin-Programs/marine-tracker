// lib/viewmodels/tracker_viewmodel.dart
//
// Central state manager. Owns the vessel registry, orchestrates which API
// service is active, and exposes observable state to the UI via ChangeNotifier.

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/vessel.dart';
import '../models/api_provider.dart';
import '../services/marine_types.dart';
import '../services/aisstream_service.dart';
import '../services/aishub_service.dart';
import '../services/demo_service.dart';

class TrackerViewModel extends ChangeNotifier {
  final TrackerSettings settings;

  final Map<int, Vessel> _vessels = {};
  List<Vessel> get vessels => _vessels.values.toList();

  final AisStreamService _aisStream = AisStreamService();
  final AisHubService    _aisHub    = AisHubService();
  final DemoService      _demo      = DemoService();

  AisConnectionState _connectionState = AisConnectionState.disconnected;
  AisConnectionState get connectionState => _connectionState;

  String? _lastError;
  String? get lastError => _lastError;

  int _messageCount = 0;
  int get messageCount => _messageCount;

  Vessel? _selectedVessel;
  Vessel? get selectedVessel => _selectedVessel;

  int get vesselCount  => _vessels.length;
  int get movingCount  => _vessels.values.where((v) => v.isMoving).length;
  int get anchoredCount =>
      _vessels.values.where((v) => v.navigationStatus == NavigationStatus.atAnchor).length;

  TrackerViewModel({required this.settings}) {
    _wireCallbacks();
    startActiveProvider();
  }

  void _wireCallbacks() {
    _aisStream.onVesselUpdate  = _mergeVessel;
    _aisStream.onError         = _onError;
    _aisStream.onStatusChange  = _onStatus;

    _aisHub.onVesselUpdate     = _mergeVessel;
    _aisHub.onError            = _onError;
    _aisHub.onStatusChange     = _onStatus;

    _demo.onVesselUpdate       = _mergeVessel;
    _demo.onStatusChange       = _onStatus;
  }

  Future<void> startActiveProvider() async {
    await _stopAll();
    _vessels.clear();
    _messageCount = 0;
    _lastError    = null;

    switch (settings.activeProvider) {
      case ApiProvider.aisStream:
        if (settings.activeApiKey.isEmpty) {
          _onError('No AISStream API key configured. '
              'Register at https://aisstream.io/authenticate');
          return;
        }
        await _aisStream.connect(
          apiKey:      settings.activeApiKey,
          boundingBox: settings.boundingBox,
        );
        break;

      case ApiProvider.aisHub:
        if (settings.activeApiKey.isEmpty) {
          _onError('No AISHub username configured.');
          return;
        }
        await _aisHub.start(
          username:        settings.activeApiKey,
          boundingBox:     settings.boundingBox,
          intervalSeconds: ApiProvider.aisHub.pollIntervalSeconds,
        );
        break;

      case ApiProvider.marinePlan:
      case ApiProvider.myShipTracking:
        _onError('${settings.activeProvider.displayName} integration: '
            'configure your API key and implement the REST adapter '
            'following the AISHub service pattern.');
        break;

      case ApiProvider.demo:
        _demo.start();
        break;
    }

    notifyListeners();
  }

  Future<void> _stopAll() async {
    await _aisStream.disconnect();
    _aisHub.stop();
    _demo.stop();
  }

  Future<void> switchProvider(ApiProvider provider) async {
    settings.activeProvider = provider;
    await startActiveProvider();
  }

  void _mergeVessel(Vessel incoming) {
    final existing = _vessels[incoming.mmsi];
    if (existing == null) {
      _vessels[incoming.mmsi] = incoming;
    } else {
      if (incoming.latitude != null) {
        existing.applyPositionReport(
          latitude:         incoming.latitude,
          longitude:        incoming.longitude,
          cog:              incoming.cog,
          sog:              incoming.sog,
          heading:          incoming.heading,
          rateOfTurn:       incoming.rateOfTurn,
          navigationStatus: incoming.navigationStatus != NavigationStatus.undefined
              ? incoming.navigationStatus
              : null,
        );
      }
      if (incoming.name != null) {
        existing.applyStaticData(
          name:        incoming.name,
          callSign:    incoming.callSign,
          imo:         incoming.imo,
          shipType:    incoming.shipType,
          length:      incoming.length,
          beam:        incoming.beam,
          draught:     incoming.draught,
          destination: incoming.destination,
          eta:         incoming.eta,
        );
      }
    }

    _messageCount++;
    if (_messageCount % 500 == 0) _purgeStale();
    if (_selectedVessel?.mmsi == incoming.mmsi) {
      _selectedVessel = _vessels[incoming.mmsi];
    }
    notifyListeners();
  }

  void _purgeStale() {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(minutes: 10));
    _vessels.removeWhere((_, v) => v.lastSeen.isBefore(cutoff));
  }

  void selectVessel(int mmsi) {
    _selectedVessel = _vessels[mmsi];
    notifyListeners();
  }

  void clearSelection() {
    _selectedVessel = null;
    notifyListeners();
  }

  List<Vessel> get filteredVessels {
    return _vessels.values.where((v) {
      if (v.position == null) return false;
      if (!settings.showStationary && !v.isMoving) return false;
      return true;
    }).toList();
  }

  void _onError(String msg) {
    _lastError       = msg;
    _connectionState = AisConnectionState.error;
    notifyListeners();
  }

  void _onStatus(AisConnectionState state) {
    _connectionState = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopAll();
    super.dispose();
  }
}

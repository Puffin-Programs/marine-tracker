// lib/services/aishub_service.dart
//
// Polls the AISHub REST API for vessel positions within a bounding box.
//
// Free tier: ~1 request/minute for registered users.
// Registration: https://www.aishub.net/join-us
// API docs:     https://www.aishub.net/api

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/vessel.dart';
import 'marine_types.dart';

class AisHubService {
  static const _baseUrl = 'https://data.aishub.net/ws.php';

  Timer? _pollTimer;
  String _username = '';
  List<List<double>> _boundingBox = [];

  VesselUpdateCallback? onVesselUpdate;
  ErrorCallback?        onError;
  StatusCallback?       onStatusChange;

  AisConnectionState _state = AisConnectionState.disconnected;
  AisConnectionState get state => _state;

  int _pollCount = 0;
  int get pollCount => _pollCount;

  // -------------------------------------------------------------------------
  // Start / stop
  // -------------------------------------------------------------------------

  Future<void> start({
    required String username,
    required List<List<double>> boundingBox,
    int intervalSeconds = 60,
  }) async {
    _username    = username;
    _boundingBox = boundingBox;
    stop();

    _setState(AisConnectionState.connecting);
    await _poll();

    _pollTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) => _poll(),
    );
  }

  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _setState(AisConnectionState.disconnected);
  }

  void _setState(AisConnectionState s) {
    _state = s;
    onStatusChange?.call(s);
  }

  // -------------------------------------------------------------------------
  // Poll
  // -------------------------------------------------------------------------

  Future<void> _poll() async {
    if (_username.isEmpty) return;

    final uri = Uri.parse(_baseUrl).replace(queryParameters: {
      'username': _username,
      'format':   '1',
      'output':   'extended',
      'compress': '0',
      'latmin':   _boundingBox[0][0].toString(),
      'latmax':   _boundingBox[1][0].toString(),
      'lonmin':   _boundingBox[0][1].toString(),
      'lonmax':   _boundingBox[1][1].toString(),
    });

    try {
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        _setState(AisConnectionState.error);
        onError?.call('AISHub HTTP ${response.statusCode}');
        return;
      }

      _pollCount++;
      _setState(AisConnectionState.connected);
      _parseResponse(response.body);
    } catch (e) {
      _setState(AisConnectionState.error);
      onError?.call('AISHub poll error: $e');
    }
  }

  void _parseResponse(String body) {
    try {
      final outer = jsonDecode(body);
      if (outer is! List || outer.length < 2) return;
      for (int i = 1; i < outer.length; i++) {
        final block = outer[i];
        if (block is! List) continue;
        for (final raw in block) {
          if (raw is! Map<String, dynamic>) continue;
          _processVessel(raw);
        }
      }
    } catch (e) {
      onError?.call('AISHub parse error: $e');
    }
  }

  void _processVessel(Map<String, dynamic> d) {
    final mmsi = _parseInt(d['MMSI']);
    if (mmsi == null) return;

    final vessel = Vessel(mmsi: mmsi);
    final dimA   = _parseDouble(d['A']);
    final dimB   = _parseDouble(d['B']);
    final dimC   = _parseDouble(d['C']);
    final dimD   = _parseDouble(d['D']);

    vessel.applyPositionReport(
      latitude:         _parseDouble(d['LATITUDE']),
      longitude:        _parseDouble(d['LONGITUDE']),
      cog:              _parseDouble(d['COG']),
      sog:              _parseDouble(d['SOG']),
      heading:          _parseDouble(d['HEADING']),
      rateOfTurn:       _parseDouble(d['ROT']),
      navigationStatus: navigationStatusFromInt(_parseInt(d['NAVSTAT'])),
    );

    vessel.applyStaticData(
      name:        d['NAME']     as String?,
      callSign:    d['CALLSIGN'] as String?,
      imo:         d['IMO']?.toString(),
      shipType:    _parseInt(d['TYPE']),
      length:      (dimA != null && dimB != null) ? dimA + dimB : null,
      beam:        (dimC != null && dimD != null) ? dimC + dimD : null,
      draught:     _parseDouble(d['DRAUGHT']),
      destination: d['DEST'] as String?,
      eta:         d['ETA']  as String?,
    );

    onVesselUpdate?.call(vessel);
  }

  double? _parseDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int)    return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  int? _parseInt(dynamic v) {
    if (v == null) return null;
    if (v is int)    return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }
}

// lib/services/aisstream_service.dart
//
// AISStream WebSocket client using dart:io WebSocket.
//
// IMPORTANT: AISStream sends JSON as BINARY WebSocket frames compressed
// with zlib (deflate). Messages arrive as Uint8List, not String.
// Must decompress with dart:io ZLibDecoder before JSON parsing.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/vessel.dart';
import 'marine_types.dart';

export 'marine_types.dart'
    show AisConnectionState, VesselUpdateCallback, ErrorCallback, StatusCallback;

class AisStreamService {
  static const _wsUrl = 'wss://stream.aisstream.io/v0/stream';

  WebSocket? _socket;
  StreamSubscription? _subscription;

  String _apiKey = '';
  List<List<double>> _boundingBox = [];

  VesselUpdateCallback? onVesselUpdate;
  ErrorCallback?        onError;
  StatusCallback?       onStatusChange;

  AisConnectionState _state = AisConnectionState.disconnected;
  AisConnectionState get state => _state;

  int _messagesReceived = 0;
  int get messagesReceived => _messagesReceived;

  // ── Zlib decoder — reused across messages for efficiency ──────────────────
  final _zlib = ZLibDecoder();

  // ── Debug counters ────────────────────────────────────────────────────────
  int _dbgTotal    = 0;
  int _dbgAccepted = 0;
  int _dbgDropped  = 0;

  // -------------------------------------------------------------------------
  // Connect
  // -------------------------------------------------------------------------

  Future<void> connect({
    required String apiKey,
    required List<List<double>> boundingBox,
    List<String>? mmsiFilter,
    List<String>? messageTypeFilter,
  }) async {
    _apiKey      = apiKey.trim();
    _boundingBox = boundingBox;

    await disconnect();
    _setState(AisConnectionState.connecting);

    try {
      _log('Connecting to $_wsUrl');
      _socket = await WebSocket.connect(_wsUrl).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException(
            'Connection timed out — check network entitlements'),
      );
      _log('Connected — sending subscription');

      final sub = <String, dynamic>{
        'APIKey': _apiKey,
        'BoundingBoxes': [
          [
            [boundingBox[0][0], boundingBox[0][1]],
            [boundingBox[1][0], boundingBox[1][1]],
          ]
        ],
        'FilterMessageTypes': messageTypeFilter ?? [
          'PositionReport',
          'ShipStaticData',
          'ExtendedClassBPositionReport',
          'StandardClassBPositionReport',
        ],
        if (mmsiFilter != null && mmsiFilter.isNotEmpty)
          'FiltersShipMMSI': mmsiFilter,
      };

      _socket!.add(jsonEncode(sub));
      _messagesReceived = 0;
      _dbgTotal = _dbgAccepted = _dbgDropped = 0;
      _setState(AisConnectionState.connected);

      _subscription = _socket!.listen(
        _handleMessage,
        onError: (e) {
          _log('Stream error: $e');
          _setState(AisConnectionState.error);
          onError?.call('Stream error: $e');
        },
        onDone: () {
          final code   = _socket?.closeCode;
          final reason = _socket?.closeReason ?? '';
          _log('Closed — code=$code reason=$reason '
               'total=$_dbgTotal accepted=$_dbgAccepted dropped=$_dbgDropped');
          if (code != null && code != 1000) {
            onError?.call('Connection closed (code $code) $reason'.trim());
          }
          _setState(AisConnectionState.disconnected);
        },
        cancelOnError: false,
      );

    } on WebSocketException catch (e) {
      _setState(AisConnectionState.error);
      onError?.call('WebSocket rejected: ${e.message}');
    } on TimeoutException catch (e) {
      _setState(AisConnectionState.error);
      onError?.call(e.message ?? 'Connection timed out');
    } on SocketException catch (e) {
      _setState(AisConnectionState.error);
      onError?.call('Network blocked: ${e.message}');
    } catch (e) {
      _setState(AisConnectionState.error);
      onError?.call('Connection failed: $e');
    }
  }

  // -------------------------------------------------------------------------
  // Disconnect
  // -------------------------------------------------------------------------

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    await _socket?.close();
    _socket = null;
    _setState(AisConnectionState.disconnected);
  }

  void _setState(AisConnectionState s) {
    _state = s;
    onStatusChange?.call(s);
  }

  // -------------------------------------------------------------------------
  // Message handling — binary frames decompressed with zlib
  // -------------------------------------------------------------------------

  void _handleMessage(dynamic raw) {
    _messagesReceived++;
    _dbgTotal++;

    String jsonStr;

    if (raw is String) {
      // Plain text frame (shouldn't happen normally but handle it)
      jsonStr = raw;
    } else if (raw is Uint8List || raw is List<int>) {
      // Binary frame — AISStream compresses with zlib deflate
      try {
        final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw as List<int>);
        final decompressed = _zlib.convert(bytes);
        jsonStr = utf8.decode(decompressed);
      } catch (_) {
        // zlib failed — try treating as raw UTF-8 (uncompressed binary frame)
        try {
          final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw as List<int>);
          jsonStr = utf8.decode(bytes);
        } catch (e) {
          _log('Could not decode binary frame: $e');
          _dbgDropped++;
          return;
        }
      }
    } else {
      _log('Unknown frame type: ${raw.runtimeType}');
      _dbgDropped++;
      return;
    }

    // Log first 3 decoded messages
    if (_dbgTotal <= 3) {
      _log('DECODED #$_dbgTotal: ${jsonStr.length > 300 ? jsonStr.substring(0, 300) : jsonStr}');
    }
    if (_dbgTotal == 20) {
      _log('Stats@20: accepted=$_dbgAccepted dropped=$_dbgDropped');
    }

    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;

      // Server error
      if (json.containsKey('error')) {
        final msg = json['error'] as String? ?? 'unknown';
        _log('SERVER ERROR: $msg');
        _setState(AisConnectionState.error);
        onError?.call('AISStream: $msg');
        return;
      }

      final messageType = json['MessageType'] as String?;
      final metadata    = (json['MetaData'] ?? json['Metadata'])
                          as Map<String, dynamic>?;
      final message     = json['Message'] as Map<String, dynamic>?;

      if (messageType == null || metadata == null || message == null) {
        _dbgDropped++;
        return;
      }

      final mmsi = _parseInt(metadata['MMSI']);
      if (mmsi == null) {
        _dbgDropped++;
        return;
      }

      final vessel = Vessel(
        mmsi: mmsi,
        name: metadata['ShipName'] as String?,
      );

      bool applied = false;
      switch (messageType) {
        case 'PositionReport':
          applied = _applyPositionReport(vessel, message['PositionReport']);
          break;
        case 'ExtendedClassBPositionReport':
          applied = _applyPositionReport(
              vessel, message['ExtendedClassBPositionReport']);
          break;
        case 'StandardClassBPositionReport':
          applied = _applyPositionReport(
              vessel, message['StandardClassBPositionReport']);
          break;
        case 'ShipStaticData':
          _applyShipStaticData(vessel, message['ShipStaticData']);
          applied = true;
          break;
        default:
          _dbgDropped++;
          return;
      }

      if (applied) {
        _dbgAccepted++;
        onVesselUpdate?.call(vessel);
      } else {
        _dbgDropped++;
      }

    } catch (e) {
      _log('Parse error: $e');
      _dbgDropped++;
    }
  }

  // -------------------------------------------------------------------------
  // Position report
  // -------------------------------------------------------------------------

  bool _applyPositionReport(Vessel vessel, dynamic data) {
    if (data == null) return false;
    final d   = data as Map<String, dynamic>;
    final lat = _parseDouble(d['Latitude']);
    final lon = _parseDouble(d['Longitude']);
    if (lat == null || lon == null) return false;

    vessel.applyPositionReport(
      latitude:         lat,
      longitude:        lon,
      cog:              _parseDouble(d['Cog']),
      sog:              _parseDouble(d['Sog']),
      heading:          _parseDouble(d['TrueHeading']),
      rateOfTurn:       _parseDouble(d['RateOfTurn']),
      navigationStatus: navigationStatusFromInt(_parseInt(d['NavigationalStatus'])),
    );
    return vessel.position != null;
  }

  // -------------------------------------------------------------------------
  // Ship static data
  // -------------------------------------------------------------------------

  void _applyShipStaticData(Vessel vessel, dynamic data) {
    if (data == null) return;
    final d = data as Map<String, dynamic>;

    double? length, beam;
    final dim = d['Dimension'] as Map<String, dynamic>?;
    if (dim != null) {
      final a  = _parseDouble(dim['A']);
      final b  = _parseDouble(dim['B']);
      final c  = _parseDouble(dim['C']);
      final dd = _parseDouble(dim['D']);
      if (a != null && b != null && (a + b) > 0) length = a + b;
      if (c != null && dd != null && (c + dd) > 0) beam   = c + dd;
    }

    String? etaStr;
    final eta = d['Eta'] as Map<String, dynamic>?;
    if (eta != null) {
      final mo = _parseInt(eta['Month'])  ?? 0;
      final dy = _parseInt(eta['Day'])    ?? 0;
      final hr = _parseInt(eta['Hour'])   ?? 0;
      final mn = _parseInt(eta['Minute']) ?? 0;
      if (mo > 0 || dy > 0) {
        etaStr = '${mo.toString().padLeft(2,'0')}-'
                 '${dy.toString().padLeft(2,'0')} '
                 '${hr.toString().padLeft(2,'0')}:'
                 '${mn.toString().padLeft(2,'0')}';
      }
    }

    vessel.applyStaticData(
      name:        d['Name']     as String?,
      callSign:    d['CallSign'] as String?,
      imo:         _parseInt(d['ImoNumber'])?.toString(),
      shipType:    _parseInt(d['Type']),
      length:      length,
      beam:        beam,
      draught:     _parseDouble(d['MaximumStaticDraught']),
      destination: d['Destination'] as String?,
      eta:         etaStr,
    );
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  void _log(String msg) => print('[AIS] $msg'); // ignore: avoid_print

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

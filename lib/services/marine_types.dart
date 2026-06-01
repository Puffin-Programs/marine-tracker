// lib/services/marine_types.dart
//
// Shared type definitions used across all AIS services.
// Centralised here to avoid import conflicts with Flutter's own
// ConnectionState (from dart:async / flutter/widgets.dart).

import '../models/vessel.dart';

// ============================================================================
// AIS service connection state
// Named AisConnectionState to avoid clashing with Flutter's ConnectionState.
// ============================================================================

enum AisConnectionState {
  disconnected,
  connecting,
  connected,
  error,
}

// ============================================================================
// Shared callback typedefs
// ============================================================================

typedef VesselUpdateCallback = void Function(Vessel vessel);
typedef ErrorCallback        = void Function(String message);
typedef StatusCallback       = void Function(AisConnectionState state);

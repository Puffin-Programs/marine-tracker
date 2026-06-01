// lib/theme/theme.dart
//
// Nautical-inspired dark theme.
// Palette draws from maritime chart conventions:
//   • Deep navy hull tones for backgrounds
//   • Cyan/teal for primary UI elements (echoes radar sweeps)
//   • Amber for warnings, red for alerts
//   • Vessel type colours matching MarineTraffic conventions

import 'package:flutter/material.dart';

// ============================================================================
// Colour constants
// ============================================================================

class MarineColours {
  MarineColours._();

  // Backgrounds
  static const Color hull = Color(0xFF0A1628);      // Very deep navy
  static const Color deck = Color(0xFF0F1F3D);      // Dark navy
  static const Color bridge = Color(0xFF132548);    // Mid navy (panels)
  static const Color superstructure = Color(0xFF1A2F55); // Lighter navy

  // Accents
  static const Color radar = Color(0xFF00D4FF);     // Cyan — primary
  static const Color sonar = Color(0xFF00FFC8);     // Teal — secondary
  static const Color beacon = Color(0xFF7CB9E8);    // Light blue — label
  static const Color signal = Color(0xFFFFE566);    // Amber — warning
  static const Color flare = Color(0xFFFF6B6B);     // Red — alert/danger
  static const Color rope = Color(0xFFB0BEC5);      // Grey — disabled/muted

  // Vessel type colours (inspired by MarineTraffic)
  static const Color cargo = Color(0xFF4CAF50);        // Green
  static const Color tanker = Color(0xFFFF5722);       // Deep orange
  static const Color passenger = Color(0xFF2196F3);    // Blue
  static const Color highSpeed = Color(0xFFE91E63);    // Pink
  static const Color tug = Color(0xFF9C27B0);          // Purple
  static const Color fishing = Color(0xFFFF9800);      // Orange
  static const Color sailing = Color(0xFF00BCD4);      // Light blue
  static const Color pleasure = Color(0xFF8BC34A);     // Light green
  static const Color military = Color(0xFFCDDC39);     // Yellow-green
  static const Color sar = Color(0xFFF44336);          // Red
  static const Color unknown = Color(0xFF9E9E9E);      // Grey

  // Map
  static const Color seaDepth = Color(0xFF0A1628);
  static const Color vesselTrack = Color(0x5500D4FF);  // 33% opacity radar
}

// ============================================================================
// ThemeData
// ============================================================================

ThemeData buildMarineTheme() {
  const scheme = ColorScheme.dark(
    primary: MarineColours.radar,
    secondary: MarineColours.sonar,
    surface: MarineColours.deck,
    error: MarineColours.flare,
    onPrimary: MarineColours.hull,
    onSecondary: MarineColours.hull,
    onSurface: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: MarineColours.hull,
    fontFamily: 'monospace',

    appBarTheme: const AppBarTheme(
      backgroundColor: MarineColours.deck,
      foregroundColor: MarineColours.radar,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: MarineColours.radar,
        fontSize: 14,
        fontWeight: FontWeight.bold,
        letterSpacing: 2,
        fontFamily: 'monospace',
      ),
    ),

    cardTheme: CardThemeData(
      color: MarineColours.bridge,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(
          color: MarineColours.radar.withOpacity(0.2),
          width: 1,
        ),
      ),
    ),

    dividerTheme: DividerThemeData(
      color: MarineColours.radar.withOpacity(0.15),
      thickness: 1,
    ),

    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        color: MarineColours.radar,
        fontSize: 14,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
      bodyMedium: TextStyle(
        color: Colors.white70,
        fontSize: 11,
        fontFamily: 'monospace',
      ),
      bodySmall: TextStyle(
        color: MarineColours.beacon,
        fontSize: 10,
        fontFamily: 'monospace',
      ),
      labelSmall: TextStyle(
        color: MarineColours.rope,
        fontSize: 9,
        letterSpacing: 0.5,
      ),
    ),

    iconTheme: const IconThemeData(
      color: MarineColours.radar,
      size: 16,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MarineColours.hull,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(
            color: MarineColours.radar.withOpacity(0.3), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide:
            const BorderSide(color: MarineColours.radar, width: 1.5),
      ),
      labelStyle:
          const TextStyle(color: MarineColours.beacon, fontSize: 11),
      hintStyle: TextStyle(
          color: MarineColours.rope.withOpacity(0.5), fontSize: 11),
    ),
  );
}

// ============================================================================
// Vessel-type colour helper
// ============================================================================

Color vesselColour(VesselCategoryPlaceholder cat) {
  // Note: VesselCategory imported in callers to avoid circular imports.
  // This function is for convenience in widget files.
  switch (cat.index) {
    case 0: return MarineColours.cargo;
    case 1: return MarineColours.tanker;
    case 2: return MarineColours.passenger;
    case 3: return MarineColours.highSpeed;
    case 4: return MarineColours.tug;
    case 5: return MarineColours.fishing;
    case 6: return MarineColours.sailing;
    case 7: return MarineColours.pleasure;
    case 8: return MarineColours.military;
    case 9: return MarineColours.sar;
    default: return MarineColours.unknown;
  }
}

// Placeholder — avoids importing vessel.dart into theme.dart.
// Actual callers use VesselCategory directly.
abstract class VesselCategoryPlaceholder { int get index; }

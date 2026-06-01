// lib/models/vessel.dart
//
// Core domain model for a tracked marine vessel.
// Populated from AISStream PositionReport + ShipStaticData messages,
// or equivalent REST payloads from AISHub / MarinePlan / MyShipTracking.

import 'package:latlong2/latlong.dart';

// ============================================================================
// Vessel type classification (MMSI-derived + AIS Type field)
// ============================================================================

enum VesselCategory {
  cargo,
  tanker,
  passenger,
  highSpeedCraft,
  tug,
  fishing,
  sailing,
  pleasure,
  military,
  searchAndRescue,
  other,
  unknown,
}

// ============================================================================
// Navigation status (AIS field 0-15)
// ============================================================================

enum NavigationStatus {
  underWayUsingEngine,
  atAnchor,
  notUnderCommand,
  restrictedManoeuvrability,
  constrainedByDraught,
  moored,
  aground,
  engagedInFishing,
  underWaySailing,
  reserved9,
  reserved10,
  reserved11,
  reserved12,
  reserved13,
  aisSearchAndRescue,
  undefined,
}

extension NavigationStatusX on NavigationStatus {
  String get label {
    switch (this) {
      case NavigationStatus.underWayUsingEngine:
        return 'Under way';
      case NavigationStatus.atAnchor:
        return 'At anchor';
      case NavigationStatus.notUnderCommand:
        return 'Not under command';
      case NavigationStatus.restrictedManoeuvrability:
        return 'Restricted manoeuvrability';
      case NavigationStatus.constrainedByDraught:
        return 'Constrained by draught';
      case NavigationStatus.moored:
        return 'Moored';
      case NavigationStatus.aground:
        return 'Aground';
      case NavigationStatus.engagedInFishing:
        return 'Fishing';
      case NavigationStatus.underWaySailing:
        return 'Under way (sailing)';
      case NavigationStatus.aisSearchAndRescue:
        return 'SAR';
      default:
        return 'Undefined';
    }
  }

  bool get isMoving =>
      this == NavigationStatus.underWayUsingEngine ||
      this == NavigationStatus.underWaySailing ||
      this == NavigationStatus.aisSearchAndRescue ||
      this == NavigationStatus.restrictedManoeuvrability;
}

NavigationStatus navigationStatusFromInt(int? value) {
  if (value == null || value < 0 || value > 15) {
    return NavigationStatus.undefined;
  }
  return NavigationStatus.values[value];
}

// ============================================================================
// Vessel
// ============================================================================

class Vessel {
  // --- Identity ---
  final int mmsi;
  String? name;
  String? callSign;
  String? imo;
  String? flag; // ISO 3166-1 alpha-2 country code (derived from MMSI)

  // --- Position (updated on every PositionReport) ---
  double? latitude;
  double? longitude;
  double? cog;     // Course over ground, degrees
  double? sog;     // Speed over ground, knots
  double? heading; // True heading, degrees (511 = not available)
  double? rateOfTurn;

  // --- Voyage data (from ShipStaticData / StaticDataReport) ---
  String? destination;
  String? eta;
  double? draught; // metres

  // --- Static type info ---
  int? shipType; // AIS numeric ship type
  VesselCategory? category;

  // --- Dimensions (metres) ---
  double? length;
  double? beam;

  // --- Status ---
  NavigationStatus navigationStatus;
  DateTime lastSeen;

  // --- Track history (list of past positions for trail rendering) ---
  final List<LatLng> track;

  Vessel({
    required this.mmsi,
    this.name,
    this.callSign,
    this.imo,
    this.flag,
    this.latitude,
    this.longitude,
    this.cog,
    this.sog,
    this.heading,
    this.rateOfTurn,
    this.destination,
    this.eta,
    this.draught,
    this.shipType,
    this.category,
    this.length,
    this.beam,
    this.navigationStatus = NavigationStatus.undefined,
    DateTime? lastSeen,
    List<LatLng>? track,
  })  : lastSeen = lastSeen ?? DateTime.now().toUtc(),
        track = track ?? [];

  LatLng? get position =>
      latitude != null && longitude != null ? LatLng(latitude!, longitude!) : null;

  bool get isMoving => navigationStatus.isMoving && (sog ?? 0) > 0.5;

  /// Effective heading: use heading if valid, otherwise COG.
  double get displayHeading {
    if (heading != null && heading! < 360) return heading!;
    return cog ?? 0.0;
  }

  String get displayName => name?.isNotEmpty == true ? name! : 'MMSI $mmsi';

  String get speedLabel {
    if (sog == null) return '—';
    return '${sog!.toStringAsFixed(1)} kn';
  }

  String get cogLabel {
    if (cog == null) return '—';
    return '${cog!.toStringAsFixed(0)}°';
  }

  String get headingLabel {
    if (heading == null || heading! >= 511) return '—';
    return '${heading!.toStringAsFixed(0)}°';
  }

  /// Merge a position update into this vessel record.
  void applyPositionReport({
    double? latitude,
    double? longitude,
    double? cog,
    double? sog,
    double? heading,
    double? rateOfTurn,
    NavigationStatus? navigationStatus,
    int maxTrackPoints = 120,
  }) {
    if (latitude != null && longitude != null &&
        latitude.abs() <= 90 && longitude.abs() <= 180) {
      // Append previous position to track before overwriting
      if (this.latitude != null && this.longitude != null) {
        track.add(LatLng(this.latitude!, this.longitude!));
        if (track.length > maxTrackPoints) track.removeAt(0);
      }
      this.latitude = latitude;
      this.longitude = longitude;
    }
    if (cog != null && cog < 360) this.cog = cog;
    if (sog != null) this.sog = sog;
    if (heading != null) this.heading = heading;
    if (rateOfTurn != null) this.rateOfTurn = rateOfTurn;
    if (navigationStatus != null) this.navigationStatus = navigationStatus;
    lastSeen = DateTime.now().toUtc();
  }

  /// Merge static data (ship name, call sign, type, dimensions, voyage).
  void applyStaticData({
    String? name,
    String? callSign,
    String? imo,
    int? shipType,
    double? length,
    double? beam,
    double? draught,
    String? destination,
    String? eta,
  }) {
    if (name != null && name.isNotEmpty) this.name = name.trim();
    if (callSign != null && callSign.isNotEmpty) this.callSign = callSign.trim();
    if (imo != null && imo.isNotEmpty) this.imo = imo;
    if (shipType != null) {
      this.shipType = shipType;
      this.category = categoryFromShipType(shipType);
    }
    if (length != null && length > 0) this.length = length;
    if (beam != null && beam > 0) this.beam = beam;
    if (draught != null && draught > 0) this.draught = draught;
    if (destination != null && destination.isNotEmpty) {
      this.destination = destination.trim();
    }
    if (eta != null && eta.isNotEmpty) this.eta = eta;
    // Flag derived from MMSI MID (first 3 digits)
    flag ??= flagFromMmsi(mmsi);
    lastSeen = DateTime.now().toUtc();
  }
}

// ============================================================================
// Helper: AIS ship type → VesselCategory
// ============================================================================

VesselCategory categoryFromShipType(int type) {
  if (type >= 20 && type <= 28) return VesselCategory.tug; // WIG / tugs overlap
  if (type == 30) return VesselCategory.fishing;
  if (type == 36 || type == 37) return VesselCategory.sailing;
  if (type >= 40 && type <= 49) return VesselCategory.highSpeedCraft;
  if (type >= 50 && type <= 59) return VesselCategory.other; // pilot/SAR/tender
  if (type >= 60 && type <= 69) return VesselCategory.passenger;
  if (type >= 70 && type <= 79) return VesselCategory.cargo;
  if (type >= 80 && type <= 89) return VesselCategory.tanker;
  if (type >= 35 && type <= 35) return VesselCategory.military;
  return VesselCategory.unknown;
}

// ============================================================================
// Helper: MMSI → ISO flag (MID table — selected entries)
// ============================================================================

const _midToFlag = <int, String>{
  201: 'al', 202: 'ad', 203: 'at', 204: 'pt', 205: 'be',
  206: 'by', 207: 'bg', 208: 'va', 209: 'cy', 210: 'cy',
  211: 'de', 212: 'cy', 213: 'ge', 214: 'md', 215: 'mt',
  216: 'am', 218: 'de', 219: 'dk', 220: 'dk', 224: 'es',
  225: 'es', 226: 'fr', 227: 'fr', 228: 'fr', 229: 'mt',
  230: 'fi', 231: 'fo', 232: 'gb', 233: 'gb', 234: 'gb',
  235: 'gb', 236: 'gi', 237: 'gr', 238: 'hr', 239: 'gr',
  240: 'gr', 241: 'gr', 242: 'ma', 243: 'hu', 244: 'nl',
  245: 'nl', 246: 'nl', 247: 'it', 248: 'mt', 249: 'mt',
  250: 'ie', 251: 'is', 252: 'li', 253: 'lu', 254: 'mc',
  255: 'pt', 256: 'mt', 257: 'no', 258: 'no', 259: 'no',
  261: 'pl', 262: 'me', 263: 'pt', 264: 'ro', 265: 'se',
  266: 'se', 267: 'sk', 268: 'sm', 269: 'ch', 270: 'cz',
  271: 'tr', 272: 'ua', 273: 'ru', 274: 'mk', 275: 'lv',
  276: 'ee', 277: 'lt', 278: 'si', 279: 'rs',
  303: 'us', 338: 'us', 366: 'us', 367: 'us', 368: 'us',
  369: 'us',
  412: 'cn', 413: 'cn', 414: 'cn',
  432: 'jp', 431: 'jp',
  440: 'kr', 441: 'kr',
  477: 'hk',
  503: 'au',
  525: 'id',
  533: 'my',
  548: 'ph',
  563: 'sg',
  574: 'vn',
  636: 'lr', // Liberia (flag of convenience)
  620: 'ma',
  657: 'sc',
  667: 'sl',
};

String? flagFromMmsi(int mmsi) {
  final mid = mmsi ~/ 1000000;
  return _midToFlag[mid];
}

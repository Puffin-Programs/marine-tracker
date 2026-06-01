// lib/models/api_provider.dart
//
// Describes the supported AIS data sources.
// Each provider has different capabilities, auth styles, and data formats.

// ============================================================================
// ApiProvider enum
// ============================================================================

enum ApiProvider {
  aisStream,
  aisHub,
  marinePlan,
  myShipTracking,
  demo, // Simulated vessels — no key required
}

extension ApiProviderX on ApiProvider {
  String get displayName {
    switch (this) {
      case ApiProvider.aisStream:
        return 'AISStream';
      case ApiProvider.aisHub:
        return 'AISHub';
      case ApiProvider.marinePlan:
        return 'MarinePlan OpenShipData';
      case ApiProvider.myShipTracking:
        return 'MyShipTracking';
      case ApiProvider.demo:
        return 'Demo (simulated)';
    }
  }

  String get baseUrl {
    switch (this) {
      case ApiProvider.aisStream:
        return 'wss://stream.aisstream.io/v0/stream';
      case ApiProvider.aisHub:
        // AISHub provides a JSON REST endpoint and optional UDP feed.
        // Free tier: 1 request / minute for registered users.
        return 'https://data.aishub.net/ws.php';
      case ApiProvider.marinePlan:
        // MarinePlan OpenShipData REST API — free tier available.
        return 'https://api.marineplan.com/v1';
      case ApiProvider.myShipTracking:
        // MyShipTracking REST API — free tier (limited calls/month).
        return 'https://api.myshiptracking.com/v1';
      case ApiProvider.demo:
        return '';
    }
  }

  /// Whether this provider uses a WebSocket (true) or polling REST (false).
  bool get isWebSocket {
    return this == ApiProvider.aisStream;
  }

  /// Typical refresh interval in seconds for REST providers.
  int get pollIntervalSeconds {
    switch (this) {
      case ApiProvider.aisHub:
        return 60; // Free tier: 1 req/min
      case ApiProvider.marinePlan:
        return 30;
      case ApiProvider.myShipTracking:
        return 30;
      default:
        return 10;
    }
  }

  bool get requiresApiKey {
    return this != ApiProvider.demo;
  }

  String get documentationUrl {
    switch (this) {
      case ApiProvider.aisStream:
        return 'https://aisstream.io/documentation';
      case ApiProvider.aisHub:
        return 'https://www.aishub.net/api';
      case ApiProvider.marinePlan:
        return 'https://marineplan.com/openshipdata-online-api-description/';
      case ApiProvider.myShipTracking:
        return 'https://api.myshiptracking.com/';
      case ApiProvider.demo:
        return '';
    }
  }

  String get signUpUrl {
    switch (this) {
      case ApiProvider.aisStream:
        return 'https://aisstream.io/authenticate';
      case ApiProvider.aisHub:
        return 'https://www.aishub.net/join-us';
      case ApiProvider.marinePlan:
        return 'https://marineplan.com/openshipdata-online-api-description/';
      case ApiProvider.myShipTracking:
        return 'https://api.myshiptracking.com/';
      case ApiProvider.demo:
        return '';
    }
  }

  String get keyHint {
    switch (this) {
      case ApiProvider.aisStream:
        return 'Paste your AISStream API key';
      case ApiProvider.aisHub:
        return 'AISHub username (used as key)';
      case ApiProvider.marinePlan:
        return 'MarinePlan API key';
      case ApiProvider.myShipTracking:
        return 'MyShipTracking API key';
      case ApiProvider.demo:
        return 'No key required';
    }
  }

  String get tier {
    switch (this) {
      case ApiProvider.aisStream:
        return 'Free (WebSocket, global coverage, real-time)';
      case ApiProvider.aisHub:
        return 'Free tier (1 req/min, bounding-box REST)';
      case ApiProvider.marinePlan:
        return 'Free tier (REST, limited calls)';
      case ApiProvider.myShipTracking:
        return 'Free tier (REST, limited monthly calls)';
      case ApiProvider.demo:
        return 'No API key — simulated vessels';
    }
  }
}

// ============================================================================
// TrackerSettings — persisted app configuration
// ============================================================================

class TrackerSettings {
  ApiProvider activeProvider;
  Map<ApiProvider, String> apiKeys;

  // Map display
  double mapTileOpacity;
  bool showVesselLabels;
  bool showVesselTracks;
  int maxTrackPoints;

  // Bounding box (for REST + WS providers)
  double minLat;
  double maxLat;
  double minLon;
  double maxLon;

  // Filters
  Set<String> filteredCategories; // empty = show all
  double minSpeedKnots; // 0 = show all incl. stationary
  bool showStationary;

  // UI
  bool alwaysOnTop;
  double windowOpacity;
  bool darkMode;

  TrackerSettings({
    this.activeProvider = ApiProvider.demo,
    Map<ApiProvider, String>? apiKeys,
    this.mapTileOpacity = 1.0,
    this.showVesselLabels = true,
    this.showVesselTracks = true,
    this.maxTrackPoints = 60,
    this.minLat = 49.0,
    this.maxLat = 61.5,
    this.minLon = -8.0,
    this.maxLon = 2.5,
    Set<String>? filteredCategories,
    this.minSpeedKnots = 0.0,
    this.showStationary = true,
    this.alwaysOnTop = false,
    this.windowOpacity = 1.0,
    this.darkMode = true,
  })  : apiKeys = apiKeys ?? {},
        filteredCategories = filteredCategories ?? {};

  String get activeApiKey => apiKeys[activeProvider] ?? '';

  /// UK/North Sea default bounding box for demo purposes.
  List<List<double>> get boundingBox => [
        [minLat, minLon],
        [maxLat, maxLon],
      ];

  TrackerSettings copyWith({
    ApiProvider? activeProvider,
    Map<ApiProvider, String>? apiKeys,
    double? mapTileOpacity,
    bool? showVesselLabels,
    bool? showVesselTracks,
    int? maxTrackPoints,
    double? minLat,
    double? maxLat,
    double? minLon,
    double? maxLon,
    bool? showStationary,
    bool? alwaysOnTop,
    double? windowOpacity,
    bool? darkMode,
  }) {
    return TrackerSettings(
      activeProvider: activeProvider ?? this.activeProvider,
      apiKeys: apiKeys ?? Map.from(this.apiKeys),
      mapTileOpacity: mapTileOpacity ?? this.mapTileOpacity,
      showVesselLabels: showVesselLabels ?? this.showVesselLabels,
      showVesselTracks: showVesselTracks ?? this.showVesselTracks,
      maxTrackPoints: maxTrackPoints ?? this.maxTrackPoints,
      minLat: minLat ?? this.minLat,
      maxLat: maxLat ?? this.maxLat,
      minLon: minLon ?? this.minLon,
      maxLon: maxLon ?? this.maxLon,
      showStationary: showStationary ?? this.showStationary,
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
      windowOpacity: windowOpacity ?? this.windowOpacity,
      darkMode: darkMode ?? this.darkMode,
    );
  }
}

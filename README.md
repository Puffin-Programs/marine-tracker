# Marine Tracker — Flutter Desktop AIS Vessel Monitoring PoC

A proof-of-concept Flutter desktop application that demonstrates real-time
marine vessel tracking using free and freemium AIS data APIs. Inspired by
[MarineTraffic](https://www.marinetraffic.com/) and
[VesselFinder](https://www.vesselfinder.com/), built without purchasing
commercial data subscriptions.

---

## What is AIS?

The **Automatic Identification System (AIS)** is a mandatory maritime
transponder system. Ships above 300 GRT on international voyages, all cargo
ships above 500 GRT, and all passenger vessels broadcast short VHF radio
bursts containing:

| Field | Description |
|---|---|
| MMSI | 9-digit Maritime Mobile Service Identity (unique vessel ID) |
| Position | Latitude, longitude (GPS) |
| SOG | Speed over ground (knots) |
| COG | Course over ground (degrees) |
| Heading | True heading (degrees, 511 = not available) |
| Navigation status | Under way / anchored / moored / fishing etc. |
| Rate of turn | Degrees/minute |

Static data broadcasts (every 6 minutes) additionally carry:

| Field | Description |
|---|---|
| Vessel name | e.g. `CALEDONIAN STAR` |
| Call sign | e.g. `MGXF` |
| IMO number | Unique shipbuilding registry number |
| Ship type | Numeric code (70–79 = cargo, 80–89 = tanker, 60–69 = passenger…) |
| Dimensions | Bow/stern/port/starboard offset metres |
| Max draught | Loaded draught in metres |
| Destination | Free-text port name |
| ETA | Estimated time of arrival |

Coastal AIS receiver networks (and satellite AIS for offshore) collect these
broadcasts and re-publish them via APIs — several of which are free.

---

## Supported API Providers

### 1. AISStream ⭐ Recommended

| Property | Detail |
|---|---|
| URL | `wss://stream.aisstream.io/v0/stream` |
| Protocol | **WebSocket (push)** |
| Cost | **Completely free** |
| Coverage | Global (terrestrial + satellite) |
| Rate limit | None — but needs sufficient bandwidth (~300 msg/s global) |
| Auth | API key (GitHub/Google OAuth registration) |
| Registration | <https://aisstream.io/authenticate> |
| API keys | <https://aisstream.io/apikeys> |
| Docs | <https://aisstream.io/documentation> |

**AISStream is the best choice for this PoC.** It is real-time,
push-based, free, and globally comprehensive. The WebSocket subscription
message sent on connect:

```json
{
  "APIKey": "<your key>",
  "BoundingBoxes": [[[49.0, -8.0], [61.5, 2.5]]],
  "FilterMessageTypes": ["PositionReport", "ShipStaticData"]
}
```

Supported message types include `PositionReport`, `ShipStaticData`,
`ExtendedClassBPositionReport`, `StandardClassBPositionReport`,
`BaseStationReport`, `AidsToNavigationReport`, and more.

**Note:** AISStream explicitly does not support browser cross-origin connections.
The subscription must be made from a backend or native app (Flutter desktop
qualifies). The API key must be sent within 3 seconds of connection or the
socket is closed.

---

### 2. AISHub

| Property | Detail |
|---|---|
| URL | `https://data.aishub.net/ws.php` |
| Protocol | **REST (polling)** |
| Cost | Free for registered contributors / approved consumers |
| Coverage | Cooperative network of volunteer receivers |
| Rate limit | ~1 request/minute (free tier) |
| Auth | Username as query parameter |
| Registration | <https://www.aishub.net/join-us> |
| Docs | <https://www.aishub.net/api> |

AISHub is a cooperative data-sharing network. The free API is available to
those who either share AIS data from their own receiver or obtain approved
consumer access. Returns bounding-box JSON with full vessel details.

Query parameters: `username`, `format=1` (JSON), `output=extended`,
`latmin`, `latmax`, `lonmin`, `lonmax`.

The response is a JSON array where element `[0]` is a metadata/status block
and `[1]` is an array of vessel objects.

---

### 3. MarinePlan OpenShipData

| Property | Detail |
|---|---|
| URL | `https://api.marineplan.com/v1` |
| Protocol | **REST** |
| Cost | Free tier available |
| Docs | <https://marineplan.com/openshipdata-online-api-description/> |

A REST API providing vessel position, static data, and voyage information.
Implement using the AISHub REST service as a template — same polling pattern,
different field names. Review the API description page for endpoint paths and
response schema.

---

### 4. MyShipTracking

| Property | Detail |
|---|---|
| URL | `https://api.myshiptracking.com/v1` |
| Protocol | **REST** |
| Cost | Free tier (limited monthly API calls) |
| Registration | <https://api.myshiptracking.com/> |

Commercial API with a free tier. Supports vessel search by name/MMSI,
bounding-box position queries, and port arrivals/departures.

---

### 5. Demo (built-in, no key required)

Simulates a small fleet of vessels around **Scottish coastal waters**:
Firth of Forth, North Sea, Minch, and Aberdeen offshore approaches. Each
vessel follows waypoint routes with realistic AIS fields. Used as the default
provider so the app runs without any registration.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                       Flutter App (Desktop)                      │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  MapScreen (UI layer)                                     │   │
│  │  ┌────────────┐  ┌─────────────────┐  ┌───────────────┐  │   │
│  │  │ VesselList │  │   FlutterMap    │  │ Settings Panel│  │   │
│  │  │   Panel    │  │ (OSM tiles)     │  │               │  │   │
│  │  │            │  │ VesselMarkers   │  │ API key input │  │   │
│  │  │ Sort/filter│  │ Track polylines │  │ BBox editor   │  │   │
│  │  └─────┬──────┘  └───────┬─────────┘  └──────┬────────┘  │   │
│  └────────│─────────────────│─────────────────────│──────────┘   │
│           │   context.watch │                     │              │
│  ┌────────▼─────────────────▼─────────────────────▼──────────┐   │
│  │              TrackerViewModel (ChangeNotifier)             │   │
│  │                                                           │   │
│  │  vessels: Map<int, Vessel>   ← mergeVessel()              │   │
│  │  selectedVessel              connectionState              │   │
│  │  filteredVessels             messageCount                 │   │
│  │                                                           │   │
│  │  startActiveProvider() → routes to correct service        │   │
│  └──────────┬──────────────────┬──────────────────┬──────────┘   │
│             │                  │                  │              │
│  ┌──────────▼───┐  ┌───────────▼──┐  ┌───────────▼──┐          │
│  │ AisStream    │  │  AisHub      │  │  Demo        │          │
│  │ Service      │  │  Service     │  │  Service     │          │
│  │              │  │              │  │              │          │
│  │ WebSocket    │  │ HTTP polling │  │ Timer-based  │          │
│  │ WSS push     │  │ 60s interval │  │ simulation   │          │
│  └──────┬───────┘  └──────┬───────┘  └──────────────┘          │
│         │                 │                                      │
└─────────│─────────────────│──────────────────────────────────────┘
          │                 │
          ▼                 ▼
   wss://stream          https://data
   .aisstream.io         .aishub.net
   /v0/stream            /ws.php
```

### Data flow for AISStream (WebSocket)

```
1. App connects: WebSocketChannel → wss://stream.aisstream.io/v0/stream
2. Sends subscription JSON (APIKey + BoundingBoxes) within 3 seconds
3. Server pushes AIS message JSON as they arrive
4. AisStreamService._handleMessage() decodes JSON
5. Creates or updates a Vessel model
6. Calls onVesselUpdate(vessel) callback
7. TrackerViewModel._mergeVessel() upserts vessel in Map<int, Vessel>
8. notifyListeners() → MapScreen rebuilds markers
```

### Data flow for AISHub (REST polling)

```
1. Timer fires every 60 seconds
2. AisHubService._poll() sends HTTP GET with bbox + username
3. Parses JSON response array
4. Emits onVesselUpdate(vessel) for each vessel in response
5. TrackerViewModel._mergeVessel() upserts as above
```

---

## Vessel Model

```dart
class Vessel {
  int mmsi;            // Primary key (9-digit MMSI)
  String? name;        // e.g. "NORDIC CARRIER"
  String? callSign;    // e.g. "MHKP2"
  String? imo;         // IMO number
  String? flag;        // ISO 3166-1 alpha-2 (derived from MMSI MID)
  double? latitude;
  double? longitude;
  double? cog;         // Course over ground (degrees)
  double? sog;         // Speed over ground (knots)
  double? heading;     // True heading (511 = not available)
  double? rateOfTurn;
  NavigationStatus navigationStatus;
  VesselCategory? category;  // Derived from AIS ship type code
  String? destination;
  String? eta;
  double? draught;     // metres
  double? length;      // metres
  double? beam;        // metres
  DateTime lastSeen;
  List<LatLng> track;  // Historical position trail
}
```

The MMSI is used as the registry key. When a new AIS message arrives for an
existing MMSI, position data is merged (and the previous position appended to
the track list). Static data (name, dimensions, voyage) is merged separately
— these two message types arrive independently in AIS.

---

## Adding a New Provider

To add MarinePlan or another REST API, copy `lib/services/aishub_service.dart`
and adapt:

1. Change the base URL and query parameter names.
2. Update `_parseResponse()` to match the provider's JSON schema.
3. Adjust `pollIntervalSeconds` in `api_provider.dart`.
4. Add the provider to the `ApiProvider` enum and register it in
   `TrackerViewModel.startActiveProvider()`.

---

## Map Tiles

The app uses [flutter_map](https://pub.dev/packages/flutter_map) with
OpenStreetMap tiles by default — no API key, no cost.

Nautical/maritime tile alternatives (comment swap in `map_screen.dart`):

| Provider | URL template | Key required? |
|---|---|---|
| OpenStreetMap | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | No |
| ESRI Ocean | `https://services.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}` | No |
| Stadia Alidade | `https://tiles.stadiamaps.com/tiles/alidade_smooth_dark/{z}/{x}/{y}.png` | Free tier key |
| OpenNauticalChart | `https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png` | No (overlay) |

OpenSeaMap provides a seamark overlay layer (buoys, depth contours, shipping
lanes) that can be added as a second `TileLayer` on top of the base layer.

---

## Getting Started

### Prerequisites

- Flutter SDK ≥ 3.3.0
- Target platform: **macOS**, **Windows**, or **Linux** desktop

### Run

```bash
cd marine_tracker
flutter pub get
flutter run -d macos     # or windows / linux
```

The app launches in **Demo mode** with simulated Scottish coastal vessels.
No API key is required to test the UI.

### Connect to AISStream (live data)

1. Register at <https://aisstream.io/authenticate> (free, GitHub/Google OAuth).
2. Generate an API key at <https://aisstream.io/apikeys>.
3. Open **Settings** (gear icon) in the app.
4. Select **AISStream** provider.
5. Paste your API key.
6. Optionally adjust the bounding box (default: UK + North Sea).
7. Click **APPLY & CONNECT**.

Within seconds, live vessel positions will appear on the map.

---

## File Structure

```
lib/
  main.dart                   Entry point, window setup
  models/
    vessel.dart               Vessel domain model, VesselCategory, NavigationStatus
    api_provider.dart         ApiProvider enum, TrackerSettings
  services/
    aisstream_service.dart    WebSocket client for AISStream
    aishub_service.dart       REST polling client for AISHub
    demo_service.dart         Simulated vessel fleet
  viewmodels/
    tracker_viewmodel.dart    Central state: vessel registry, provider orchestration
  screens/
    map_screen.dart           Main map view (flutter_map + vessel markers)
  widgets/
    vessel_detail_panel.dart  Selected vessel AIS data card
    vessel_list_panel.dart    Sortable/filterable vessel list sidebar
    settings_panel.dart       API key + bounding box + display options
    status_bar.dart           Connection LED, message counter, UTC clock
  theme/
    theme.dart                Nautical dark colour palette, ThemeData
```

---

## Key Packages

| Package | Purpose |
|---|---|
| `flutter_map` | Interactive map widget (OpenStreetMap tiles) |
| `latlong2` | LatLng coordinate type |
| `web_socket_channel` | WebSocket for AISStream |
| `http` | HTTP client for REST providers |
| `provider` | State management |
| `window_manager` | Desktop window control |
| `shared_preferences` | Settings persistence |

---

## Known Limitations (PoC scope)

- Settings are not persisted across sessions (add `shared_preferences` save/load).
- MarinePlan and MyShipTracking adapters are stubs — implement following the
  AISHub service pattern once you have an API key to test against.
- No MMSI-based lookup of vessel photos or extended fleet data.
- Track history is in-memory only (cleared on restart).
- AISStream requires a native connection — cannot run in a browser build.

---

## Further Reading

- [AIS message types — ITU-R M.1371](https://www.itu.int/rec/R-REC-M.1371/)
- [MMSI MID registry](https://www.itu.int/en/ITU-R/terrestrial/fmd/Pages/mid.aspx)
- [AIS ship type codes](https://api.vtexplorer.com/docs/ref-aistypes.html)
- [OpenSeaMap seamark tiles](https://www.openseamap.org/)
- [flutter_map documentation](https://docs.fleaflet.dev/)

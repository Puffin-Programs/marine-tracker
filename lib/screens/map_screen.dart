// lib/screens/map_screen.dart
//
// Main map view — modelled on VesselFinder / MarineTraffic.
//
// Requires macOS entitlement: com.apple.security.network.client = true
// Applied automatically by install.sh / fix_network.sh.
//
// Tile sources (all free, no API key):
//   OSM:        https://tile.openstreetmap.org/{z}/{x}/{y}.png
//   ESRI Ocean: https://services.arcgisonline.com/.../tile/{z}/{y}/{x}
//   OpenSeaMap: https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png

import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/api_provider.dart';
import '../models/vessel.dart';
import '../services/marine_types.dart';
import '../theme/theme.dart';
import '../viewmodels/tracker_viewmodel.dart';
import '../widgets/vessel_detail_panel.dart';
import '../widgets/status_bar.dart';
import '../widgets/vessel_list_panel.dart';
import '../widgets/settings_panel.dart';

// ============================================================================
// Tile source definitions
// ============================================================================

enum _BaseMap { osm, esriOcean }

extension _BaseMapX on _BaseMap {
  String get label {
    switch (this) {
      case _BaseMap.osm:       return 'Street';
      case _BaseMap.esriOcean: return 'Nautical';
    }
  }

  // flutter_map uses {z} {x} {y} placeholders.
  // ESRI uses row={y} col={x} — note the reversed {y}/{x} order in path.
  String get urlTemplate {
    switch (this) {
      case _BaseMap.osm:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case _BaseMap.esriOcean:
        return 'https://services.arcgisonline.com/ArcGIS/rest/services/'
            'Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}';
    }
  }

  String get attribution {
    switch (this) {
      case _BaseMap.osm:
        return '© OpenStreetMap contributors';
      case _BaseMap.esriOcean:
        return '© Esri, GEBCO, NOAA, National Geographic';
    }
  }
}

// ============================================================================
// MapScreen
// ============================================================================

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  bool     _showList     = true;
  bool     _showSettings = false;
  bool     _showSeamarks = true;
  bool     _showLegend   = false;
  _BaseMap _baseMap      = _BaseMap.esriOcean;

  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TrackerViewModel>();
    return Scaffold(
      backgroundColor: MarineColours.hull,
      body: Column(
        children: [
          _buildTopBar(context, vm),
          Expanded(
            child: Row(
              children: [
                if (_showList)
                  SizedBox(
                    width: 248,
                    child: VesselListPanel(
                      vessels: _filtered(vm),
                      selectedMmsi: vm.selectedVessel?.mmsi,
                      onSelect: (mmsi) {
                        vm.selectVessel(mmsi);
                        final v = vm.vessels
                            .where((x) => x.mmsi == mmsi)
                            .firstOrNull;
                        if (v?.position != null) {
                          _mapController.move(v!.position!, 12);
                        }
                      },
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      _buildMap(vm),

                      // Connection error panel
                      if (vm.connectionState == AisConnectionState.error &&
                          vm.lastError != null)
                        Positioned(
                          top: 54, left: 10, right: 10,
                          child: _buildErrorPanel(vm.lastError!),
                        ),

                      // Search bar
                      Positioned(
                        top: 10, left: 10,
                        right: _showSettings ? 320 : 52,
                        child: _buildSearchBar(vm),
                      ),

                      // Map controls (right side)
                      Positioned(
                        right: 10, top: 10,
                        child: _buildMapControls(),
                      ),

                      // Legend
                      if (_showLegend)
                        Positioned(
                          left: 10, bottom: 32,
                          child: _buildLegend(),
                        ),

                      // Settings overlay
                      if (_showSettings)
                        Positioned(
                          top: 0, right: 0, bottom: 0,
                          width: 310,
                          child: SettingsPanel(
                            onClose: () =>
                                setState(() => _showSettings = false),
                          ),
                        ),

                      // Vessel detail panel
                      if (vm.selectedVessel != null && !_showSettings)
                        Positioned(
                          bottom: 32, right: 10,
                          width: 290,
                          child: VesselDetailPanel(
                            vessel: vm.selectedVessel!,
                            onClose: vm.clearSelection,
                          ),
                        ),

                      // Status bar
                      Positioned(
                        bottom: 0, left: 0, right: 0,
                        child: StatusBar(vm: vm),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Vessel> _filtered(TrackerViewModel vm) {
    if (_searchQuery.isEmpty) return vm.filteredVessels;
    final q = _searchQuery.toLowerCase();
    return vm.filteredVessels
        .where((v) =>
            v.displayName.toLowerCase().contains(q) ||
            v.mmsi.toString().contains(_searchQuery))
        .toList();
  }

  // -------------------------------------------------------------------------
  // Connection error panel
  // -------------------------------------------------------------------------

  Widget _buildErrorPanel(String error) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xEE1A0A0A),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: MarineColours.flare.withOpacity(0.7), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: MarineColours.flare, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('CONNECTION ERROR',
                    style: TextStyle(
                        color: MarineColours.flare,
                        fontSize: 9,
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace')),
                const SizedBox(height: 4),
                Text(error,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontFamily: 'monospace')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Top bar
  // -------------------------------------------------------------------------

  Widget _buildTopBar(BuildContext context, TrackerViewModel vm) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: MarineColours.deck),
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              const Icon(Icons.navigation,
                  color: MarineColours.radar, size: 18),
              const SizedBox(width: 8),
              const Text('MARINE TRACKER',
                  style: TextStyle(
                    color: MarineColours.radar,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    fontFamily: 'monospace',
                  )),
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(
                      color: MarineColours.sonar.withOpacity(0.4)),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Text(
                  vm.settings.activeProvider.displayName.toUpperCase(),
                  style: const TextStyle(
                      color: MarineColours.sonar,
                      fontSize: 8,
                      letterSpacing: 1,
                      fontFamily: 'monospace'),
                ),
              ),
              const Spacer(),
              _statChip('${vm.vesselCount}',   'VESSELS',  MarineColours.radar),
              const SizedBox(width: 10),
              _statChip('${vm.movingCount}',   'MOVING',   MarineColours.sonar),
              const SizedBox(width: 10),
              _statChip('${vm.anchoredCount}', 'ANCHORED', MarineColours.signal),
              const Spacer(),
              _tbBtn(Icons.legend_toggle, _showLegend, 'Legend',
                  () => setState(() => _showLegend = !_showLegend)),
              _tbBtn(Icons.view_list, _showList, 'Vessel list',
                  () => setState(() => _showList = !_showList)),
              _tbBtn(Icons.settings, _showSettings, 'Settings',
                  () => setState(() => _showSettings = !_showSettings)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statChip(String val, String label, Color c) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(val,
              style: TextStyle(
                  color: c,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace')),
          const SizedBox(width: 3),
          Text(label,
              style: TextStyle(
                  color: c.withOpacity(0.6),
                  fontSize: 8,
                  letterSpacing: 1,
                  fontFamily: 'monospace')),
        ],
      );

  Widget _tbBtn(
      IconData icon, bool active, String tip, VoidCallback onTap) {
    return Tooltip(
      message: tip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(left: 4),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: active
                ? MarineColours.radar.withOpacity(0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: active
                  ? MarineColours.radar.withOpacity(0.5)
                  : Colors.transparent,
            ),
          ),
          child: Icon(icon,
              color: active ? MarineColours.radar : MarineColours.rope,
              size: 16),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Search bar
  // -------------------------------------------------------------------------

  Widget _buildSearchBar(TrackerViewModel vm) {
    return SizedBox(
      height: 34,
      child: TextField(
        controller: _searchController,
        style: const TextStyle(
            color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
        decoration: InputDecoration(
          filled: true,
          fillColor: MarineColours.bridge.withOpacity(0.92),
          hintText: 'Search vessel name or MMSI…',
          hintStyle: TextStyle(
              color: MarineColours.rope.withOpacity(0.6),
              fontSize: 11,
              fontFamily: 'monospace'),
          prefixIcon:
              const Icon(Icons.search, color: MarineColours.radar, size: 16),
          suffixIcon: _searchQuery.isNotEmpty
              ? GestureDetector(
                  onTap: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  child: const Icon(Icons.close,
                      color: MarineColours.rope, size: 14),
                )
              : null,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
                color: MarineColours.radar.withOpacity(0.2), width: 1),
          ),
        ),
        onChanged: (v) {
          setState(() => _searchQuery = v.trim());
          if (_searchQuery.length > 2) {
            final matches = vm.filteredVessels
                .where((x) =>
                    x.displayName
                        .toLowerCase()
                        .contains(_searchQuery.toLowerCase()) ||
                    x.mmsi.toString().contains(_searchQuery))
                .toList();
            if (matches.length == 1 && matches.first.position != null) {
              vm.selectVessel(matches.first.mmsi);
              _mapController.move(matches.first.position!, 12);
            }
          }
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Map
  // -------------------------------------------------------------------------

  Widget _buildMap(TrackerViewModel vm) {
    final vessels = vm.filteredVessels;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: const LatLng(56.5, -3.0), // Scotland / North Sea
        initialZoom: 7.0,
        minZoom: 3.0,
        maxZoom: 18.0,
        onTap: (_, __) => vm.clearSelection(),
      ),
      children: [
        // ── Base tile layer ───────────────────────────────────────────────
        TileLayer(
          urlTemplate: _baseMap.urlTemplate,
          userAgentPackageName: 'com.xchange.marinetracker',
          maxZoom: 19,
          tileProvider: NetworkTileProvider(),
        ),

        // ── OpenSeaMap seamark overlay ────────────────────────────────────
        // Buoys, lights, shipping lanes, port symbols.
        // Transparent PNG tiles, renders over any base.
        if (_showSeamarks)
          TileLayer(
            urlTemplate:
                'https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.xchange.marinetracker',
            maxZoom: 18,
            tileProvider: NetworkTileProvider(),
          ),

        // ── Vessel tracks ─────────────────────────────────────────────────
        if (vm.settings.showVesselTracks)
          PolylineLayer(
            polylines: vessels
                .where((v) => v.track.length > 1)
                .map((v) => Polyline(
                      points: [
                        ...v.track,
                        if (v.position != null) v.position!,
                      ],
                      color: _colourForCat(v.category).withOpacity(0.35),
                      strokeWidth: 1.5,
                    ))
                .toList(),
          ),

        // ── Vessel markers ────────────────────────────────────────────────
        MarkerLayer(
          markers: vessels
              .where((v) => v.position != null)
              .map((v) {
                final selected = vm.selectedVessel?.mmsi == v.mmsi;
                return Marker(
                  point: v.position!,
                  width:  selected ? 36 : 28,
                  height: selected ? 36 : 28,
                  child: GestureDetector(
                    onTap: () => vm.selectVessel(v.mmsi),
                    child: Tooltip(
                      message: _tooltip(v),
                      waitDuration: const Duration(milliseconds: 400),
                      child: _VesselMarker(
                          vessel: v, isSelected: selected),
                    ),
                  ),
                );
              })
              .toList(),
        ),

        // ── Vessel name labels ────────────────────────────────────────────
        if (vm.settings.showVesselLabels)
          MarkerLayer(
            markers: vessels
                .where((v) => v.position != null && v.name != null)
                .map((v) => Marker(
                      point: v.position!,
                      width: 130,
                      height: 18,
                      alignment: Alignment.bottomCenter,
                      child: IgnorePointer(
                        child: Text(
                          v.name!,
                          style: TextStyle(
                            color: _colourForCat(v.category)
                                .withOpacity(0.95),
                            fontSize: 8,
                            fontFamily: 'monospace',
                            shadows: const [
                              Shadow(
                                  color: Colors.black,
                                  blurRadius: 4,
                                  offset: Offset(1, 1)),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ))
                .toList(),
          ),

        // ── Attribution ───────────────────────────────────────────────────
        SimpleAttributionWidget(
          source: Text(
            '${_baseMap.attribution} · © OpenSeaMap',
            style: const TextStyle(fontSize: 8, color: Colors.white54),
          ),
        ),
      ],
    );
  }

  String _tooltip(Vessel v) => [
        v.displayName,
        if (v.category != null) v.category!.name.toUpperCase(),
        '${v.speedLabel}  COG ${v.cogLabel}',
        v.navigationStatus.label,
        if (v.destination != null) '→ ${v.destination}',
      ].join('\n');

  // -------------------------------------------------------------------------
  // Map controls
  // -------------------------------------------------------------------------

  Widget _buildMapControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _mapBtn(Icons.add,    () => _zoom(1)),
        const SizedBox(height: 4),
        _mapBtn(Icons.remove, () => _zoom(-1)),
        const SizedBox(height: 4),
        _mapBtn(Icons.home,
            () => _mapController.move(const LatLng(56.5, -3.0), 7)),
        const SizedBox(height: 8),
        _toggleChip(_baseMap.label, true, _switchBaseMap),
        const SizedBox(height: 4),
        _toggleChip('SEA', _showSeamarks,
            () => setState(() => _showSeamarks = !_showSeamarks)),
      ],
    );
  }

  void _zoom(int d) => _mapController.move(
      _mapController.camera.center, _mapController.camera.zoom + d);

  void _switchBaseMap() => setState(() {
        _baseMap = _baseMap == _BaseMap.osm
            ? _BaseMap.esriOcean
            : _BaseMap.osm;
      });

  Widget _mapBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: MarineColours.bridge.withOpacity(0.92),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
                color: MarineColours.radar.withOpacity(0.25), width: 1),
          ),
          child: Icon(icon, color: MarineColours.radar, size: 16),
        ),
      );

  Widget _toggleChip(String label, bool active, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: active
                ? MarineColours.radar.withOpacity(0.15)
                : MarineColours.bridge.withOpacity(0.92),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: active
                  ? MarineColours.radar.withOpacity(0.6)
                  : MarineColours.radar.withOpacity(0.2),
              width: 1,
            ),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(
                    color: active ? MarineColours.radar : MarineColours.rope,
                    fontSize: 8,
                    fontFamily: 'monospace',
                    letterSpacing: 1)),
          ),
        ),
      );

  // -------------------------------------------------------------------------
  // Legend
  // -------------------------------------------------------------------------

  Widget _buildLegend() {
    const cats = [
      (VesselCategory.cargo,           'Cargo'),
      (VesselCategory.tanker,          'Tanker'),
      (VesselCategory.passenger,       'Passenger'),
      (VesselCategory.highSpeedCraft,  'High Speed'),
      (VesselCategory.tug,             'Tug / Offshore'),
      (VesselCategory.fishing,         'Fishing'),
      (VesselCategory.sailing,         'Sailing'),
      (VesselCategory.military,        'Military'),
      (VesselCategory.searchAndRescue, 'SAR'),
      (VesselCategory.unknown,         'Unknown'),
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MarineColours.bridge.withOpacity(0.93),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: MarineColours.radar.withOpacity(0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('VESSEL TYPES',
              style: TextStyle(
                  color: MarineColours.radar,
                  fontSize: 8,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace')),
          const SizedBox(height: 6),
          ...cats.map((e) {
            final c = _colourForCat(e.$1);
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 6),
                  Text(e.$2,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontFamily: 'monospace')),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Colour helper
  // -------------------------------------------------------------------------

  Color _colourForCat(VesselCategory? cat) {
    switch (cat) {
      case VesselCategory.cargo:           return MarineColours.cargo;
      case VesselCategory.tanker:          return MarineColours.tanker;
      case VesselCategory.passenger:       return MarineColours.passenger;
      case VesselCategory.highSpeedCraft:  return MarineColours.highSpeed;
      case VesselCategory.tug:             return MarineColours.tug;
      case VesselCategory.fishing:         return MarineColours.fishing;
      case VesselCategory.sailing:         return MarineColours.sailing;
      case VesselCategory.pleasure:        return MarineColours.pleasure;
      case VesselCategory.military:        return MarineColours.military;
      case VesselCategory.searchAndRescue: return MarineColours.sar;
      default:                             return MarineColours.unknown;
    }
  }
}

// ============================================================================
// Vessel marker
// ============================================================================

class _VesselMarker extends StatelessWidget {
  final Vessel vessel;
  final bool isSelected;
  const _VesselMarker({required this.vessel, required this.isSelected});

  Color get _colour {
    if (isSelected) return MarineColours.signal;
    switch (vessel.category) {
      case VesselCategory.cargo:           return MarineColours.cargo;
      case VesselCategory.tanker:          return MarineColours.tanker;
      case VesselCategory.passenger:       return MarineColours.passenger;
      case VesselCategory.highSpeedCraft:  return MarineColours.highSpeed;
      case VesselCategory.tug:             return MarineColours.tug;
      case VesselCategory.fishing:         return MarineColours.fishing;
      case VesselCategory.sailing:         return MarineColours.sailing;
      case VesselCategory.pleasure:        return MarineColours.pleasure;
      case VesselCategory.military:        return MarineColours.military;
      case VesselCategory.searchAndRescue: return MarineColours.sar;
      default:                             return MarineColours.unknown;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sz = isSelected ? 34.0 : 26.0;
    return Transform.rotate(
      angle: vessel.displayHeading * pi / 180,
      child: CustomPaint(
        size: Size(sz, sz),
        painter: _ShipPainter(colour: _colour, isSelected: isSelected),
      ),
    );
  }
}

class _ShipPainter extends CustomPainter {
  final Color colour;
  final bool isSelected;
  const _ShipPainter({required this.colour, required this.isSelected});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width  / 2;
    final cy = size.height / 2;
    final hw = size.width  * 0.22;
    final hl = size.height * 0.48;

    if (isSelected) {
      canvas.drawCircle(Offset(cx, cy), size.width / 2,
          Paint()
            ..color = MarineColours.signal.withOpacity(0.22)
            ..style = PaintingStyle.fill);
    }

    final path = ui.Path()
      ..moveTo(cx,      cy - hl)
      ..lineTo(cx + hw, cy - hl * 0.3)
      ..lineTo(cx + hw, cy + hl * 0.7)
      ..lineTo(cx - hw, cy + hl * 0.7)
      ..lineTo(cx - hw, cy - hl * 0.3)
      ..close();

    canvas
      ..drawPath(path,
          Paint()
            ..color = colour.withOpacity(isSelected ? 1.0 : 0.88)
            ..style = PaintingStyle.fill)
      ..drawPath(path,
          Paint()
            ..color = colour
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 1.8 : 1.2)
      ..drawLine(
          Offset(cx, cy - hl * 0.85),
          Offset(cx, cy + hl * 0.55),
          Paint()
            ..color = Colors.white.withOpacity(0.4)
            ..strokeWidth = 1.0);
  }

  @override
  bool shouldRepaint(_ShipPainter old) =>
      old.colour != colour || old.isSelected != isSelected;
}

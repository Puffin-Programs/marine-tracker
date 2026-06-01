// lib/widgets/vessel_list_panel.dart

import 'package:flutter/material.dart';

import '../models/vessel.dart';
import '../theme/theme.dart';

enum _SortMode { name, speed, lastSeen, status }

class VesselListPanel extends StatefulWidget {
  final List<Vessel> vessels;
  final int? selectedMmsi;
  final ValueChanged<int> onSelect;

  const VesselListPanel({
    super.key,
    required this.vessels,
    this.selectedMmsi,
    required this.onSelect,
  });

  @override
  State<VesselListPanel> createState() => _VesselListPanelState();
}

class _VesselListPanelState extends State<VesselListPanel> {
  _SortMode _sortMode = _SortMode.lastSeen;
  String _filter = '';

  List<Vessel> get _sorted {
    final list = widget.vessels.where((v) =>
        _filter.isEmpty ||
        (v.name?.toLowerCase().contains(_filter.toLowerCase()) == true) ||
        v.mmsi.toString().contains(_filter)).toList();

    switch (_sortMode) {
      case _SortMode.name:
        list.sort((a, b) => a.displayName.compareTo(b.displayName));
        break;
      case _SortMode.speed:
        list.sort((a, b) => (b.sog ?? 0).compareTo(a.sog ?? 0));
        break;
      case _SortMode.lastSeen:
        list.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
        break;
      case _SortMode.status:
        list.sort((a, b) =>
            a.navigationStatus.index.compareTo(b.navigationStatus.index));
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final vessels = _sorted;

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: MarineColours.deck,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header — no color on Container since parent provides it
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                    color: MarineColours.radar.withOpacity(0.2), width: 1),
                right: BorderSide(
                    color: MarineColours.radar.withOpacity(0.1), width: 1),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'VESSELS',
                        style: TextStyle(
                          color: MarineColours.radar,
                          fontSize: 9,
                          letterSpacing: 2,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${vessels.length}',
                        style: const TextStyle(
                          color: MarineColours.sonar,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 26,
                    child: TextField(
                      style: const TextStyle(
                          color: Colors.white, fontSize: 10, fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        hintText: 'Filter name / MMSI…',
                        prefixIcon: const Icon(Icons.search,
                            color: MarineColours.rope, size: 12),
                        prefixIconConstraints:
                            const BoxConstraints(minWidth: 28, minHeight: 28),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      ),
                      onChanged: (v) => setState(() => _filter = v),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _SortMode.values.map((m) {
                        final active = m == _sortMode;
                        return GestureDetector(
                          onTap: () => setState(() => _sortMode = m),
                          child: Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: active
                                  ? MarineColours.radar.withOpacity(0.2)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: active
                                    ? MarineColours.radar.withOpacity(0.6)
                                    : MarineColours.rope.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              m.name.toUpperCase(),
                              style: TextStyle(
                                color: active
                                    ? MarineColours.radar
                                    : MarineColours.rope,
                                fontSize: 7,
                                letterSpacing: 0.5,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: ListView.builder(
              itemCount: vessels.length,
              itemExtent: 62, // increased from 52 to prevent overflow
              itemBuilder: (context, i) => _VesselRow(
                vessel: vessels[i],
                isSelected: vessels[i].mmsi == widget.selectedMmsi,
                onTap: () => widget.onSelect(vessels[i].mmsi),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VesselRow extends StatelessWidget {
  final Vessel vessel;
  final bool isSelected;
  final VoidCallback onTap;

  const _VesselRow({
    required this.vessel,
    required this.isSelected,
    required this.onTap,
  });

  Color _catColour(VesselCategory? cat) {
    switch (cat) {
      case VesselCategory.cargo:         return MarineColours.cargo;
      case VesselCategory.tanker:        return MarineColours.tanker;
      case VesselCategory.passenger:     return MarineColours.passenger;
      case VesselCategory.highSpeedCraft:return MarineColours.highSpeed;
      case VesselCategory.tug:           return MarineColours.tug;
      case VesselCategory.fishing:       return MarineColours.fishing;
      case VesselCategory.sailing:       return MarineColours.sailing;
      default:                           return MarineColours.unknown;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colour = _catColour(vessel.category);

    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSelected
              ? MarineColours.radar.withOpacity(0.08)
              : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: isSelected ? MarineColours.signal : colour.withOpacity(0.5),
              width: isSelected ? 2 : 1,
            ),
            bottom: BorderSide(
                color: MarineColours.radar.withOpacity(0.06), width: 1),
            right: BorderSide(
                color: MarineColours.radar.withOpacity(0.1), width: 1),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      vessel.displayName,
                      style: TextStyle(
                        color: isSelected ? MarineColours.signal : Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    vessel.speedLabel,
                    style: const TextStyle(
                        color: MarineColours.sonar,
                        fontSize: 9,
                        fontFamily: 'monospace'),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Text(
                    vessel.mmsi.toString(),
                    style: const TextStyle(
                        color: MarineColours.rope,
                        fontSize: 8,
                        fontFamily: 'monospace'),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: colour.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(
                      vessel.category?.name.toUpperCase() ?? 'UNKNOWN',
                      style: TextStyle(
                          color: colour, fontSize: 7, fontFamily: 'monospace'),
                    ),
                  ),
                ],
              ),
              if (vessel.destination != null) ...[
                const SizedBox(height: 2),
                Text(
                  '→ ${vessel.destination}',
                  style: const TextStyle(
                      color: MarineColours.beacon,
                      fontSize: 8,
                      fontFamily: 'monospace'),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

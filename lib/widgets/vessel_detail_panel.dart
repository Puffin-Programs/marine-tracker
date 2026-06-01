// lib/widgets/vessel_detail_panel.dart
//
// Floating card shown when a vessel is selected on the map.
// Displays all available AIS data fields: position, identity, voyage, dims.

import 'package:flutter/material.dart';

import '../models/vessel.dart';
import '../theme/theme.dart';

class VesselDetailPanel extends StatelessWidget {
  final Vessel vessel;
  final VoidCallback onClose;

  const VesselDetailPanel({
    super.key,
    required this.vessel,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: MarineColours.bridge.withOpacity(0.96),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: MarineColours.radar.withOpacity(0.4),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          _buildHeader(),
          const Divider(height: 1, color: Color(0x3300D4FF)),

          // Body
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Identity
                _section('IDENTITY'),
                _row('MMSI', vessel.mmsi.toString()),
                if (vessel.callSign != null)
                  _row('CALL SIGN', vessel.callSign!),
                if (vessel.imo != null) _row('IMO', vessel.imo!),
                if (vessel.flag != null)
                  _row('FLAG', vessel.flag!.toUpperCase()),
                _row('TYPE', vessel.category?.name.toUpperCase() ?? '—'),

                const SizedBox(height: 8),

                // Position & navigation
                _section('POSITION'),
                _row('LAT',
                    vessel.latitude?.toStringAsFixed(5) ?? '—'),
                _row('LON',
                    vessel.longitude?.toStringAsFixed(5) ?? '—'),
                _row('SOG', vessel.speedLabel),
                _row('COG', vessel.cogLabel),
                _row('HDG', vessel.headingLabel),
                _row('STATUS', vessel.navigationStatus.label),

                if (vessel.destination != null || vessel.eta != null) ...[
                  const SizedBox(height: 8),
                  _section('VOYAGE'),
                  if (vessel.destination != null)
                    _row('DEST', vessel.destination!),
                  if (vessel.eta != null) _row('ETA', vessel.eta!),
                  if (vessel.draught != null)
                    _row('DRAUGHT', '${vessel.draught!.toStringAsFixed(1)} m'),
                ],

                if (vessel.length != null || vessel.beam != null) ...[
                  const SizedBox(height: 8),
                  _section('DIMENSIONS'),
                  if (vessel.length != null)
                    _row('LENGTH', '${vessel.length!.toStringAsFixed(0)} m'),
                  if (vessel.beam != null)
                    _row('BEAM', '${vessel.beam!.toStringAsFixed(0)} m'),
                ],

                const SizedBox(height: 8),
                _row('LAST SEEN',
                    _formatTime(vessel.lastSeen),
                    valueColour: MarineColours.rope),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          // Vessel category colour dot
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _categoryColour(vessel.category),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              vessel.displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          GestureDetector(
            onTap: onClose,
            child: const Icon(
              Icons.close,
              color: MarineColours.rope,
              size: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: TextStyle(
          color: MarineColours.radar.withOpacity(0.7),
          fontSize: 8,
          letterSpacing: 2,
          fontFamily: 'monospace',
        ),
      ),
    );
  }

  Widget _row(String key, String value, {Color? valueColour}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              key,
              style: const TextStyle(
                color: MarineColours.rope,
                fontSize: 9,
                fontFamily: 'monospace',
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColour ?? Colors.white,
                fontSize: 10,
                fontFamily: 'monospace',
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    return '${_pad(local.hour)}:${_pad(local.minute)}:${_pad(local.second)}';
  }

  String _pad(int n) => n.toString().padLeft(2, '0');

  Color _categoryColour(VesselCategory? cat) {
    switch (cat) {
      case VesselCategory.cargo: return MarineColours.cargo;
      case VesselCategory.tanker: return MarineColours.tanker;
      case VesselCategory.passenger: return MarineColours.passenger;
      case VesselCategory.highSpeedCraft: return MarineColours.highSpeed;
      case VesselCategory.tug: return MarineColours.tug;
      case VesselCategory.fishing: return MarineColours.fishing;
      case VesselCategory.sailing: return MarineColours.sailing;
      case VesselCategory.pleasure: return MarineColours.pleasure;
      case VesselCategory.military: return MarineColours.military;
      case VesselCategory.searchAndRescue: return MarineColours.sar;
      default: return MarineColours.unknown;
    }
  }
}

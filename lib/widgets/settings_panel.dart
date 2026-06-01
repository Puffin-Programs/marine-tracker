// lib/widgets/settings_panel.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/api_provider.dart';
import '../theme/theme.dart';
import '../viewmodels/tracker_viewmodel.dart';

class SettingsPanel extends StatefulWidget {
  final VoidCallback onClose;
  const SettingsPanel({super.key, required this.onClose});

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  late ApiProvider _activeProvider;
  final Map<ApiProvider, TextEditingController> _keyControllers = {};
  late TextEditingController _minLat, _maxLat, _minLon, _maxLon;

  @override
  void initState() {
    super.initState();
    final vm = context.read<TrackerViewModel>();
    _activeProvider = vm.settings.activeProvider;
    for (final p in ApiProvider.values) {
      _keyControllers[p] =
          TextEditingController(text: vm.settings.apiKeys[p] ?? '');
    }
    _minLat = TextEditingController(text: vm.settings.minLat.toStringAsFixed(2));
    _maxLat = TextEditingController(text: vm.settings.maxLat.toStringAsFixed(2));
    _minLon = TextEditingController(text: vm.settings.minLon.toStringAsFixed(2));
    _maxLon = TextEditingController(text: vm.settings.maxLon.toStringAsFixed(2));
  }

  @override
  void dispose() {
    for (final c in _keyControllers.values) c.dispose();
    _minLat.dispose(); _maxLat.dispose();
    _minLon.dispose(); _maxLon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: MarineColours.bridge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel('API PROVIDER'),
                  const SizedBox(height: 6),
                  ...ApiProvider.values.map(_providerCard),
                  const SizedBox(height: 16),
                  _sectionLabel('BOUNDING BOX'),
                  const SizedBox(height: 6),
                  _bboxField('Min Lat', _minLat),
                  _bboxField('Max Lat', _maxLat),
                  _bboxField('Min Lon', _minLon),
                  _bboxField('Max Lon', _maxLon),
                  const SizedBox(height: 16),
                  _sectionLabel('DISPLAY'),
                  const SizedBox(height: 6),
                  _displayToggles(),
                  const SizedBox(height: 24),
                  _applyButton(),
                  const SizedBox(height: 16),
                  _providerNotes(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
              color: MarineColours.radar.withOpacity(0.2), width: 1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: [
            const Text(
              'SETTINGS',
              style: TextStyle(
                color: MarineColours.radar,
                fontSize: 10,
                letterSpacing: 2,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: widget.onClose,
              child: const Icon(Icons.close, color: MarineColours.rope, size: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _providerCard(ApiProvider provider) {
    final isActive    = provider == _activeProvider;
    final controller  = _keyControllers[provider]!;

    return GestureDetector(
      onTap: () => setState(() => _activeProvider = provider),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive
              ? MarineColours.radar.withOpacity(0.06)
              : MarineColours.hull.withOpacity(0.5),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isActive
                ? MarineColours.radar.withOpacity(0.5)
                : MarineColours.rope.withOpacity(0.15),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8, height: 8,
                  decoration: BoxDecoration(
                    color: isActive
                        ? MarineColours.radar
                        : MarineColours.rope.withOpacity(0.3),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    provider.displayName,
                    style: TextStyle(
                      color: isActive ? Colors.white : MarineColours.rope,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              provider.tier,
              style: TextStyle(
                  color: MarineColours.beacon.withOpacity(0.7),
                  fontSize: 8,
                  fontFamily: 'monospace'),
            ),
            if (provider.requiresApiKey && isActive) ...[
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                style: const TextStyle(
                    color: Colors.white, fontSize: 10, fontFamily: 'monospace'),
                obscureText: true,
                decoration: InputDecoration(hintText: provider.keyHint),
                onTap: () => setState(() => _activeProvider = provider),
              ),
              if (provider.signUpUrl.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Register → ${provider.signUpUrl}',
                  style: const TextStyle(
                    color: MarineColours.radar,
                    fontSize: 8,
                    decoration: TextDecoration.underline,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _bboxField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(label,
                style: const TextStyle(
                    color: MarineColours.rope, fontSize: 9, fontFamily: 'monospace')),
          ),
          Expanded(
            child: SizedBox(
              height: 28,
              child: TextField(
                controller: controller,
                style: const TextStyle(
                    color: Colors.white, fontSize: 10, fontFamily: 'monospace'),
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _displayToggles() {
    final s = context.read<TrackerViewModel>().settings;
    return Column(
      children: [
        _toggle('Show vessel labels', s.showVesselLabels,
            (v) => setState(() => s.showVesselLabels = v)),
        _toggle('Show vessel tracks', s.showVesselTracks,
            (v) => setState(() => s.showVesselTracks = v)),
        _toggle('Show stationary vessels', s.showStationary,
            (v) => setState(() => s.showStationary = v)),
        _toggle('Always on top', s.alwaysOnTop,
            (v) => setState(() => s.alwaysOnTop = v)),
      ],
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    color: MarineColours.beacon,
                    fontSize: 9,
                    fontFamily: 'monospace')),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: MarineColours.radar,
            inactiveTrackColor: MarineColours.hull,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }

  Widget _applyButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: MarineColours.radar,
          foregroundColor: MarineColours.hull,
          padding: const EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 2),
        ),
        onPressed: _applySettings,
        child: const Text('APPLY & CONNECT'),
      ),
    );
  }

  void _applySettings() {
    final vm = context.read<TrackerViewModel>();
    final s  = vm.settings;
    for (final p in ApiProvider.values) {
      final key = _keyControllers[p]!.text.trim();
      if (key.isNotEmpty) s.apiKeys[p] = key;
    }
    s.activeProvider = _activeProvider;
    s.minLat = double.tryParse(_minLat.text) ?? s.minLat;
    s.maxLat = double.tryParse(_maxLat.text) ?? s.maxLat;
    s.minLon = double.tryParse(_minLon.text) ?? s.minLon;
    s.maxLon = double.tryParse(_maxLon.text) ?? s.maxLon;
    vm.startActiveProvider();
    widget.onClose();
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
          color: MarineColours.radar.withOpacity(0.7),
          fontSize: 8,
          letterSpacing: 2,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace'),
    );
  }

  Widget _providerNotes() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MarineColours.hull.withOpacity(0.5),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
            color: MarineColours.signal.withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('API NOTES',
              style: TextStyle(
                  color: MarineColours.signal.withOpacity(0.8),
                  fontSize: 8,
                  letterSpacing: 1,
                  fontFamily: 'monospace')),
          const SizedBox(height: 6),
          _note('AISStream',
              'Best choice. Free real-time WebSocket. Register via GitHub/Google.'),
          _note('AISHub',
              'Free for contributors who share their own AIS receiver data.'),
          _note('MarinePlan / MyShipTracking',
              'REST APIs with free tiers — adapt the AISHub service pattern.'),
          _note('Demo', 'No key required. Simulated vessels around Scottish waters.'),
        ],
      ),
    );
  }

  Widget _note(String provider, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: RichText(
        text: TextSpan(children: [
          TextSpan(
            text: '$provider: ',
            style: const TextStyle(
                color: MarineColours.beacon,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace'),
          ),
          TextSpan(
            text: text,
            style: const TextStyle(
                color: MarineColours.rope, fontSize: 8, fontFamily: 'monospace'),
          ),
        ]),
      ),
    );
  }
}

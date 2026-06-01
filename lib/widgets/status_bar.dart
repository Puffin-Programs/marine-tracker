// lib/widgets/status_bar.dart

import 'dart:async';
import 'package:flutter/material.dart';

import '../models/api_provider.dart';
import '../services/marine_types.dart';
import '../theme/theme.dart';
import '../viewmodels/tracker_viewmodel.dart';

class StatusBar extends StatefulWidget {
  final TrackerViewModel vm;
  const StatusBar({super.key, required this.vm});

  @override
  State<StatusBar> createState() => _StatusBarState();
}

class _StatusBarState extends State<StatusBar> {
  late Timer _clockTimer;
  DateTime _now = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now().toUtc()),
    );
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm    = widget.vm;
    final state = vm.connectionState;

    // Use DecoratedBox + ColoredBox separately to avoid color+decoration conflict
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: MarineColours.hull,
        border: Border(top: BorderSide(color: Color(0x3300D4FF), width: 1)),
      ),
      child: SizedBox(
        height: 24,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              _led(state),
              const SizedBox(width: 6),
              Text(
                _stateLabel(state, vm),
                style: TextStyle(
                    color: _stateColour(state), fontSize: 9, fontFamily: 'monospace'),
              ),
              if (vm.lastError != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    vm.lastError!,
                    style: const TextStyle(
                        color: MarineColours.flare, fontSize: 8, fontFamily: 'monospace'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ] else
                const Spacer(),
              Text(
                '${vm.messageCount} MSG',
                style: const TextStyle(
                    color: MarineColours.rope, fontSize: 8, fontFamily: 'monospace'),
              ),
              const SizedBox(width: 12),
              Text(
                '${_pad(_now.hour)}:${_pad(_now.minute)}:${_pad(_now.second)} UTC',
                style: const TextStyle(
                    color: MarineColours.beacon, fontSize: 9, fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _led(AisConnectionState state) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: _stateColour(state),
        shape: BoxShape.circle,
        boxShadow: state == AisConnectionState.connected
            ? [BoxShadow(color: MarineColours.sonar.withOpacity(0.6), blurRadius: 4)]
            : null,
      ),
    );
  }

  Color _stateColour(AisConnectionState state) {
    switch (state) {
      case AisConnectionState.connected:    return MarineColours.sonar;
      case AisConnectionState.connecting:   return MarineColours.signal;
      case AisConnectionState.error:        return MarineColours.flare;
      case AisConnectionState.disconnected: return MarineColours.rope;
    }
  }

  String _stateLabel(AisConnectionState state, TrackerViewModel vm) {
    switch (state) {
      case AisConnectionState.connected:
        return '${vm.settings.activeProvider.displayName.toUpperCase()} LIVE';
      case AisConnectionState.connecting:   return 'CONNECTING…';
      case AisConnectionState.error:        return 'ERROR';
      case AisConnectionState.disconnected: return 'DISCONNECTED';
    }
  }

  String _pad(int n) => n.toString().padLeft(2, '0');
}

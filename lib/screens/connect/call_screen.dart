import 'dart:async';

import 'package:flutter/material.dart';

import '../../components/auth_widgets.dart';
import '../../services/call_service.dart';
import '../../services/tune_service.dart';
import '../../theme/background_linear_gradient.dart';
import '../home/home_ui.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.session});

  final CallSession session;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _tick, _close;

  CallSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.addListener(_changed);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (s.state == CallState.connected || s.state == CallState.queued) {
        setState(() {});
      }
    });
    _changed();
  }

  void _changed() {
    if (!mounted) return;
    if (s.ended && _close == null) {
      _close = Timer(Duration(milliseconds: s.warning ? 6000 : 1500), () {
        if (!mounted) return;
        final route = ModalRoute.of(context);
        if (route != null) Navigator.of(context).removeRoute(route);
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_changed);
    _tick?.cancel();
    _close?.cancel();
    TuneService.stop();
    s.hangUp(); // never leave the microphone open behind a closed screen
    super.dispose();
  }

  String get _status {
    switch (s.state) {
      case CallState.queued:
        final left = s.startsAt!.difference(DateTime.now()).inSeconds;
        return 'Network is busy. Your call starts in ${left < 0 ? 0 : left + 1} s';
      case CallState.calling:
        return 'Calling…';
      case CallState.ringing:
        return 'Ringing…';
      case CallState.incoming:
        return 'Incoming voice call';
      case CallState.connecting:
        return 'Connecting…';
      case CallState.connected:
        if (s.held) return 'On hold';
        if (s.peerHold == 'phone') {
          return '${s.peerName} is on another call. Please hold.';
        }
        if (s.peerHold != null) return '${s.peerName} put you on hold';
        final d = DateTime.now().difference(s.connectedAt!);
        String two(int n) => n.toString().padLeft(2, '0');
        return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
      case CallState.ended:
        return s.endReason;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: s.ended,
      child: Scaffold(
        body: PastelBackground(
          child: SafeArea(
            child: Center(
              child: Column(
                children: [
                  const Spacer(),
                  CircleAvatar(
                    radius: 56,
                    backgroundColor: HomeColors.blue,
                    child: Text(
                      s.peerName.isEmpty ? '?' : s.peerName[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 44),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(s.peerName,
                      style: const TextStyle(
                          color: HomeColors.navy,
                          fontSize: 26,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(_status,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: HomeColors.muted, fontSize: 16)),
                  ),
                  if (s.state == CallState.connected) ...[
                    const SizedBox(height: 14),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_rounded,
                            size: 16, color: HomeColors.green),
                        SizedBox(width: 6),
                        Text('Encrypted call',
                            style: TextStyle(color: HomeColors.green)),
                      ],
                    ),
                  ],
                  if (s.ended && s.warning) ...[
                    const SizedBox(height: 12),
                    const Icon(Icons.warning_amber_rounded,
                        size: 40, color: AuthColors.error),
                  ],
                  if (!s.ended && (s.recording || s.peerRecording)) ...[
                    const SizedBox(height: 14),
                    Text(
                        s.peerRecording
                            ? '● ${s.peerName} is recording this call'
                            : '● Recording',
                        style: const TextStyle(
                            color: AuthColors.error,
                            fontWeight: FontWeight.w700)),
                  ],
                  const Spacer(),
                  if (!s.ended) _controls(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    if (s.state == CallState.incoming) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _RoundButton(Icons.call_end_rounded, 'Decline', AuthColors.error,
              () => s.hangUp('Call declined')),
          _RoundButton(
              Icons.call_rounded, 'Accept', HomeColors.green, s.accept),
        ],
      );
    }
    final connected = s.state == CallState.connected;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundButton(
                s.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                s.muted ? 'Unmute' : 'Mute',
                s.muted ? HomeColors.navy : HomeColors.muted,
                s.toggleMute),
            _RoundButton(
                s.held ? Icons.play_arrow_rounded : Icons.pause_rounded,
                s.held ? 'Resume' : 'Hold',
                s.held ? HomeColors.navy : HomeColors.muted,
                connected ? s.toggleHold : null),
            _RoundButton(
                Icons.fiber_manual_record_rounded,
                s.recording
                    ? 'Stop'
                    : (s.recordPending ? 'Starting…' : 'Record'),
                s.recording ? AuthColors.error : HomeColors.muted,
                connected && !s.recordPending ? s.toggleRecording : null),
            _RoundButton(
                Icons.volume_up_rounded,
                'Speaker',
                s.speaker ? HomeColors.blue : HomeColors.muted,
                s.toggleSpeaker),
          ],
        ),
        const SizedBox(height: 22),
        _RoundButton(
            Icons.call_end_rounded, 'End', AuthColors.error, () => s.hangUp()),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton(this.icon, this.label, this.color, this.onTap);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap; // null: greyed out

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filled(
            onPressed: onTap,
            tooltip: label,
            iconSize: 30,
            padding: const EdgeInsets.all(18),
            style: IconButton.styleFrom(
                backgroundColor: color,
                disabledBackgroundColor: color.withAlpha(90)),
            icon: Icon(icon, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: HomeColors.navy)),
        ],
      );
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../screens/connect/call_screen.dart';
import 'auth_service.dart';
import 'connect_service.dart';
import 'realtime_service.dart';

enum CallState { calling, ringing, incoming, connecting, connected, ended }

/// One voice call. Audio goes phone to phone (or through TURN) encrypted with
/// DTLS-SRTP; our server only passes the setup messages.
class CallSession extends ChangeNotifier {
  CallSession._(this.bookingId, this.callId, this.peerName,
      {required this.incoming, String? offer})
      : _offer = offer,
        state = incoming ? CallState.incoming : CallState.calling {
    _timeout = Timer(const Duration(seconds: 35), () => hangUp('No answer'));
    if (incoming) {
      _buzz = Timer.periodic(
          const Duration(seconds: 1), (_) => HapticFeedback.vibrate());
    }
  }

  final String bookingId, callId, peerName;
  final bool incoming;
  final String? _offer;

  CallState state;
  String endReason = 'Call ended';
  bool muted = false;
  bool speaker = false;
  DateTime? connectedAt;

  RTCPeerConnection? _pc;
  MediaStream? _mic;
  Timer? _timeout, _buzz;
  bool _remoteSet = false;
  final List<RTCIceCandidate> _remoteQueue = [];
  List<Map<String, dynamic>>? _localQueue = []; // until offer/answer is sent

  bool get ended => state == CallState.ended;

  bool _send(String action, [Map<String, dynamic> extra = const {}]) =>
      RealtimeService.send({
        'type': 'call',
        'action': action,
        'bookingId': bookingId,
        'callId': callId,
        ...extra,
      });

  void _set(CallState next) {
    if (ended) return;
    state = next;
    notifyListeners();
  }

  /// Opens the microphone and the peer connection. False if the call ended
  /// while waiting (everything opened is released again).
  Future<bool> _prepare() async {
    final config = await ConnectService.callConfig();
    if (ended) return false;
    final mic = await navigator.mediaDevices
        .getUserMedia({'audio': true, 'video': false});
    if (ended) {
      await _release(mic, null);
      return false;
    }
    _mic = mic;
    // Now that the microphone is allowed, keep it alive in the background.
    await _backgroundAudio('start');
    if (ended) return false;
    final pc = await createPeerConnection({
      'iceServers': config['iceServers'] ?? [],
      // Hide IP addresses from the other person unless the server opts out.
      'iceTransportPolicy': config['relayOnly'] == false ? 'all' : 'relay',
      'sdpSemantics': 'unified-plan',
    });
    if (ended) {
      await _release(null, pc);
      return false;
    }
    _pc = pc;
    pc.onIceCandidate = (c) {
      if (c.candidate == null || ended) return;
      final data = {
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      };
      final queue = _localQueue;
      if (queue != null) {
        queue.add(data);
      } else {
        _send('ice', {'candidate': data});
      }
    };
    pc.onConnectionState = (s) {
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _timeout?.cancel();
        connectedAt ??= DateTime.now();
        _set(CallState.connected);
        Helper.setSpeakerphoneOn(speaker);
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        hangUp('Connection lost');
      }
    };
    for (final track in mic.getAudioTracks()) {
      await pc.addTrack(track, mic);
    }
    return !ended;
  }

  void _flushLocal() {
    final queue = _localQueue ?? [];
    _localQueue = null;
    for (final c in queue) {
      _send('ice', {'candidate': c});
    }
  }

  Future<void> _start() async {
    try {
      if (!await _prepare()) return;
      final offer = await _pc!.createOffer();
      if (ended) return;
      await _pc!.setLocalDescription(offer);
      if (ended) return;
      if (!_send('offer', {'sdp': offer.sdp})) {
        hangUp('No connection');
        return;
      }
      _flushLocal();
    } catch (_) {
      hangUp('Could not start the call. Check microphone permission.');
    }
  }

  Future<void> accept() async {
    if (state != CallState.incoming) return;
    _buzz?.cancel();
    _set(CallState.connecting);
    try {
      if (!await _prepare()) return;
      await _pc!.setRemoteDescription(RTCSessionDescription(_offer, 'offer'));
      await _remoteReady();
      if (ended) return;
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      if (ended) return;
      if (!_send('answer', {'sdp': answer.sdp})) {
        hangUp('No connection');
        return;
      }
      _flushLocal();
    } catch (_) {
      hangUp('Could not answer. Check microphone permission.');
    }
  }

  Future<void> _remoteReady() async {
    _remoteSet = true;
    for (final c in List.of(_remoteQueue)) {
      await _pc?.addCandidate(c);
    }
    _remoteQueue.clear();
  }

  Future<void> _onFrame(Map<String, dynamic> j) async {
    if (ended) return;
    try {
      switch (j['action']) {
        case 'ringing':
          if (state == CallState.calling) _set(CallState.ringing);
        case 'answer':
          if (incoming || _pc == null) return;
          _set(CallState.connecting);
          await _pc!.setRemoteDescription(
              RTCSessionDescription(j['sdp'] as String, 'answer'));
          await _remoteReady();
        case 'ice':
          final c = j['candidate'] as Map<String, dynamic>;
          final candidate = RTCIceCandidate(c['candidate'] as String?,
              c['sdpMid'] as String?, c['sdpMLineIndex'] as int?);
          if (_remoteSet) {
            await _pc?.addCandidate(candidate);
          } else {
            _remoteQueue.add(candidate);
          }
        case 'end':
          _finish(switch (j['reason']) {
            'busy' => '$peerName is on another call',
            'unavailable' => '$peerName is not online right now',
            'declined' => 'Call declined',
            'answered_elsewhere' => 'Answered on another device',
            _ => 'Call ended',
          });
      }
    } catch (_) {
      hangUp('Call failed');
    }
  }

  void toggleMute() {
    muted = !muted;
    for (final t in _mic?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    speaker = !speaker;
    notifyListeners();
    await Helper.setSpeakerphoneOn(speaker);
  }

  /// Ends the call and tells the other side.
  void hangUp([String reason = 'Call ended']) {
    if (ended) return;
    _send('end');
    _finish(reason);
  }

  void _finish(String reason) {
    if (ended) return;
    endReason = reason;
    state = CallState.ended;
    _timeout?.cancel();
    _buzz?.cancel();
    _backgroundAudio('stop');
    _release(_mic, _pc);
    _mic = null;
    _pc = null;
    notifyListeners();
  }

  static const _native = MethodChannel('qazvuwork/call');

  static Future<void> _backgroundAudio(String method) async {
    try {
      await _native.invokeMethod<void>(method);
    } catch (_) {} // the call still works while the app is on screen
  }

  static Future<void> _release(MediaStream? mic, RTCPeerConnection? pc) async {
    try {
      for (final t in mic?.getTracks() ?? <MediaStreamTrack>[]) {
        await t.stop();
      }
      await mic?.dispose();
      await pc?.close();
      await pc?.dispose();
    } catch (_) {}
  }
}

class CallService {
  CallService._();

  static final navigatorKey = GlobalKey<NavigatorState>();
  static CallSession? _current;

  static void init() {
    RealtimeService.events.listen(_onFrame);
    AuthService.isLoggedIn.addListener(() {
      if (!AuthService.isLoggedIn.value) _current?.hangUp();
    });
  }

  static bool get _busy => _current != null && !_current!.ended;

  /// Starts a call. False if one is already running or we are offline.
  static bool call(String bookingId, String peerName) {
    if (_busy || !RealtimeService.connected.value) return false;
    final session = CallSession._(bookingId, ConnectService.newId(), peerName,
        incoming: false);
    _show(session);
    session._start();
    return true;
  }

  static void _show(CallSession session) {
    _current = session;
    navigatorKey.currentState?.push(MaterialPageRoute<void>(
        fullscreenDialog: true, builder: (_) => CallScreen(session: session)));
  }

  static void _onFrame(Map<String, dynamic> j) {
    final current = _current;
    if (j['type'] == 'closed') {
      current?._finish('Connection lost');
      return;
    }
    if (current != null && j['callId'] == current.callId) {
      if (j['type'] == 'call') current._onFrame(j);
      if (j['type'] == 'error') current._finish('${j['message']}');
      return;
    }
    if (j['type'] != 'call' || j['action'] != 'offer') return;
    final bookingId = j['bookingId'] as String;
    final callId = j['callId'] as String;
    if (_busy) {
      RealtimeService.send({
        'type': 'call',
        'action': 'end',
        'bookingId': bookingId,
        'callId': callId,
      });
      return;
    }
    _show(CallSession._(bookingId, callId, j['peerName'] as String? ?? 'Caller',
        incoming: true, offer: j['sdp'] as String));
  }
}

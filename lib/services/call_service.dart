import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../screens/connect/call_screen.dart';
import 'auth_service.dart';
import 'call_quality.dart';
import 'connect_service.dart';
import 'realtime_service.dart';
import 'tune_service.dart';

enum CallState { queued, calling, ringing, incoming, connecting, connected, ended }

/// One voice call. Audio goes phone to phone (or through TURN) encrypted with
/// DTLS-SRTP; our server only passes the setup messages.
class CallSession extends ChangeNotifier {
  CallSession._(this.bookingId, this.callId, this.peerName,
      {required this.incoming, String? offer})
      : _offer = offer,
        state = incoming ? CallState.incoming : CallState.calling {
    _armTimeout();
  }

  void _armTimeout() {
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 35), () {
      warning = !incoming;
      hangUp(incoming
          ? 'Missed call'
          : 'No answer. $peerName may be busy or switched off.',
          incoming ? null : 'no_answer');
    });
  }

  /// Waits for this call's turn. False if the call ended instead.
  Future<bool> _waitForSlot() async {
    final slot = await TuneService.admit(bookingId);
    if (ended) return false;
    final retry = slot.retryAfter;
    if (retry != null) {
      warning = true;
      _finish(
          'Network is very busy. Try again in ${retry.inSeconds} seconds.',
          'network_busy');
      return false;
    }
    _ticket = slot.ticket;
    if (slot.wait <= Duration.zero) return true;
    _timeout?.cancel();
    startsAt = DateTime.now().add(slot.wait);
    _set(CallState.queued);
    TuneService.play('queued');
    await Future<void>.delayed(slot.wait);
    if (ended) return false;
    TuneService.stop();
    if (await phoneBusy()) {
      _finish('You are on another call');
      return false;
    }
    if (ended) return false;
    _armTimeout();
    _set(CallState.calling);
    return true;
  }

  void _ring() {
    _buzz = Timer.periodic(
        const Duration(seconds: 1), (_) => HapticFeedback.vibrate());
  }

  final String bookingId, callId, peerName;
  final bool incoming;
  final String? _offer;

  CallState state;
  String endReason = 'Call ended';
  bool warning = false; // ended because the other person could not take it
  bool held = false;
  String? peerHold; // 'user' or 'phone' while the other side has us on hold
  bool recording = false, recordPending = false, peerRecording = false;
  DateTime? startsAt; // while waiting for our turn on a busy network
  String? _ticket; // proves to the main server that we waited our turn
  bool muted = false;
  bool speaker = false;
  DateTime? connectedAt;

  RTCPeerConnection? _pc;
  final CallQuality _quality = CallQuality();
  MediaStream? _mic;
  MediaStreamTrack? _remote;
  Timer? _timeout, _buzz, _poll, _recordWait;
  bool _onPhoneCall = false, _heldForPhone = false;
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
    await _invoke<void>('start');
    if (ended) return false;
    final pc = await createPeerConnection({
      'iceServers': config['iceServers'] ?? [],
      // 'all': try direct (STUN) first, use TURN if that cannot connect.
      // A server that sends relayOnly:true still forces TURN.
      'iceTransportPolicy': config['relayOnly'] == true ? 'relay' : 'all',
      'sdpSemantics': 'unified-plan',
    });
    if (ended) {
      await _release(null, pc);
      return false;
    }
    _pc = pc;
    pc.onTrack = (event) {
      if (event.track.kind != 'audio') return;
      _remote = event.track;
      _applyAudio();
    };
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
        _poll ??= Timer.periodic(const Duration(seconds: 2), (_) {
          _checkPhoneCall();
          _quality.adjust(pc);
        });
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
      TuneService.sync();
      if (!await _waitForSlot()) return;
      if (!await _prepare()) return;
      final offer = await _pc!.createOffer();
      if (ended) return;
      await _pc!.setLocalDescription(offer);
      if (ended) return;
      if (!_send('offer', {
        'sdp': offer.sdp,
        if (_ticket != null) 'ticket': _ticket,
      })) {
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
    final busy = await phoneBusy();
    if (state != CallState.incoming) return; // ended or tapped twice
    if (busy) {
      CallService.warn('You are on another call. End it, then tap Accept.');
      return;
    }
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
          if (state == CallState.calling) {
            _set(CallState.ringing);
            TuneService.play('ringback', loop: true);
          }
        case 'answer':
          if (incoming || _pc == null) return;
          TuneService.stop();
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
        case 'hold':
          peerHold = j['on'] == true
              ? (j['reason'] == 'phone' ? 'phone' : 'user')
              : null;
          notifyListeners();
        case 'record':
          peerRecording = j['on'] == true;
          // The other phone only records after we confirm we showed this.
          if (peerRecording) _send('record_ack');
          notifyListeners();
        case 'record_ack':
          await _startRecording();
        case 'end':
          final reason = j['reason'];
          final tune = switch (reason) {
            'busy' => 'busy',
            'unavailable' => 'unavailable',
            'overloaded' => 'network_busy',
            _ => null,
          };
          warning = tune != null;
          _finish(switch (reason) {
            'overloaded' =>
              'Network is very busy. Try again in ${j['retryAfter'] ?? 30} seconds.',
            'busy' => '$peerName is busy on another call',
            'unavailable' => '$peerName is switched off or not reachable',
            'disconnected' => 'Connection lost',
            'declined' => 'Call declined',
            'answered_elsewhere' => 'Answered on another device',
            _ => 'Call ended',
          }, tune);
      }
    } catch (_) {
      hangUp('Call failed');
    }
  }

  void toggleMute() {
    muted = !muted;
    _applyAudio();
    notifyListeners();
  }

  void _applyAudio() {
    for (final t in _mic?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted && !held;
    }
    _remote?.enabled = !held;
    if (recording) {
      _invoke<void>('muteRecording', {'mic': muted, 'all': held});
    }
  }

  void toggleHold() => _setHold(!held, forPhone: false);

  void _setHold(bool on, {required bool forPhone}) {
    if (ended) return;
    held = on;
    _heldForPhone = on && forPhone;
    _applyAudio();
    _send('hold', {'on': on, 'reason': forPhone ? 'phone' : 'user'});
    notifyListeners();
  }

  /// A normal phone call was answered during this one: hold until it is over.
  Future<void> _checkPhoneCall() async {
    final onPhone = await _invoke<String>('audioMode') == 'phone';
    if (ended || onPhone == _onPhoneCall) return;
    _onPhoneCall = onPhone;
    if (onPhone && !held) {
      _setHold(true, forPhone: true);
      CallService.warn('Phone call in progress. $peerName is on hold.');
    } else if (!onPhone && _heldForPhone) {
      _setHold(false, forPhone: false);
      await Helper.setSpeakerphoneOn(speaker);
    }
  }

  Future<void> toggleRecording() async {
    if (recording) return _stopRecording();
    if (state != CallState.connected || recordPending) return;
    recordPending = true;
    notifyListeners();
    _recordWait = Timer(const Duration(seconds: 5), () {
      recordPending = false;
      notifyListeners();
      CallService.warn(
          'Not recording: could not tell $peerName about it. Try again.');
    });
    if (!_send('record', {'on': true})) {
      _recordWait?.cancel();
      recordPending = false;
      notifyListeners();
      CallService.warn('Not recording: no connection.');
    }
  }

  Future<void> _startRecording() async {
    if (!recordPending || ended) return;
    _recordWait?.cancel();
    final ok = await _invoke<bool>('startRecording', {
      'localId': _mic?.getAudioTracks().firstOrNull?.id,
      'remoteId': _remote?.id,
    });
    recordPending = false;
    recording = ok == true;
    if (ended) {
      if (recording) await _stopRecording();
      return;
    }
    if (recording) {
      _applyAudio();
    } else {
      _send('record', {'on': false});
      CallService.warn('Could not start recording.');
    }
    notifyListeners();
  }

  Future<void> _stopRecording() async {
    if (!recording) return;
    recording = false;
    _send('record', {'on': false});
    notifyListeners();
    final path = await _invoke<String>('stopRecording');
    if (path != null) CallService.offerToSave(path, peerName);
  }

  Future<void> toggleSpeaker() async {
    speaker = !speaker;
    notifyListeners();
    await Helper.setSpeakerphoneOn(speaker);
  }

  /// Ends the call and tells the other side.
  void hangUp([String reason = 'Call ended', String? tune]) {
    if (ended) return;
    _send('end');
    _finish(reason, tune);
  }

  void _finish(String reason, [String? tune]) {
    if (ended) return;
    endReason = reason;
    state = CallState.ended;
    _timeout?.cancel();
    _buzz?.cancel();
    _poll?.cancel();
    _recordWait?.cancel();
    recordPending = false;
    TuneService.stop();
    if (tune != null) TuneService.play(tune);
    _teardown();
    notifyListeners();
  }

  Future<void> _teardown() async {
    final mic = _mic, pc = _pc;
    _mic = null;
    _pc = null;
    _remote = null;
    // The recorder must let go of the audio before it is closed.
    await _stopRecording();
    await _release(mic, pc);
    // Unless a new call has started meanwhile.
    if (!CallService._busy) await _invoke<void>('stop');
  }

  static const _native = MethodChannel('qazvuwork/call');

  static Future<T?> _invoke<T>(String method, [Object? args]) async {
    try {
      return await _native.invokeMethod<T>(method, args);
    } catch (_) {
      return null; // the call still works without the native extras
    }
  }

  /// True while this phone is ringing or talking, in any app. Only meaningful
  /// when we have no call of our own open.
  static Future<bool> phoneBusy() async {
    final mode = await _invoke<String>('audioMode');
    return mode != null && mode != 'idle';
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
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();
  static CallSession? _current;
  static bool _starting = false;

  static void init() {
    RealtimeService.events.listen(_onFrame);
    // Lets the server match a reconnected socket to the call in progress.
    RealtimeService.activeCallId =
        () => _current?.state == CallState.connected ? _current!.callId : null;
    AuthService.isLoggedIn.addListener(() {
      if (!AuthService.isLoggedIn.value) _current?.hangUp();
    });
  }

  static bool get _busy => _current != null && !_current!.ended;

  static bool get inCall => _busy;

  static void warn(String message) {
    HapticFeedback.heavyImpact();
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(message), duration: const Duration(seconds: 5)));
  }

  /// Starts a call. Returns why it could not, or null if it did.
  static Future<String?> call(String bookingId, String peerName) async {
    const inApp = 'You are already on a call. End it before calling again.';
    if (_busy) return inApp;
    if (_starting) return null; // double tap
    if (!RealtimeService.connected.value) {
      return 'No connection. Please try again.';
    }
    _starting = true;
    try {
      if (await CallSession.phoneBusy()) {
        return 'You are on another call. End it before calling.';
      }
      if (_busy) return inApp; // a call came in while we were checking
      final session = CallSession._(bookingId, ConnectService.newId(), peerName,
          incoming: false);
      _current = session;
      _show(session);
      session._start();
      return null;
    } finally {
      _starting = false;
    }
  }

  static void _show(CallSession session) {
    navigatorKey.currentState?.push(MaterialPageRoute<void>(
        fullscreenDialog: true, builder: (_) => CallScreen(session: session)));
  }

  static Future<void> _incoming(CallSession session) async {
    // _current is set first so that early network candidates are not lost.
    _current = session;
    final busy = await CallSession.phoneBusy();
    if (session.ended) return;
    if (busy) {
      session._send('end', {'reason': 'busy'});
      session._finish('Missed call');
      warn('Missed call from ${session.peerName}: you were on another call.');
      return;
    }
    session._ring();
    _show(session);
  }

  static void _onFrame(Map<String, dynamic> j) {
    final current = _current;
    if (j['type'] == 'closed') {
      // Audio does not go through the server, so a talking call carries on
      // while the socket reconnects.
      if (current?.state != CallState.connected &&
          current?.state != CallState.queued) {
        current?._finish('Connection lost');
      }
      return;
    }
    if (current != null && j['callId'] == current.callId) {
      if (j['type'] == 'call') current._onFrame(j);
      if (j['type'] == 'error') current._finish('${j['message']}');
      return;
    }
    if (j['type'] != 'call') return;
    if (j['action'] == 'missed') {
      warn('${j['peerName']} tried to call you while you were on a call.');
      return;
    }
    if (j['action'] != 'offer') return;
    final bookingId = j['bookingId'] as String;
    final callId = j['callId'] as String;
    final peerName = j['peerName'] as String? ?? 'Caller';
    if (_busy) {
      RealtimeService.send({
        'type': 'call',
        'action': 'end',
        'reason': 'busy',
        'bookingId': bookingId,
        'callId': callId,
      });
      warn('$peerName tried to call you while you were on a call.');
      return;
    }
    _incoming(CallSession._(bookingId, callId, peerName,
        incoming: true, offer: j['sdp'] as String));
  }

  /// Asks whether to keep a finished recording.
  static Future<void> offerToSave(String path, String peerName) async {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    final save = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Save call recording?'),
          content: Text('Your call with $peerName was recorded.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Discard')),
            FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (save == true) {
      final where = await CallSession._invoke<String>(
          'saveRecording', {'path': path});
      if (where != null) {
        warn('Saved to $where');
        return;
      }
      warn('Could not save the recording.');
    }
    await CallSession._invoke<void>('discardRecording', {'path': path});
  }
}

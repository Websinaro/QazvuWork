import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Fits the voice bitrate to the link: down quickly on loss or delay, up slowly
/// once it has been clean for a while.
class CallQuality {
  static const _min = 12000, _max = 32000;
  int _bitrate = _max;
  int _clean = 0;

  Future<void> adjust(RTCPeerConnection pc) async {
    try {
      double? loss, delay;
      // What the other phone reports about the audio we send.
      for (final r in await pc.getStats()) {
        if (r.type != 'remote-inbound-rtp') continue;
        loss = (r.values['fractionLost'] as num?)?.toDouble();
        delay = (r.values['roundTripTime'] as num?)?.toDouble();
      }
      if (loss == null && delay == null) return;

      var next = _bitrate;
      if ((loss ?? 0) > 0.08 || (delay ?? 0) > 0.6) {
        _clean = 0;
        next = (_bitrate * 0.75).round();
      } else if ((loss ?? 0) < 0.02 && (delay ?? 0) < 0.3) {
        if (++_clean >= 5) {
          _clean = 0;
          next = _bitrate + 4000;
        }
      } else {
        _clean = 0;
      }
      next = next.clamp(_min, _max);
      if (next == _bitrate) return;

      for (final sender in await pc.getSenders()) {
        if (sender.track?.kind != 'audio') continue;
        final parameters = sender.parameters;
        final encodings = parameters.encodings;
        if (encodings == null || encodings.isEmpty) continue;
        for (final e in encodings) {
          e.maxBitrate = next;
        }
        await sender.setParameters(parameters);
        _bitrate = next;
      }
    } catch (_) {} // the call carries on at the current bitrate
  }
}

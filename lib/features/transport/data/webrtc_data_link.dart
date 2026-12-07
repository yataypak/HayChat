import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Manual out-of-band WebRTC signaling for direct device-to-device data links.
///
/// Offer/answer JSON must be exchanged by the users (for example by copy/paste).
/// This is a transport prototype: it does not provide app-level E2EE, identity
/// authentication, TURN fallback, message persistence or background delivery.
class WebRtcDataLink {
  WebRtcDataLink({
    Map<String, dynamic>? configuration,
    Duration gatheringTimeout = const Duration(seconds: 25),
  })  : _configuration = configuration ?? _defaultConfiguration,
        _gatheringTimeout = gatheringTimeout;

  static const Map<String, dynamic> _defaultConfiguration = {
    'iceServers': [
      {'urls': ['stun:stun.l.google.com:19302']},
    ],
    'sdpSemantics': 'unified-plan',
  };

  final Map<String, dynamic> _configuration;
  final Duration _gatheringTimeout;
  RTCPeerConnection? _peer;
  RTCDataChannel? _channel;
  final _incoming = StreamController<String>.broadcast();
  final _states = StreamController<String>.broadcast();
  bool _closed = false;

  Stream<String> get incomingMessages => _incoming.stream;
  Stream<String> get connectionStates => _states.stream;
  bool get isOpen => _channel?.state == RTCDataChannelState.RTCDataChannelOpen;

  Future<String> createOffer() async {
    await _reset();
    final peer = await createPeerConnection(_configuration);
    _peer = peer;
    _bindPeer(peer);
    final channel = await peer.createDataChannel(
      'haychat-data-v1',
      RTCDataChannelInit()..ordered = true,
    );
    _bindChannel(channel);
    final offer = await peer.createOffer();
    await peer.setLocalDescription(offer);
    await _waitForIceGathering(peer);
    final local = await peer.getLocalDescription();
    if (local?.sdp == null) throw StateError('WebRTC offer is empty');
    return _encodeSignal('offer', local!);
  }

  Future<String> acceptOffer(String encodedOffer) async {
    await _reset();
    final signal = _decodeSignal(encodedOffer, expectedType: 'offer');
    final peer = await createPeerConnection(_configuration);
    _peer = peer;
    _bindPeer(peer);
    peer.onDataChannel = _bindChannel;
    await peer.setRemoteDescription(
      RTCSessionDescription(signal.sdp, signal.type),
    );
    final answer = await peer.createAnswer();
    await peer.setLocalDescription(answer);
    await _waitForIceGathering(peer);
    final local = await peer.getLocalDescription();
    if (local?.sdp == null) throw StateError('WebRTC answer is empty');
    return _encodeSignal('answer', local!);
  }

  Future<void> acceptAnswer(String encodedAnswer) async {
    final peer = _peer;
    if (peer == null) throw StateError('Create an offer before applying an answer');
    final signal = _decodeSignal(encodedAnswer, expectedType: 'answer');
    await peer.setRemoteDescription(
      RTCSessionDescription(signal.sdp, signal.type),
    );
  }

  Future<void> sendText(String text) async {
    if (_closed) throw StateError('WebRTC link is closed');
    final channel = _channel;
    if (channel == null ||
        channel.state != RTCDataChannelState.RTCDataChannelOpen) {
      throw StateError('Peer data channel is not connected');
    }
    await channel.send(RTCDataChannelMessage(text));
  }

  void _bindPeer(RTCPeerConnection peer) {
    peer.onConnectionState = (state) {
      if (!_closed) _states.add(state.name);
    };
    peer.onIceConnectionState = (state) {
      if (!_closed) _states.add('ice:${state.name}');
    };
  }

  void _bindChannel(RTCDataChannel channel) {
    _channel = channel;
    channel.onDataChannelState = (state) {
      if (!_closed) _states.add('data:${state.name}');
    };
    channel.onMessage = (message) {
      if (!_closed && !message.isBinary) _incoming.add(message.text);
    };
  }

  Future<void> _waitForIceGathering(RTCPeerConnection peer) async {
    if (peer.iceGatheringState ==
        RTCIceGatheringState.RTCIceGatheringStateComplete) {
      return;
    }
    final completer = Completer<void>();
    peer.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete &&
          !completer.isCompleted) {
        completer.complete();
      }
    };
    if (peer.iceGatheringState ==
            RTCIceGatheringState.RTCIceGatheringStateComplete &&
        !completer.isCompleted) {
      completer.complete();
    }
    await completer.future.timeout(_gatheringTimeout);
  }

  String _encodeSignal(String role, RTCSessionDescription description) {
    final sdp = description.sdp;
    if (sdp == null || sdp.length > 65536) {
      throw const FormatException('WebRTC signaling payload is too large');
    }
    return jsonEncode({
      'format': 'haychat-webrtc-signal',
      'version': 1,
      'role': role,
      'type': description.type,
      'sdp': sdp,
    });
  }

  _Signal _decodeSignal(String encoded, {required String expectedType}) {
    if (encoded.length > 100000) {
      throw const FormatException('WebRTC signaling payload is too large');
    }
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != 'haychat-webrtc-signal' ||
          decoded['version'] != 1 ||
          decoded['role'] != expectedType ||
          decoded['type'] != expectedType ||
          decoded['sdp'] is! String ||
          (decoded['sdp'] as String).isEmpty ||
          (decoded['sdp'] as String).length > 65536) {
        throw const FormatException('Invalid WebRTC signaling payload');
      }
      return _Signal(
        type: decoded['type'] as String,
        sdp: decoded['sdp'] as String,
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Malformed WebRTC signaling payload');
    }
  }

  Future<void> _reset() async {
    await _disposePeer();
    _closed = false;
  }

  Future<void> _disposePeer() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      await channel.close();
    }
    final peer = _peer;
    _peer = null;
    if (peer != null) {
      await peer.close();
      await peer.dispose();
    }
  }

  Future<void> close() async {
    _closed = true;
    await _disposePeer();
    await _incoming.close();
    await _states.close();
  }
}

class _Signal {
  const _Signal({required this.type, required this.sdp});
  final String type;
  final String sdp;
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../identity/data/device_identity_service.dart';

/// Manual out-of-band WebRTC signaling for direct device-to-device data links.
///
/// Offer/answer JSON must be exchanged by the users (for example by copy/paste).
/// This is a transport prototype: it does not provide app-level E2EE, identity
/// authentication, TURN fallback, message persistence or background delivery.
class WebRtcDataLink {
  WebRtcDataLink({
    Map<String, dynamic>? configuration,
    Duration gatheringTimeout = const Duration(seconds: 25),
    DeviceIdentityService? identity,
  })  : _configuration = configuration ?? _defaultConfiguration,
        _gatheringTimeout = gatheringTimeout,
        _identity = identity ?? DeviceIdentityService();

  static const Map<String, dynamic> _defaultConfiguration = {
    'iceServers': [
      {'urls': ['stun:stun.l.google.com:19302']},
    ],
    'sdpSemantics': 'unified-plan',
  };

  final Map<String, dynamic> _configuration;
  final Duration _gatheringTimeout;
  final DeviceIdentityService _identity;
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
    return _identity.createSignedWebRtcSignal(
      role: 'offer',
      sdp: local!.sdp!,
    );
  }

  Future<String> acceptOffer(
    String encodedOffer, {
    required String expectedDeviceId,
  }) async {
    await _reset();
    final signal = await SignedWebRtcSignalCodec.verify(
      encodedOffer,
      expectedDeviceId: expectedDeviceId,
      expectedRole: 'offer',
    );
    final peer = await createPeerConnection(_configuration);
    _peer = peer;
    _bindPeer(peer);
    peer.onDataChannel = _bindChannel;
    await peer.setRemoteDescription(
      RTCSessionDescription(signal.sdp, signal.role),
    );
    final answer = await peer.createAnswer();
    await peer.setLocalDescription(answer);
    await _waitForIceGathering(peer);
    final local = await peer.getLocalDescription();
    if (local?.sdp == null) throw StateError('WebRTC answer is empty');
    return _identity.createSignedWebRtcSignal(
      role: 'answer',
      sdp: local!.sdp!,
    );
  }

  Future<void> acceptAnswer(
    String encodedAnswer, {
    required String expectedDeviceId,
  }) async {
    final peer = _peer;
    if (peer == null) throw StateError('Create an offer before applying an answer');
    final signal = await SignedWebRtcSignalCodec.verify(
      encodedAnswer,
      expectedDeviceId: expectedDeviceId,
      expectedRole: 'answer',
    );
    await peer.setRemoteDescription(
      RTCSessionDescription(signal.sdp, signal.role),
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

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'security_core.dart';

/// LAN session protocol for TuxunAssist.
///
/// Transport: one TCP connection on the local network, port [sessionPort].
/// Framing: 4-byte big-endian length + payload.
///
/// Handshake (payloads are UTF-8 JSON):
///   joiner -> host : {"t":"hello","name":<device name>,
///                     "pub":<base64 X25519 public key>,
///                     "code":<6-digit pairing code>}
///   host verifies the code with the Rust-core rules (single use,
///   5-minute expiry, lock after 5 wrong tries) and shows an accept
///   prompt with the joiner's device name. Only after the assisted user
///   taps "agree" does the host answer:
///   host -> joiner : {"t":"accept","pub":<base64 public key>} or
///                    {"t":"reject","why":"code"|"user"|"locked"|"expired"}
/// After accept, both sides derive the session key via X25519 (Rust core)
/// and every later payload is nonce||ciphertext of a UTF-8 JSON message:
///   {"t":"frame","seq":n,"w":w,"h":h,"jpg":<base64 jpeg>}  host -> joiner
///   {"t":"tap","x":0..1,"y":0..1}                          joiner -> host
///   {"t":"swipe","x1":..,"y1":..,"x2":..,"y2":..,"ms":300} joiner -> host
///   {"t":"bye"}                                            either side
const int sessionPort = 47810;

String b64(Uint8List bytes) => base64Encode(bytes);
Uint8List unb64(String s) => base64Decode(s);

/// Length-prefixed frame writer/reader over a [Socket].
class FrameChannel {
  FrameChannel(this.socket) {
    _sub = socket.listen(_onData, onDone: _close, onError: (_) => _close());
  }

  final Socket socket;
  final StreamController<Uint8List> _messages =
      StreamController<Uint8List>.broadcast();
  StreamSubscription<Uint8List>? _sub;
  final List<int> _buf = <int>[];
  bool _closed = false;

  Stream<Uint8List> get messages => _messages.stream;
  bool get closed => _closed;

  void _onData(Uint8List data) {
    _buf.addAll(data);
    while (_buf.length >= 4) {
      final len = (_buf[0] << 24) | (_buf[1] << 16) | (_buf[2] << 8) | _buf[3];
      if (len < 0 || len > 8 * 1024 * 1024) {
        _close();
        return;
      }
      if (_buf.length < 4 + len) return;
      final payload = Uint8List.fromList(_buf.sublist(4, 4 + len));
      _buf.removeRange(0, 4 + len);
      if (!_messages.isClosed) _messages.add(payload);
    }
  }

  void send(Uint8List payload) {
    if (_closed) return;
    final len = payload.length;
    socket.add(<int>[
      (len >> 24) & 0xff,
      (len >> 16) & 0xff,
      (len >> 8) & 0xff,
      len & 0xff,
    ]);
    socket.add(payload);
  }

  void sendJson(Map<String, dynamic> msg) {
    send(Uint8List.fromList(utf8.encode(jsonEncode(msg))));
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _sub?.cancel();
    if (!_messages.isClosed) _messages.close();
  }

  Future<void> destroy() async {
    _close();
    try {
      await socket.flush();
    } catch (_) {
      // ignore
    }
    socket.destroy();
  }
}

/// Encrypted message channel used after the handshake accept.
class SecureChannel {
  SecureChannel(this.frames, this.crypto);

  final FrameChannel frames;
  final SessionCrypto crypto;

  Stream<Map<String, dynamic>> get messages async* {
    await for (final payload in frames.messages) {
      final clear = await crypto.decrypt(payload);
      if (clear == null) continue;
      try {
        final decoded = jsonDecode(utf8.decode(clear));
        if (decoded is Map<String, dynamic>) yield decoded;
      } catch (_) {
        // ignore malformed messages
      }
    }
  }

  Future<void> sendJson(Map<String, dynamic> msg) async {
    final enc = await crypto.encrypt(Uint8List.fromList(utf8.encode(jsonEncode(msg))));
    frames.send(enc);
  }
}

/// Host-side pairing state: mirrors the Rust core rules in Dart (the Rust
/// core itself keeps the same semantics in its PairingSession type and
/// unit tests; the FFI surface for verification state is not exposed, so
/// the live flow enforces the identical rules here).
class HostPairing {
  HostPairing(this.code, this.expiresAtUnix);

  final String code;
  final int expiresAtUnix;
  int attempts = 0;
  bool locked = false;
  bool used = false;

  int get secondsLeft =>
      expiresAtUnix - DateTime.now().millisecondsSinceEpoch ~/ 1000;

  /// Returns ok / wrong / locked / used / expired.
  String verify(String input, int nowUnix) {
    if (locked) return 'locked';
    if (nowUnix > expiresAtUnix) return 'expired';
    if (used) return 'used';
    if (input == code) {
      used = true;
      return 'ok';
    }
    attempts += 1;
    if (attempts >= 5) {
      locked = true;
      return 'locked';
    }
    return 'wrong';
  }
}

/// One incoming join request waiting for the assisted user's decision.
class JoinRequest {
  JoinRequest({
    required this.deviceName,
    required this.peerPublic,
    required this.channel,
    required this.crypto,
  });

  final String deviceName;
  final Uint8List peerPublic;
  final FrameChannel channel;
  final SessionCrypto crypto;
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';

void main() {
  test('FrameChannel roundtrip over loopback', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final serverSide = Completer<FrameChannel>();
    server.listen((s) {
      if (!serverSide.isCompleted) serverSide.complete(FrameChannel(s));
    });
    final clientSocket =
        await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    final client = FrameChannel(clientSocket);
    final host = await serverSide.future;
    final received = host.messages.first;
    client.send(Uint8List.fromList(<int>[1, 2, 3]));
    expect(
      await received.timeout(const Duration(seconds: 5)),
      <int>[1, 2, 3],
    );
    await client.destroy();
    await host.destroy();
    await server.close();
  });

  test('formatBytes and sanitizeFileName', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(23 * 1024), '23.0 KB');
    expect(formatBytes(3 * 1024 * 1024 + 200 * 1024), '3.2 MB');
    expect(sanitizeFileName('photo.jpg'), 'photo.jpg');
    expect(sanitizeFileName('/sdcard/secret/photo.jpg'), 'photo.jpg');
    expect(sanitizeFileName('..\\..\\win.txt'), 'win.txt');
    expect(sanitizeFileName('..'), 'file');
    expect(sanitizeFileName(''), 'file');
  });

  test('send after destroy is a silent no-op, never throws', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((_) {});
    final clientSocket =
        await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    final client = FrameChannel(clientSocket);
    await client.destroy();
    expect(client.closed, isTrue);
    client.send(Uint8List.fromList(<int>[9]));
    await server.close();
  });
}

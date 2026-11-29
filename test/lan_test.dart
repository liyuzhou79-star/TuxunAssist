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

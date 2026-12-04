import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';

// Socket waits here are bounded at 30 s, not 5 s (v0.6.280): these
// are the only wall-clock timeouts in the suite, and CI failed
// exactly one test twice on the 0.6.280 tree while the same tree
// passed locally every time and on six later CI runs — a loaded
// runner starving an isolate is the only mechanism that fits.
// Loopback ops take milliseconds, so 30 s still guards a real
// hang; the failing test itself was never named (job logs are
// not downloadable), hence this precautionary widening.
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
      await received.timeout(const Duration(seconds: 30)),
      <int>[1, 2, 3],
    );
    await client.destroy();
    await host.destroy();
    await server.close();
  });

  // Framing-layer ledger (v0.6.118): the reader must emit exactly
  // the frames that were written, however the byte stream was
  // chunked — a prefix split across writes, a payload split
  // across writes, and several frames in a single write.
  test('FrameChannel reassembles across chunk boundaries', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final serverSide = Completer<FrameChannel>();
    server.listen((s) {
      if (!serverSide.isCompleted) serverSide.complete(FrameChannel(s));
    });
    final raw = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    final host = await serverSide.future;
    final got = <List<int>>[];
    final allDone = Completer<void>();
    host.messages.listen((m) {
      got.add(m);
      if (got.length == 3 && !allDone.isCompleted) allDone.complete();
    });
    List<int> frame(List<int> p) => <int>[0, 0, 0, p.length, ...p];
    final f1 = frame(<int>[9, 8, 7]);
    // Frame 1 dribbled: split prefix, then split payload.
    raw.add(f1.sublist(0, 2));
    await raw.flush();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    raw.add(f1.sublist(2, 5));
    await raw.flush();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    raw.add(f1.sublist(5));
    // Frames 2 and 3 back to back in a single write.
    raw.add(<int>[
      ...frame(<int>[1, 2]),
      ...frame(<int>[3])
    ]);
    await raw.flush();
    await allDone.future.timeout(const Duration(seconds: 30));
    expect(got, <List<int>>[
      <int>[9, 8, 7],
      <int>[1, 2],
      <int>[3],
    ]);
    raw.destroy();
    await host.destroy();
    await server.close();
  });

  // Framing-layer ledger (v0.6.118): an over-limit prefix closes
  // the channel without emitting anything, and a frame left
  // incomplete by a disconnect is dropped, never emitted cut.
  test('FrameChannel settles hostile and truncated streams safely', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final accepted = <FrameChannel>[];
    server.listen((s) => accepted.add(FrameChannel(s)));
    Future<FrameChannel> nextAccepted(int n) async {
      final sw = Stopwatch()..start();
      while (accepted.length < n) {
        if (sw.elapsed > const Duration(seconds: 30)) {
          throw StateError('server accepted too few sockets');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return accepted[n - 1];
    }

    // Hostile: prefix declares 8 MiB + 1.
    final raw1 =
        await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    final host1 = await nextAccepted(1);
    var emitted1 = 0;
    final done1 = Completer<void>();
    host1.messages.listen((_) => emitted1++, onDone: () {
      if (!done1.isCompleted) done1.complete();
    });
    raw1.add(<int>[0x00, 0x80, 0x00, 0x01]);
    await raw1.flush();
    await done1.future.timeout(const Duration(seconds: 30));
    expect(emitted1, 0);
    expect(host1.closed, isTrue);
    raw1.destroy();
    await host1.destroy();

    // Truncated: prefix promises 5 payload bytes, 2 arrive, then
    // the peer vanishes — the partial frame must never surface.
    final raw2 =
        await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    final host2 = await nextAccepted(2);
    var emitted2 = 0;
    final done2 = Completer<void>();
    host2.messages.listen((_) => emitted2++, onDone: () {
      if (!done2.isCompleted) done2.complete();
    });
    raw2.add(<int>[0, 0, 0, 5, 1, 2]);
    await raw2.flush();
    raw2.destroy();
    await done2.future.timeout(const Duration(seconds: 30));
    expect(emitted2, 0);
    await host2.destroy();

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

  test('sanitizeFileName caps length at kMaxFileNameLength graphemes', () {
    // At the cap the name passes through untouched.
    final atCap = 'a' * kMaxFileNameLength;
    expect(sanitizeFileName(atCap), atCap);
    // Past the cap it is truncated to exactly the cap, so the
    // offer dialog, the save path and the received-file card
    // (all fed by this one value) stay bounded (v0.6.168).
    final capped = sanitizeFileName('a' * (kMaxFileNameLength + 50));
    expect(capped.length, kMaxFileNameLength);
    // The cap counts graphemes, not code units: an emoji name
    // is never split mid-surrogate.
    final emoji = sanitizeFileName('😀' * (kMaxFileNameLength + 10));
    expect(emoji, '😀' * kMaxFileNameLength);
    // Path stripping still happens before the cap.
    expect(
      sanitizeFileName('/x/${'b' * (kMaxFileNameLength + 5)}.txt').length,
      kMaxFileNameLength,
    );
  });

  test('receivedTextMaxHeight scales with the viewport and clamps', () {
    expect(receivedTextMaxHeight(800), 240.0);
    expect(receivedTextMaxHeight(400), 120.0);
    // Tiny heights keep the floor, huge heights the ceiling.
    expect(receivedTextMaxHeight(300), 120.0);
    expect(receivedTextMaxHeight(2000), 260.0);
  });

  test('bigQrSize keeps the whole dialog on short screens', () {
    // Tall portrait keeps the full-size code.
    expect(bigQrSize(900), 260.0);
    expect(bigQrSize(640), 260.0);
    // Landscape heights shrink the code by the dialog's
    // non-QR budget (208) instead of overflowing.
    expect(bigQrSize(400), 192.0);
    expect(bigQrSize(360), 152.0);
    // The floor keeps the code scannable on tiny screens.
    expect(bigQrSize(300), 120.0);
  });

  test('receivedFileDisplaySize reports the actual payload size', () {
    // Every padding shape: 1, 2 and 3-byte payloads encode with
    // two, one and zero '=' respectively.
    expect(receivedFileDisplaySize(base64Encode(<int>[7]), 999), 1);
    expect(receivedFileDisplaySize(base64Encode(<int>[7, 8]), 999), 2);
    expect(receivedFileDisplaySize(base64Encode(<int>[7, 8, 9]), 999), 3);
    expect(
      receivedFileDisplaySize(
          base64Encode(List<int>.generate(1000, (i) => i % 251)), 999),
      1000,
    );
    // A conforming sender's declared size agrees with the actual.
    final payload = base64Encode(<int>[1, 2, 3, 4, 5]);
    expect(receivedFileDisplaySize(payload, 5), 5);
  });

  test('fileDataMatchesOffer binds the landing to the confirmed offer', () {
    final payload = base64Encode(<int>[1, 2, 3, 4, 5]);
    // Exact size: the conforming transfer lands.
    expect(fileDataMatchesOffer(payload, 5), isTrue);
    // Larger or smaller than declared: not what was confirmed.
    expect(fileDataMatchesOffer(payload, 4), isFalse);
    expect(fileDataMatchesOffer(payload, 6), isFalse);
    // Undecodable payloads never match.
    expect(fileDataMatchesOffer('!!!not-base64!!!', 5), isFalse);
    // Empty data matches no real offer (offers are size > 0).
    expect(fileDataMatchesOffer('', 5), isFalse);
  });

  test('receivedFileDisplaySize falls back to declared on garbage', () {
    expect(receivedFileDisplaySize('!!!not-base64!!!', 4321), 4321);
    expect(receivedFileDisplaySize('a', 4321), 4321);
  });

  test('looksLikeBrokenIpv4 flags digit/dot typos only', () {
    expect(looksLikeBrokenIpv4('192.168.1'), isTrue);
    expect(looksLikeBrokenIpv4('192.168.1.256'), isTrue);
    expect(looksLikeBrokenIpv4('192.168..1'), isTrue);
    expect(looksLikeBrokenIpv4('1234'), isTrue);
    expect(looksLikeBrokenIpv4('192.168.1.1'), isFalse);
    expect(looksLikeBrokenIpv4('10.0.0.255'), isFalse);
    expect(looksLikeBrokenIpv4('myhost'), isFalse);
    expect(looksLikeBrokenIpv4(''), isFalse);
  });

  test('frameDimOr only believes positive dimensions', () {
    // A fresh size is taken as-is (ints and doubles alike).
    expect(frameDimOr(540, 0), 540);
    expect(frameDimOr(1152.0, 540), 1152);
    expect(frameDimOr(1, 540), 1);
    // Missing, zero or negative values keep the last good size,
    // so a buggy or foreign host cannot poison the badge or the
    // letterbox gesture mapping (v0.6.107).
    expect(frameDimOr(null, 540), 540);
    expect(frameDimOr(0, 540), 540);
    expect(frameDimOr(-12, 540), 540);
    expect(frameDimOr(0.5, 540), 540);
    // With no good size yet, junk leaves the 0 sentinel that
    // selects the fallback aspect and hides the badge.
    expect(frameDimOr(null, 0), 0);
    expect(frameDimOr(0, 0), 0);
  });

  test('reconnectStatusText counts down only with a sane value', () {
    expect(reconnectStatusText(30), '连接中断，正在重连…（还剩 30 秒）');
    expect(reconnectStatusText(1), '连接中断，正在重连…（还剩 1 秒）');
    expect(reconnectStatusText(0), '连接中断，正在重连…（还剩 0 秒）');
    expect(reconnectStatusText(null), '连接中断，正在重连…');
    expect(reconnectStatusText(-3), '连接中断，正在重连…');
  });

  test('connectFailureText decision phase never blames the network', () {
    // The phones demonstrably reached each other in this
    // phase, so each failure gets its own honest text.
    expect(
        connectFailureText(
            isTimeout: true, isStreamClosed: false, awaitingDecision: true),
        '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。');
    expect(
        connectFailureText(
            isTimeout: false, isStreamClosed: true, awaitingDecision: true),
        '对方已断开连接。');
  });

  test('connectFailureText connect phase and other errors stay generic', () {
    const generic = '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。';
    expect(
        connectFailureText(
            isTimeout: true, isStreamClosed: false, awaitingDecision: false),
        generic);
    expect(
        connectFailureText(
            isTimeout: false, isStreamClosed: true, awaitingDecision: false),
        generic);
    expect(
        connectFailureText(
            isTimeout: false, isStreamClosed: false, awaitingDecision: true),
        generic);
    expect(
        connectFailureText(
            isTimeout: false, isStreamClosed: false, awaitingDecision: false),
        generic);
  });

  test('connectFailureText connect phase triages by socket errno', () {
    // v0.6.353: a refused connect means nothing listens
    // on the far end, a timed-out one means the network
    // black-holed the attempt, an unreachable one means
    // the address is stale or the phones are not on the
    // same network. Each gets the debugging step that
    // fits it; an unknown code or no code keeps the old
    // generic text, and a code never overrides the
    // decision phase (the phones demonstrably reached
    // each other there).
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false,
            connectErrorCode: 111),
        '对方那台手机没在监听：它可能已经离开了“请求协助”页面，或者那页的监听没起来。让对方回到那页、看一眼有没有报监听没启动，再试一次。');
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false,
            connectErrorCode: 110),
        '连接超时：网络把连接拦住了。先确认两台手机连的是同一个 Wi-Fi（别一个 2.4G、一个 5G，也别一台走了移动数据），再让对方回到“请求协助”页重试。');
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false,
            connectErrorCode: 101),
        '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。');
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false,
            connectErrorCode: 113),
        '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。');
    const generic = '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。';
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false,
            connectErrorCode: 1),
        generic);
    expect(
        connectFailureText(
            isTimeout: false,
            isStreamClosed: false,
            awaitingDecision: false),
        generic);
    expect(
        connectFailureText(
            isTimeout: true,
            isStreamClosed: false,
            awaitingDecision: true,
            connectErrorCode: 111),
        '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。');
  });

  test('LastConnectFailure records only the kind', () {
    LastConnectFailure.record(
        awaitingDecision: false,
        isTimeout: false,
        isStreamClosed: false,
        connectErrorCode: 111);
    expect(LastConnectFailure.label, '拒连（111）');
    LastConnectFailure.record(
        awaitingDecision: false,
        isTimeout: false,
        isStreamClosed: false,
        connectErrorCode: 110);
    expect(LastConnectFailure.label, '超时（110）');
    LastConnectFailure.record(
        awaitingDecision: false,
        isTimeout: false,
        isStreamClosed: false,
        connectErrorCode: 113);
    expect(LastConnectFailure.label, '找不到对方');
    LastConnectFailure.record(
        awaitingDecision: true,
        isTimeout: true,
        isStreamClosed: false,
        connectErrorCode: null);
    expect(LastConnectFailure.label, '对方没回应');
    LastConnectFailure.record(
        awaitingDecision: false,
        isTimeout: false,
        isStreamClosed: false,
        connectErrorCode: null);
    expect(LastConnectFailure.label, '原因不明');
    LastConnectFailure.label = null;
  });

  test('discoveryStatusText separates retrying from gave-up', () {
    expect(discoveryStatusText('searching', 0, 0), '正在搜索 · 已发现 0 台');
    expect(discoveryStatusText('searching', 0, 2), '正在搜索 · 已发现 2 台');
    expect(discoveryStatusText(null, null, 0), '正在搜索 · 已发现 0 台');
    expect(discoveryStatusText('failed', 3, 0), '搜索失败（错误 3），正在重试…');
    expect(discoveryStatusText('failedFinal', 3, 0),
        '搜索失败（错误 3），已停止重试，点「重新搜索」再试。');
  });

  test('hostBroadcastText covers every broadcast state', () {
    expect(hostBroadcastText('registered', null, '192.168.1.9'),
        '广播中 · 本机 IP 192.168.1.9');
    // No address yet: an ellipsis, never a stale address.
    expect(hostBroadcastText('registered', null, null), '广播中 · 本机 IP …');
    expect(hostBroadcastText('registering', null, null), '正在开启广播…');
    expect(hostBroadcastText('failed', 3, null), '广播失败（错误 3），正在重试…');
    expect(hostBroadcastText('failedFinal', 3, null),
        '广播失败（错误 3），已停止重试，可点「重新广播」再试。');
    expect(hostBroadcastText('idle', null, null), '广播未开启');
    expect(hostBroadcastText(null, null, null), '广播未开启');
  });

  test('discoveryEmptyText mirrors the discovery state', () {
    expect(discoveryEmptyText('searching'), '正在搜索附近设备，也可在下面填地址。');
    expect(discoveryEmptyText(null), '正在搜索附近设备，也可在下面填地址。');
    expect(discoveryEmptyText('failed'), '搜索失败，正在自动重试，也可在下面填地址。');
    expect(discoveryEmptyText('failedFinal'), '自动搜索已停止，也可在下面填地址。');
  });

  test('pickedAddressFollow follows only the standing pick to a new address',
      () {
    // The one follow case: picked device, new address, idle form.
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: '192.168.1.20',
            fieldText: '192.168.1.9'),
        '192.168.1.20');
    // Mid-connect the form is frozen.
    expect(
        pickedAddressFollow(
            connecting: true,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: '192.168.1.20',
            fieldText: '192.168.1.9'),
        isNull);
    // No standing pick (never picked, or a manual edit cleared it):
    // the user's own text is never overwritten.
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: null,
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: '192.168.1.20',
            fieldText: '192.168.1.9'),
        isNull);
    // A different device changing address is not followed.
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Galaxy S24',
            eventHost: '192.168.1.20',
            fieldText: '192.168.1.9'),
        isNull);
    // Same address (a re-resolution repeat) and empty addresses
    // never churn the field.
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: '192.168.1.9',
            fieldText: '192.168.1.9'),
        isNull);
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: '',
            fieldText: '192.168.1.9'),
        isNull);
    expect(
        pickedAddressFollow(
            connecting: false,
            pickedName: 'Pixel 8',
            eventName: 'TuxunAssist-Pixel 8',
            eventHost: null,
            fieldText: '192.168.1.9'),
        isNull);
  });

  test('livenessStandDown stands down on any single end state', () {
    // The one live combination: nothing ended, nothing in flight.
    expect(
        livenessStandDown(
            reconnecting: false, peerGone: false, disconnected: false),
        isFalse);
    expect(
        livenessStandDown(
            reconnecting: true, peerGone: false, disconnected: false),
        isTrue);
    expect(
        livenessStandDown(
            reconnecting: false, peerGone: true, disconnected: false),
        isTrue);
    expect(
        livenessStandDown(
            reconnecting: false, peerGone: false, disconnected: true),
        isTrue);
    expect(
        livenessStandDown(
            reconnecting: true, peerGone: true, disconnected: true),
        isTrue);
  });

  test('hostSessionEndText names a lost connection on both paths', () {
    expect(hostSessionEndText('lost'), '对方连接中断，会话已结束。');
    expect(hostSessionEndText('ended'), '上一次协助已结束。需要再次协助时，把新配对码给对方。');
    expect(hostSessionEndText(null), '上一次协助已结束。需要再次协助时，把新配对码给对方。');
    expect(hostSessionEndText(''), '上一次协助已结束。需要再次协助时，把新配对码给对方。');
  });

  test('hostBusyForNewRequest refuses only when pending or in session', () {
    expect(hostBusyForNewRequest(hasPending: false, sessionActive: false),
        isFalse);
    expect(
        hostBusyForNewRequest(hasPending: true, sessionActive: false), isTrue);
    expect(
        hostBusyForNewRequest(hasPending: false, sessionActive: true), isTrue);
    expect(
        hostBusyForNewRequest(hasPending: true, sessionActive: true), isTrue);
  });

  test('hostInputPaused drops input under either pause', () {
    expect(hostInputPaused(sensitivePaused: false, captureRevoked: false),
        isFalse);
    expect(
        hostInputPaused(sensitivePaused: true, captureRevoked: false), isTrue);
    expect(
        hostInputPaused(sensitivePaused: false, captureRevoked: true), isTrue);
    expect(
        hostInputPaused(sensitivePaused: true, captureRevoked: true), isTrue);
  });

  test('acceptInputCapable counts any working input path', () {
    expect(
        acceptInputCapable(
            a11y: true, rootStatus: 'notRooted', shizukuStatus: 'notRunning'),
        isTrue);
    expect(
        acceptInputCapable(
            a11y: false, rootStatus: 'authorized', shizukuStatus: 'notRunning'),
        isTrue);
    expect(
        acceptInputCapable(
            a11y: false,
            rootStatus: 'notAuthorized',
            shizukuStatus: 'authorized'),
        isTrue);
    expect(
        acceptInputCapable(
            a11y: false,
            rootStatus: 'notAuthorized',
            shizukuStatus: 'notAuthorized'),
        isFalse);
    expect(
        acceptInputCapable(
            a11y: false,
            rootStatus: 'unavailable',
            shizukuStatus: 'unavailable'),
        isFalse);
  });

  test('hostInputStatusText names the working path, tiers in route order', () {
    expect(
        hostInputStatusText(
            a11y: true, rootStatus: 'authorized', shizukuStatus: 'authorized'),
        '无障碍已开启，对方可操作。');
    expect(
        hostInputStatusText(
            a11y: false, rootStatus: 'authorized', shizukuStatus: 'authorized'),
        '无障碍未开启，但对方可经 Root 操作。');
    expect(
        hostInputStatusText(
            a11y: false,
            rootStatus: 'notAuthorized',
            shizukuStatus: 'authorized'),
        '无障碍未开启，但对方可经 Shizuku 操作。');
    expect(
        hostInputStatusText(
            a11y: false,
            rootStatus: 'notRooted',
            shizukuStatus: 'notAuthorized'),
        '无障碍未开启，对方只能看。');
  });

  test('resolveDiscoveredAddress finds the freshest address by name', () {
    final devices = <Map<String, dynamic>>[
      {'name': 'TuxunAssist-小明的手机', 'host': '192.168.1.20'},
      {'name': 'TuxunAssist-平板', 'host': '192.168.1.21'},
      {'name': '无前缀设备', 'host': '192.168.1.22'},
    ];
    expect(resolveDiscoveredAddress(devices, '小明的手机'), '192.168.1.20');
    expect(resolveDiscoveredAddress(devices, '无前缀设备'), '192.168.1.22');
    expect(resolveDiscoveredAddress(devices, '不存在的设备'), isNull);
    // A renamed-on-conflict service never matches the plain name.
    final renamed = <Map<String, dynamic>>[
      {'name': 'TuxunAssist-小明的手机 (2)', 'host': '192.168.1.30'},
    ];
    expect(resolveDiscoveredAddress(renamed, '小明的手机'), isNull);
    // An entry without a usable host is skipped, not returned.
    final noHost = <Map<String, dynamic>>[
      {'name': 'TuxunAssist-小明的手机', 'host': ''},
    ];
    expect(resolveDiscoveredAddress(noHost, '小明的手机'), isNull);
    expect(discoveryDisplayName('TuxunAssist-小明的手机'), '小明的手机');
    expect(discoveryDisplayName('其他名字'), '其他名字');
  });

  test('hostRejectStatusText names a vanished requester, else waits', () {
    expect(hostRejectStatusText(peerGone: true), '对方已取消连接。');
    expect(hostRejectStatusText(peerGone: false), '把码给对方，等对方连接。');
  });

  test('controllerDisplayName prefers the accept-reported name', () {
    expect(controllerDisplayName('小明的手机', '发现的名字'), '小明的手机');
    expect(controllerDisplayName('  小明的手机  ', null), '小明的手机');
    expect(controllerDisplayName(null, '发现的名字'), '发现的名字');
    expect(controllerDisplayName('', '发现的名字'), '发现的名字');
    expect(controllerDisplayName('   ', null), '对方设备');
    expect(controllerDisplayName(null, null), '对方设备');
    expect(controllerDisplayName(null, ''), '对方设备');
  });

  test('parsePairingQr accepts only a real pairing payload', () {
    final ok =
        parsePairingQr('{"ip":"192.168.1.8","port":47810,"code":"123456"}');
    expect(ok, isNotNull);
    expect(ok!.ip, '192.168.1.8');
    expect(ok.code, '123456');
    // Foreign JSON objects: fields missing or empty.
    expect(parsePairingQr('{}'), isNull);
    expect(parsePairingQr('{"ip":"192.168.1.8"}'), isNull);
    expect(parsePairingQr('{"code":"123456"}'), isNull);
    expect(parsePairingQr('{"ip":"","code":"123456"}'), isNull);
    // Code must be exactly 6 digits.
    expect(parsePairingQr('{"ip":"192.168.1.8","code":"12345"}'), isNull);
    expect(parsePairingQr('{"ip":"192.168.1.8","code":"1234567"}'), isNull);
    expect(parsePairingQr('{"ip":"192.168.1.8","code":"12345a"}'), isNull);
    // Not a JSON object at all.
    expect(parsePairingQr('[1,2]'), isNull);
    expect(parsePairingQr('"123456"'), isNull);
    expect(parsePairingQr('hello'), isNull);
    // Right keys, wrong types (v0.6.130): null, never a throw.
    expect(parsePairingQr('{"ip":123,"code":"123456"}'), isNull);
    expect(parsePairingQr('{"ip":"192.168.1.8","code":123456}'), isNull);
    expect(parsePairingQr('{"ip":null,"code":"123456"}'), isNull);
    expect(parsePairingQr('{"ip":"192.168.1.8","code":null}'), isNull);
    // The port is carried but deliberately not read (both ends
    // share the sessionPort constant): missing or odd-shaped
    // ports still parse, exactly like unknown extra fields.
    expect(parsePairingQr('{"ip":"192.168.1.8","code":"123456"}'), isNotNull);
    expect(
        parsePairingQr('{"ip":"192.168.1.8","port":"47810","code":"123456"}'),
        isNotNull);
    expect(
        parsePairingQr(
            '{"ip":"192.168.1.8","port":47810,"code":"123456","v":2}'),
        isNotNull);
  });

  test('parsePairingQr roundtrips the producer payload shape', () {
    // The exact map HostPage._qrData encodes (v0.6.130).
    final raw = jsonEncode(<String, dynamic>{
      'ip': '192.168.1.8',
      'port': sessionPort,
      'code': '654321',
    });
    final parsed = parsePairingQr(raw);
    expect(parsed, isNotNull);
    expect(parsed!.ip, '192.168.1.8');
    expect(parsed.code, '654321');
    // The producer's not-ready shapes (empty ip / empty code)
    // are not valid payloads.
    expect(
        parsePairingQr(jsonEncode(<String, dynamic>{
          'ip': '',
          'port': sessionPort,
          'code': '654321',
        })),
        isNull);
    expect(
        parsePairingQr(jsonEncode(<String, dynamic>{
          'ip': '192.168.1.8',
          'port': sessionPort,
          'code': '',
        })),
        isNull);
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

  test('nsdSelfHosting covers every live host state incl. failedFinal', () {
    // The self-check card stays up while this device is
    // hosting in any form (v0.6.114) — crucially also in
    // the v0.6.29 terminal state, whose line inside the
    // card was unreachable before.
    expect(nsdSelfHosting('registered'), isTrue);
    expect(nsdSelfHosting('registering'), isTrue);
    expect(nsdSelfHosting('failed'), isTrue);
    expect(nsdSelfHosting('failedFinal'), isTrue);
    // Never hosted / host stopped / unrelated values:
    // no card.
    expect(nsdSelfHosting('idle'), isFalse);
    expect(nsdSelfHosting('searching'), isFalse);
    expect(nsdSelfHosting(''), isFalse);
    expect(nsdSelfHosting(null), isFalse);
    expect(nsdSelfHosting(3), isFalse);
  });

  group('b64/unb64', () {
    test('known vector, empty input and full-range roundtrip', () {
      expect(b64(Uint8List.fromList('hello'.codeUnits)), 'aGVsbG8=');
      expect(unb64('aGVsbG8='), 'hello'.codeUnits);
      expect(b64(Uint8List(0)), '');
      final bytes = Uint8List.fromList(List<int>.generate(256, (i) => i));
      expect(unb64(b64(bytes)), bytes);
    });
  });
}

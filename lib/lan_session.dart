import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:characters/characters.dart';

import 'native_bridge.dart';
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
///   host -> joiner : {"t":"accept","pub":<base64 public key>,
///                     "a11y":<bool>,"name":<host device name>} or
///                    {"t":"reject","why":"code"|"user"|"locked"|"expired"|"used"|"busy"}
///   The "a11y" field means "the host currently has a working
///   input path" (v0.6.59): accessibility on, or the Root /
///   Shizuku tier authorized — the tiers inject even with
///   accessibility off, so reporting accessibility alone would
///   falsely claim input cannot land. The name is kept for
///   wire compatibility with older builds.
/// After accept, both sides derive the session key via X25519 (Rust core)
/// and every later payload is nonce||ciphertext of a UTF-8 JSON message:
///   {"t":"frame","seq":n,"w":w,"h":h,"jpg":<base64 jpeg>}  host -> joiner
///   {"t":"tap","x":0..1,"y":0..1}                          joiner -> host
///   {"t":"swipe","x1":..,"y1":..,"x2":..,"y2":..,"ms":300} joiner -> host
///   {"t":"bye"}                                            either side
///   {"t":"ping"} / {"t":"pong"}                            heartbeat, 3 s
///   {"t":"key","key":"back"|"home"|"recents"}              joiner -> host
///   {"t":"keyResult","ok":bool}                            host -> joiner
///   {"t":"text","text":<string, max 500 chars>}             either side
///   {"t":"fileOffer","name":s,"size":n} ->                 either side,
///   {"t":"fileAnswer","ok":bool} ->                        offer/answer/
///   {"t":"fileData","name":s,"data":<base64>}              data handshake
///   {"t":"stats","fps":<double>}                           joiner -> host
///   {"t":"sensitive","on":bool}                            host -> joiner
///   {"t":"capturePaused","on":bool}                        host -> joiner
/// After an accepted session drops, the joiner may reconnect within
/// 30 s with {"t":"resume","fp":<session key fingerprint>} as the first
/// frame; the host only accepts it when the fingerprint matches the
/// just-ended session, then both sides keep using the same key. The
/// resume answer is {"t":"accept","resume":true,"a11y":<bool>} —
/// the input-path state is re-read and re-reported on every leg
/// (v0.6.59), because the host may have toggled it during the break;
/// hosts older than v0.6.59 omit the field and the joiner keeps the
/// value from the first accept. A resume that arrives while another
/// session is already running is refused at once with
/// {"t":"reject","why":"busy"} (v0.6.72, checked before the guard so
/// it costs no resume count); the joiner treats it like any other
/// refusal — it keeps retrying until its own 30 s deadline and then
/// ends as peer-gone.
/// The host closes a socket it has terminally answered (every reject
/// and every handshake bail destroys the channel after the answer
/// flushes), and a socket that never sends a hello/resume first
/// frame is reaped after [kHandshakeTimeout] — a listener must not
/// hold silent connections forever (v0.6.79).
const int sessionPort = 47810;

/// How long an accepted socket may take to send its first frame
/// (hello or resume) before the host destroys it (v0.6.79). Both
/// legitimate peers send their first frame immediately after
/// connecting, so this only reaps silent sockets; a request that
/// HAS greeted and is waiting for the user's decision is not on
/// this clock (its lifecycle is the decision / peer-gone /
/// page-dispose settlement).
const Duration kHandshakeTimeout = Duration(seconds: 30);

/// Max size of one in-session file transfer (v0.4.8). The frame cap in
/// [FrameChannel] is 8 MiB; a 4 MiB file base64-encodes to ~5.5 MiB,
/// comfortably inside it even after JSON + encryption overhead.
const int kMaxFileBytes = 4 * 1024 * 1024;

String b64(Uint8List bytes) => base64Encode(bytes);
Uint8List unb64(String s) => base64Decode(s);

/// '512 B' / '23.0 KB' / '3.2 MB' for transfer dialogs and cards.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// The size the received-file card should show (v0.6.87): the
/// actual decoded byte count of the payload that arrived, not
/// the size the offer declared. A conforming sender declares
/// the true size, so the two agree; a mismatched peer's card
/// now tells the truth about what actually landed on disk.
/// An undecodable payload falls back to the declared size —
/// the save path refuses those anyway, so this only ever
/// matters as belt-and-braces.
int receivedFileDisplaySize(String base64Data, int declaredSize) {
  try {
    return base64Decode(base64Data).length;
  } on FormatException {
    return declaredSize;
  }
}

/// True when an arriving fileData payload is exactly the file
/// the offer declared (v0.6.145): the receiver's 接收 tap
/// confirms the offered name and size, so the payload that
/// lands must decode to precisely [expectedSize] bytes — a
/// different size (or an undecodable payload) is not what was
/// confirmed and is refused before anything is saved. A
/// conforming sender offers and sends the same bytes, so the
/// check never fires on a legitimate transfer.
bool fileDataMatchesOffer(String base64Data, int expectedSize) {
  try {
    return base64Decode(base64Data).length == expectedSize;
  } on FormatException {
    return false;
  }
}

/// True when [host] consists only of digits and dots yet is
/// not a valid IPv4 address (v0.6.15) — almost certainly a
/// mistyped IP. Hostnames (letters) and valid IPs return
/// false, so the connect flow only short-circuits the
/// hopeless case instead of waiting out a connect timeout.
bool looksLikeBrokenIpv4(String host) {
  if (host.isEmpty) return false;
  if (!RegExp(r'^[0-9.]+$').hasMatch(host)) return false;
  final parts = host.split('.');
  if (parts.length != 4) return true;
  for (final p in parts) {
    if (p.isEmpty || p.length > 3) return true;
    final n = int.tryParse(p);
    if (n == null || n > 255) return true;
  }
  return false;
}

/// Controller status line while auto-reconnect runs (v0.6.24):
/// the 30-second resume window counts down, so the user can
/// see how long the app will keep trying before giving up.
/// Unknown or past-the-deadline values fall back to the plain
/// line (the status flips to "gone" right after anyway).
String reconnectStatusText(int? secondsLeft) {
  if (secondsLeft == null || secondsLeft < 0) {
    return '连接中断，正在重连…';
  }
  return '连接中断，正在重连…（还剩 $secondsLeft 秒）';
}

/// One dimension (width or height) of an incoming frame message
/// (v0.6.107). The controller's resolution badge and letterbox
/// gesture mapping both derive from these two values, so only a
/// positive number is believable: a zero or negative dimension
/// from a buggy or foreign host keeps the last good size instead
/// of overwriting it. The pre-v0.6.107 rule only fell back on
/// null, which let a literal 0 poison the aspect (badge hidden,
/// mapping squeezed to the 9/16 fallback) for as long as the
/// peer kept sending it.
int frameDimOr(num? v, int prev) {
  final n = v?.toInt() ?? 0;
  return n > 0 ? n : prev;
}

/// Total string reader for a wire message field (v0.6.132):
/// the value only when it really is a String, null for a
/// missing key or a wrong-typed value. The wire producer is
/// a FOREIGN build — a buggy or modified peer — so wrong
/// types are genuinely reachable here, unlike the same-APK
/// bridge maps and their bridgeMapString twin (v0.6.131);
/// the pair is kept separate because the two trust domains
/// may evolve apart (the tap/swipe coordinate reads, for
/// one, deliberately stay cast-and-drop: a wrong-typed
/// coordinate must never degrade to 0, which would inject
/// a tap at the corner). Use this where a cast's throw
/// would lose more than the bad field itself — a sibling
/// field, a reply, or state already mutated. Truth table
/// pinned by unit tests.
String? msgString(Map<String, dynamic> msg, String key) {
  final v = msg[key];
  return v is String ? v : null;
}

/// Total numeric reader for a wire message field
/// (v0.6.132), twin of [msgString]: any num passes, a
/// missing key or a wrong-typed value reads as null, so
/// the caller's own guard (frameDimOr, say) decides what
/// an unbelievable value means.
num? msgNum(Map<String, dynamic> msg, String key) {
  final v = msg[key];
  return v is num ? v : null;
}

/// Total int reader for a wire message field (v0.6.132),
/// twin of [msgString]: any num converts, a missing key
/// or a wrong-typed value reads as 0 — the fallback the
/// file-offer size check already applies to a missing
/// size, so a wrong-typed size takes the same immediate-
/// refusal path instead of a silent drop.
int msgInt(Map<String, dynamic> msg, String key) {
  final v = msg[key];
  return v is num ? v.toInt() : 0;
}

/// Whether the controller session page's liveness machinery
/// stands down (v0.6.110): the user ended the session, the
/// peer is gone (its bye, or the resume window ran out), or
/// a reconnect is already in flight. The 3 s heartbeat and
/// the 1 s watchdog must stand down in exactly the same
/// states — before v0.6.110 each carried its own hand-written
/// copy of this condition, identical but free to drift.
bool livenessStandDown({
  required bool reconnecting,
  required bool peerGone,
  required bool disconnected,
}) =>
    reconnecting || peerGone || disconnected;

/// Join-page connect failure copy (v0.6.70; extracted as
/// a pure function in v0.6.90 so the truth table is
/// pinned by tests). Classification is by error TYPE
/// plus the phase the attempt died in, never by error
/// text: a timeout while awaiting the host's decision
/// proves the phones reached each other — the host
/// simply did not answer — and a reply stream that
/// closes empty in that phase means the host went away
/// mid-decision. The connect phase (before the hello
/// went out) used to keep one generic reachability text
/// for every death; since v0.6.353 it triages by the
/// SocketException's OS error code (a typed value, never
/// the message text): 111 refused means nothing is
/// listening on the far end, 110 timed out means the
/// network black-holed the attempt, 101/113 unreachable
/// means the address is stale or the phones are not on
/// the same network. Anything else keeps the generic
/// text, so a code this table does not know degrades to
/// the old wording instead of a wrong one.
String connectFailureText({
  required bool isTimeout,
  required bool isStreamClosed,
  required bool awaitingDecision,
  int? connectErrorCode,
}) {
  if (awaitingDecision && isTimeout) {
    return '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。';
  }
  if (awaitingDecision && isStreamClosed) {
    return '对方已断开连接。';
  }
  if (!awaitingDecision) {
    if (connectErrorCode == 111) {
      return '对方那台手机没在监听：它可能已经离开了“请求协助”页面，或者那页的监听没起来。让对方回到那页、看一眼有没有报监听没启动，再试一次。';
    }
    if (connectErrorCode == 110) {
      return '连接超时：网络把连接拦住了。先确认两台手机连的是同一个 Wi-Fi（别一个 2.4G、一个 5G，也别一台走了移动数据），再让对方回到“请求协助”页重试。';
    }
    if (connectErrorCode == 101 || connectErrorCode == 113) {
      return '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。';
    }
  }
  return '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。';
}

/// The last join-page connect failure kind (v0.6.353),
/// process-memory only: the diagnostics snapshot reads
/// it, so a failure stays readable after the message
/// line scrolled away. Only the kind is kept — never a
/// peer name, address or time — so it stays own-device
/// state like the rest of the snapshot.
class LastConnectFailure {
  static String? label;

  static void record({
    required bool awaitingDecision,
    required bool isTimeout,
    required bool isStreamClosed,
    required int? connectErrorCode,
  }) {
    if (awaitingDecision && isTimeout) {
      label = '对方没回应';
    } else if (awaitingDecision && isStreamClosed) {
      label = '对方已断开';
    } else if (connectErrorCode == 111) {
      label = '拒连（111）';
    } else if (connectErrorCode == 110) {
      label = '超时（110）';
    } else if (connectErrorCode == 101 || connectErrorCode == 113) {
      label = '找不到对方';
    } else {
      label = '原因不明';
    }
  }
}

/// Parse a scanned pairing QR payload (v0.6.50). Returns the
/// (ip, code) pair only when the payload really is one of
/// ours: a JSON object with a non-empty ip and a code of
/// exactly 6 digits. Anything else — foreign JSON, missing
/// or empty fields, fields of the wrong type, plain text —
/// is null, so the caller can say 'not ours' without
/// touching the form fields (the old check only asked "does
/// it decode as a Map" and happily cleared both fields for
/// a foreign QR). The field reads are type checks, not
/// casts (v0.6.130): a cast would throw outside the decode
/// try/catch on a wrong-typed field and break the null
/// contract for exactly the foreign-QR class this guards.
({String ip, String code})? parsePairingQr(String raw) {
  Object? data;
  try {
    data = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (data is! Map<String, dynamic>) return null;
  final ipValue = data['ip'];
  final codeValue = data['code'];
  if (ipValue is! String || codeValue is! String) return null;
  final ip = ipValue;
  final code = codeValue;
  if (ip.isEmpty || code.length != 6) return null;
  if (!code.codeUnits.every((u) => u >= 0x30 && u <= 0x39)) return null;
  return (ip: ip, code: code);
}

/// The name the controller shows for the host (v0.6.51). The
/// name the host reports about itself in the accept (fresh at
/// consent time, same effective name as discovery/hello) wins
/// over the name remembered from picking the device in a list;
/// with neither — an old host, a manual connect — the generic
/// placeholder stands, exactly as before the field existed.
String controllerDisplayName(String? acceptName, String? pickedName) {
  final reported = (acceptName ?? '').trim();
  if (reported.isNotEmpty) return reported;
  if (pickedName != null && pickedName.isNotEmpty) return pickedName;
  return '对方设备';
}

/// The display name for an NSD service name (v0.6.61):
/// services are registered as 'TuxunAssist-<effective name>'
/// and the UI speaks of the effective name alone. One
/// implementation for the pick handler (which stores it as
/// the picked name) and the reconnect resolver below.
String discoveryDisplayName(String serviceName) {
  const prefix = 'TuxunAssist-';
  return serviceName.startsWith(prefix)
      ? serviceName.substring(prefix.length)
      : serviceName;
}

/// The current address of the device whose discovery
/// display name equals [pickedName], from the live
/// discovery list (v0.6.61), or null when it is not there.
/// NSD renames on conflict (the renamed service's display
/// name gains a suffix and simply never matches), so a
/// miss is safe: the caller keeps the address it had.
String? resolveDiscoveredAddress(
    Iterable<Map<String, dynamic>> devices, String pickedName) {
  for (final d in devices) {
    if (discoveryDisplayName(bridgeMapString(d, 'name') ?? '') == pickedName) {
      final host = bridgeMapString(d, 'host');
      if (host != null && host.isNotEmpty) return host;
    }
  }
  return null;
}

/// When a discovery 'found' event should rewrite the join
/// page's address field with the event's address
/// (v0.6.112): only for the device the user picked
/// (matched by discovery display name, the resolver's own
/// rule), only while no connect attempt is in flight (the
/// form freezes then, v0.6.55), and only when the event
/// actually carries a different address. Returns the
/// address to fill, or null to leave the field alone. A
/// manual edit clears the picked name, so anything the
/// user typed themselves can never match and is never
/// overwritten; a same-address re-resolution is a no-op,
/// so the field is never churned under the user's hands.
String? pickedAddressFollow({
  required bool connecting,
  required String? pickedName,
  required String eventName,
  required String? eventHost,
  required String fieldText,
}) {
  if (connecting || pickedName == null) return null;
  if (eventHost == null || eventHost.isEmpty || eventHost == fieldText) {
    return null;
  }
  if (discoveryDisplayName(eventName) != pickedName) return null;
  return eventHost;
}

/// Join-page discovery status line (v0.6.29). The bridge
/// retries a failed discovery a bounded number of times and
/// then settles into 'failedFinal'; the line must stop
/// claiming it is retrying once that happens, and point at
/// the manual restart instead.
String discoveryStatusText(String? state, Object? error, int foundCount) {
  if (state == 'failed') {
    return '搜索失败（错误 $error），正在重试…';
  }
  if (state == 'failedFinal') {
    return '搜索失败（错误 $error），已停止重试，点「重新搜索」再试。';
  }
  return '正在搜索 · 已发现 $foundCount 台';
}

/// Whether the join page shows its 本机自检 card
/// (v0.6.114): the card exists to report this device's
/// own broadcast state while it is also acting as a
/// host, so it stays up for every live host state —
/// including the v0.6.29 terminal 'failedFinal', whose
/// line inside the card ('广播：失败，已停止重试') was
/// unreachable while this predicate still enumerated
/// only the pre-v0.6.29 states. 'idle' (never hosted,
/// or host stopped) and anything unknown keep the
/// card hidden.
bool nsdSelfHosting(Object? hostState) =>
    hostState == 'registered' ||
    hostState == 'registering' ||
    hostState == 'failed' ||
    hostState == 'failedFinal';

/// Host-page broadcast status line (extracted as a pure
/// function in v0.6.92, twin of [discoveryStatusText]):
/// 'failed' still has retries coming, 'failedFinal' is
/// the terminal state (v0.6.29) whose copy names the
/// manual way back. A missing IP while registered shows
/// the ellipsis rather than a stale or empty address.
String hostBroadcastText(String? state, Object? error, String? ip) {
  switch (state) {
    case 'registered':
      return '广播中 · 本机 IP ${ip ?? '…'}';
    case 'registering':
      return '正在开启广播…';
    case 'failed':
      return '广播失败（错误 $error），正在重试…';
    case 'failedFinal':
      return '广播失败（错误 $error），已停止重试，可点「重新广播」再试。';
    default:
      return '广播未开启';
  }
}

/// Join-page empty-device line (v0.6.29): mirrors the
/// discovery state instead of always claiming a search is
/// running.
String discoveryEmptyText(String? state) {
  if (state == 'failed') {
    return '搜索失败，正在自动重试，也可在下面填地址。';
  }
  if (state == 'failedFinal') {
    return '自动搜索已停止，也可在下面填地址。';
  }
  return '正在搜索附近设备，也可在下面填地址。';
}

/// Host-page status line after a session page pops
/// (v0.6.33). Both entry paths (fresh pairing and resume)
/// share this picker: a heartbeat-lost end says so, every
/// other end (peer said bye, local stop, null result) gets
/// the plain line that points at the fresh code on screen.
/// Before v0.6.33 the resume path dropped the pop result
/// and always showed the plain line, hiding a second drop.
String hostSessionEndText(String? result) {
  if (result == 'lost') {
    return '对方连接中断，会话已结束。';
  }
  return '上一次协助已结束。需要再次协助时，把新配对码给对方。';
}

/// Whether a newly verified join request must be refused
/// because the host is already busy: a request is waiting
/// for the user's decision, or a session page is up. The
/// refusal uses the plain 'user' reason — the requester
/// learns nothing beyond "not accepted" (v0.6.40). This
/// is only consulted after the pairing code verifies, so
/// wrong-code counting and the lock behave as before.
bool hostBusyForNewRequest({
  required bool hasPending,
  required bool sessionActive,
}) =>
    hasPending || sessionActive;

/// Whether the host currently has ANY working input path,
/// which is what the accept's 'a11y' field reports (v0.6.59):
/// accessibility on, or the Root / Shizuku tier authorized —
/// host dispatch routes Root > Shizuku > accessibility, so a
/// tier lands taps and keys even with accessibility off.
/// Reporting accessibility alone would make the controller
/// claim input cannot work while it actually can.
bool acceptInputCapable({
  required bool a11y,
  required String rootStatus,
  required String shizukuStatus,
}) =>
    a11y || rootStatus == 'authorized' || shizukuStatus == 'authorized';

/// The host page's own status-card line about whether the
/// peer can operate (v0.6.60): the same input-capable
/// semantics as the accept field, spelled out. Tier
/// priority matches the dispatch routing (Root > Shizuku >
/// accessibility); only when no path exists may the line
/// say the peer can only watch.
String hostInputStatusText({
  required bool a11y,
  required String rootStatus,
  required String shizukuStatus,
}) {
  if (a11y) return '无障碍已开启，对方可操作。';
  if (rootStatus == 'authorized') return '无障碍未开启，但对方可经 Root 操作。';
  if (shizukuStatus == 'authorized') {
    return '无障碍未开启，但对方可经 Shizuku 操作。';
  }
  return '无障碍未开启，对方只能看。';
}

/// One reason the host's sharing can be paused (v0.6.205):
/// the pause state is a SET of these, and the stream is live
/// only when the set is empty — resuming clears only its own
/// reason, so an owner resume while a sensitive app is still
/// in front correctly stays paused.
enum PauseReason { owner, sensitive, captureRevoked, listed }

/// The current pause-reason set (v0.6.205; the two older
/// reasons date to v0.6.54/v0.6.38; `listed` — the owner's
/// invisible-apps list hit — joined in v0.6.206). Pure
/// composition, unit tested over the combinations.
Set<PauseReason> pauseReasons({
  required bool ownerPaused,
  required bool sensitivePaused,
  required bool captureRevoked,
  bool appHidden = false,
}) =>
    <PauseReason>{
      if (ownerPaused) PauseReason.owner,
      if (sensitivePaused) PauseReason.sensitive,
      if (captureRevoked) PauseReason.captureRevoked,
      if (appHidden) PauseReason.listed,
    };

/// Whether remote input (tap / swipe / key) must be dropped
/// on the host right now (v0.6.54): while sharing is paused —
/// a sensitive app is in the foreground, or the system has
/// revoked capture — the controller is looking at a frozen
/// frame, so its input would land blind on whatever is
/// actually on screen. The frame pump has always stopped
/// sending in these states; input now stops with it.
/// v0.6.205: the owner reason (deliberate pause + the stop
/// menu's open freeze) joins the set. v0.6.206: a hit on the
/// owner's invisible-apps list joins it too.
bool hostInputPaused({
  bool ownerPaused = false,
  required bool sensitivePaused,
  required bool captureRevoked,
  bool appHidden = false,
}) =>
    pauseReasons(
      ownerPaused: ownerPaused,
      sensitivePaused: sensitivePaused,
      captureRevoked: captureRevoked,
      appHidden: appHidden,
    ).isNotEmpty;

/// The host status line after a join request ends without
/// a session (v0.6.42): a requester who vanished while the
/// decision was still open is named as a cancellation; a
/// plain rejection returns to the waiting line.
String hostRejectStatusText({required bool peerGone}) {
  if (peerGone) return '对方已取消连接。';
  return '把码给对方，等对方连接。';
}

/// Cap on a peer-supplied file name's length, in grapheme
/// clusters (v0.6.168). The sanitizer is the one choke point:
/// the name the receiver confirms in the offer dialog, the
/// name the file is saved under and the name the received-
/// file card shows are all this one value (v0.6.145), so a
/// cap here bounds all three surfaces at once. Without it a
/// foreign sender could offer a name long enough to wrap
/// the confirm dialog and the card to any height.
const int kMaxFileNameLength = 100;

/// Strip any path components from a peer-supplied file name
/// and cap its length at [kMaxFileNameLength] graphemes.
String sanitizeFileName(String name) {
  final base = name.replaceAll('\\', '/').split('/').last.trim();
  if (base.isEmpty || base == '.' || base == '..') return 'file';
  final chars = base.characters;
  return chars.length <= kMaxFileNameLength
      ? base
      : chars.take(kMaxFileNameLength).toString();
}

/// Max height of the received-text card's text region, from
/// the viewport height (v0.6.168). The text itself is capped
/// at 500 graphemes, but 500 newlines would otherwise render
/// a card thousands of dp tall — a giant card inside the
/// host page's list, and a hard overflow inside the
/// controller page's non-scrolling column. Past this height
/// the text scrolls inside the card instead.
double receivedTextMaxHeight(double viewportHeight) =>
    (viewportHeight * 0.30).clamp(120.0, 260.0).toDouble();

/// Side length of the big-QR dialog's QR code, from the
/// viewport height (v0.6.168). 208 dp is the dialog's
/// non-QR vertical budget at 1.0 text scale (hint line,
/// countdown line, gaps, content padding, action row,
/// dialog insets): sizing the QR to what remains keeps the
/// whole code on screen in landscape, where the fixed
/// 260 dp side overflowed. Tall portrait screens keep the
/// full 260 dp.
double bigQrSize(double viewportHeight) =>
    (viewportHeight - 208.0).clamp(120.0, 260.0).toDouble();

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

  bool _flushing = false;

  /// True while a previous write has not flushed yet. Frame senders use
  /// this as a backpressure signal: skip new frames instead of queueing
  /// stale ones behind a congested socket.
  bool get congested => _flushing;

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
    try {
      socket.add(<int>[
        (len >> 24) & 0xff,
        (len >> 16) & 0xff,
        (len >> 8) & 0xff,
        len & 0xff,
      ]);
      socket.add(payload);
    } catch (_) {
      // Broken pipe etc.: close the channel so both sides' liveness
      // checks see the failure at once instead of the exception
      // vanishing into an async callback.
      _close();
      return;
    }
    if (!_flushing) {
      _flushing = true;
      socket.flush().then((_) {
        _flushing = false;
      }, onError: (_) {
        _flushing = false;
      });
    }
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
    final enc =
        await crypto.encrypt(Uint8List.fromList(utf8.encode(jsonEncode(msg))));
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

/// Host-side record of the just-ended session, used to accept a
/// short-window resume from the same controller without a new pairing
/// code. The pairing code itself stays single-use; a resume is only
/// possible with the already-derived session key fingerprint, within
/// [windowSeconds], and at most [maxResumes] times.
class ResumeGuard {
  ResumeGuard({
    required this.fingerprint,
    required this.expiresAtUnix,
    this.maxResumes = 3,
  });

  final String fingerprint;
  final int expiresAtUnix;
  final int maxResumes;
  int resumes = 0;

  static const int windowSeconds = 30;

  bool accept(String peerFingerprint, int nowUnix) {
    if (peerFingerprint != fingerprint) return false;
    if (nowUnix > expiresAtUnix) return false;
    if (resumes >= maxResumes) return false;
    resumes += 1;
    return true;
  }
}

/// One incoming join request waiting for the assisted user's decision.
class JoinRequest {
  JoinRequest({
    required this.deviceName,
    required this.peerPublic,
    required this.channel,
    required this.crypto,
    this.remoteAddress = '',
  });

  final String deviceName;
  final Uint8List peerPublic;
  final FrameChannel channel;
  final SessionCrypto crypto;

  /// The requester's source address on the LAN (v0.6.203):
  /// compared against the 扫码报号 visitor the owner marked
  /// as expected, so the consent card can say the request
  /// comes from the phone that just scanned. Display only —
  /// it never feeds a decision.
  final String remoteAddress;
}

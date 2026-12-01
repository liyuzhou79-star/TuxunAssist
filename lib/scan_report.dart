import 'dart:async';
import 'dart:io';
import 'dart:math';

/// 扫码报号 (v0.6.204, user-directed): while the host pairing
/// page is open, a tiny LAN-only HTTP server serves ONE page
/// that tells any phone which scans it — stock camera, no app
/// needed — its own address and short "number" (the IP's last
/// octet). The visit is only a discovery hint: the page can
/// never start or join a session, the pairing code is never
/// in the URL, and the normal code + tap-to-agree flow is
/// untouched. Design card: docs/INTERACTION.md 扫码报号设计.

/// The report page lives one port above the session port.
const int reportPort = 47811;

/// Mints one report token: 16 lowercase hex chars from a
/// secure RNG. A fresh token is minted with every pairing
/// (re)generation; the previous one dies at the same moment.
String mintReportToken() {
  final rng = Random.secure();
  final b = List<int>.generate(8, (_) => rng.nextInt(256));
  return b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
}

/// Exact-match token check. Null/empty on either side fails:
/// a request without the current token learns nothing (404).
bool reportTokenMatches(String? expected, String? provided) {
  if (expected == null || expected.isEmpty) return false;
  if (provided == null || provided.isEmpty) return false;
  return expected == provided;
}

/// The URL the pairing surface's second QR encodes. Built
/// from parts so the pairing code can never slip in: it is
/// simply not a parameter here.
String buildReportUrl(String hostIp, String token) =>
    'http://$hostIp:$reportPort/pair?t=$token';

/// The short "number" of an IPv4 address: its last octet as
/// an int (so 192.168.1.023 reads as 23). Null for anything
/// that is not a well-formed IPv4 address.
int? reportTail(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return null;
  for (final p in parts) {
    if (p.isEmpty || p.length > 3) return null;
    final n = int.tryParse(p);
    if (n == null || n < 0 || n > 255) return null;
  }
  return int.parse(parts[3]);
}

/// JoinPage tail-number completion (v0.6.204): a bare 1–3
/// digit input (0–255) is the host's last octet; complete it
/// with this phone's own first three octets (same subnet is
/// the premise of the whole LAN flow). Anything else —
/// a full IP, a hostname, an out-of-range number, or a
/// missing/invalid own address — returns null and the caller
/// keeps the original input untouched.
String? completeTailAddress(String input, String? ownIp) {
  final t = input.trim();
  if (!RegExp(r'^\d{1,3}$').hasMatch(t)) return null;
  final n = int.parse(t);
  if (n > 255) return null;
  if (ownIp == null || reportTail(ownIp) == null) return null;
  final head = ownIp.split('.').sublist(0, 3).join('.');
  return '$head.$n';
}

/// Visitor-platform split for the report page, from the
/// User-Agent alone. iOS gets the honest view-only line;
/// Android gets the open-in-app button; anything else just
/// sees its number.
bool reportUaIsIos(String ua) =>
    ua.contains('iPhone') || ua.contains('iPad') || ua.contains('iPod');
bool reportUaIsAndroid(String ua) => ua.contains('Android');

/// The deep link the Android visitor page offers: lands on
/// the join page with the host address prefilled. It carries
/// NO pairing code and cannot auto-connect (design card).
String buildJoinDeepLink(String hostIp, int port) =>
    'tuxunassist://join?ip=$hostIp&port=$port';

/// Validates a pending join link handed over the bridge:
/// returns the host IPv4 to prefill, or null to drop the
/// link whole. The port is informational only — the app
/// speaks exactly one session port and never dials another.
String? joinLinkIp(Map<dynamic, dynamic>? link) {
  if (link == null) return null;
  final ip = link['ip'];
  if (ip is! String) return null;
  if (reportTail(ip) == null) return null;
  return ip;
}

/// The visitor page itself: plain HTML, no scripts, no form,
/// nothing uploaded. Everything on it derives from the
/// visitor's own connection (its source address) and the
/// host's address — no request input is ever echoed back.
String buildReportPage({
  required String visitorIp,
  required String userAgent,
  required String hostIp,
  required int sessionPort,
}) {
  final tail = reportTail(visitorIp);
  final number = tail == null ? '?' : '$tail';
  final ios = reportUaIsIos(userAgent);
  final android = reportUaIsAndroid(userAgent);
  final extra = StringBuffer();
  if (ios) {
    extra.writeln(
        '<p class="note">iPhone 暂时只能查看号码，还不能被协助（需要安卓版 TuxunAssist）。</p>');
  } else if (android) {
    extra.writeln(
        '<p><a class="btn" href="${buildJoinDeepLink(hostIp, sessionPort)}">在 TuxunAssist 中打开</a></p>');
  }
  return '<!DOCTYPE html>\n'
      '<html lang="zh-CN"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>你的号码</title><style>'
      'body{font-family:sans-serif;margin:0;padding:32px 20px;text-align:center;'
      'background:#f6f2fb;color:#1d1b20}'
      '.num{font-size:96px;font-weight:700;line-height:1.1;margin:12px 0}'
      '.ip{font-size:28px;margin:8px 0 20px}'
      '.tip{font-size:18px}'
      '.note{font-size:16px;color:#625b71;margin-top:24px}'
      '.btn{display:inline-block;margin-top:16px;padding:14px 22px;border-radius:24px;'
      'background:#6750a4;color:#fff;font-size:18px;text-decoration:none}'
      '</style></head><body>'
      '<div class="tip">你的号码</div>'
      '<div class="num">$number</div>'
      '<div class="ip">$visitorIp</div>'
      '<p class="tip">把这个号码告诉对方。</p>'
      '$extra'
      '</body></html>';
}

/// The report server. Owned by the host pairing page: start
/// when the page's pairing is live, stop on dispose — no
/// background listener ever outlives the page (the v0.6.88
/// ghost-listener audit applies to this socket too).
class ScanReportServer {
  HttpServer? _server;

  bool get running => _server != null;

  /// Binds to the phone's LAN address only (never anyIPv4:
  /// the page has no business on other interfaces) and
  /// serves the one route. [onVisit] fires with the visitor's
  /// source address on every valid-token page load. Returns
  /// false when the bind fails; the caller shows the
  /// unavailable line and the pairing flow carries on.
  Future<bool> start({
    required String bindIp,
    required String Function() token,
    required String Function() hostIp,
    required int sessionPort,
    required void Function(String visitorIp) onVisit,
  }) async {
    await stop();
    final addr = InternetAddress.tryParse(bindIp);
    if (addr == null) return false;
    try {
      final server = await HttpServer.bind(addr, reportPort);
      _server = server;
      server.listen((req) async {
        try {
          final uri = req.requestedUri;
          if (req.method != 'GET' ||
              uri.path != '/pair' ||
              !reportTokenMatches(token(), uri.queryParameters['t'])) {
            req.response.statusCode = HttpStatus.notFound;
            await req.response.close();
            return;
          }
          final visitorIp = req.connectionInfo?.remoteAddress.address ?? '';
          onVisit(visitorIp);
          final html = buildReportPage(
            visitorIp: visitorIp,
            userAgent: req.headers.value('user-agent') ?? '',
            hostIp: hostIp(),
            sessionPort: sessionPort,
          );
          req.response.headers.contentType =
              ContentType('text', 'html', charset: 'utf-8');
          req.response.write(html);
          await req.response.close();
        } catch (_) {
          // One bad request must never take the server down.
          try {
            await req.response.close();
          } catch (_) {}
        }
      }, onError: (_, __) {});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    final s = _server;
    _server = null;
    if (s != null) {
      try {
        await s.close(force: true);
      } catch (_) {}
    }
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/scan_report.dart';

/// 扫码报号 pure-logic pins (v0.6.204): tail completion,
/// token checks, URL assembly (the pairing code can never
/// appear in it), and the visitor page's three UA faces.
void main() {
  group('completeTailAddress', () {
    test('bare tail completes with the own subnet', () {
      expect(completeTailAddress('23', '192.168.1.5'), '192.168.1.23');
      expect(completeTailAddress('0', '10.0.0.9'), '10.0.0.0');
      expect(completeTailAddress('255', '172.16.8.2'), '172.16.8.255');
      expect(completeTailAddress(' 7 ', '192.168.0.2'), '192.168.0.7');
    });

    test('out-of-range and malformed tails do not complete', () {
      expect(completeTailAddress('256', '192.168.1.5'), isNull);
      expect(completeTailAddress('1234', '192.168.1.5'), isNull);
      expect(completeTailAddress('', '192.168.1.5'), isNull);
      expect(completeTailAddress('2a', '192.168.1.5'), isNull);
      expect(completeTailAddress('-1', '192.168.1.5'), isNull);
    });

    test('a full IP or hostname is never rewritten', () {
      expect(completeTailAddress('192.168.1.23', '192.168.1.5'), isNull);
      expect(completeTailAddress('phone.local', '192.168.1.5'), isNull);
    });

    test('no own address, no completion', () {
      expect(completeTailAddress('23', null), isNull);
      expect(completeTailAddress('23', ''), isNull);
      expect(completeTailAddress('23', 'not-an-ip'), isNull);
    });
  });

  group('reportTail', () {
    test('extracts the last octet as a number', () {
      expect(reportTail('192.168.1.23'), 23);
      expect(reportTail('10.0.0.255'), 255);
      expect(reportTail('192.168.001.7'), 7);
    });

    test('rejects non-IPv4 shapes', () {
      expect(reportTail('192.168.1'), isNull);
      expect(reportTail('192.168.1.256'), isNull);
      expect(reportTail(''), isNull);
      expect(reportTail('::1'), isNull);
    });
  });

  group('token', () {
    test('minted tokens are 16 lowercase hex chars', () {
      for (var i = 0; i < 20; i++) {
        expect(mintReportToken(), matches(RegExp(r'^[0-9a-f]{16}$')));
      }
    });

    test('matching is exact and null-safe', () {
      expect(reportTokenMatches('abc123', 'abc123'), isTrue);
      expect(reportTokenMatches('abc123', 'abc124'), isFalse);
      expect(reportTokenMatches('abc123', null), isFalse);
      expect(reportTokenMatches(null, 'abc123'), isFalse);
      expect(reportTokenMatches('', ''), isFalse);
    });
  });

  group('buildReportUrl', () {
    test('carries ip, port and token — and nothing else', () {
      final url = buildReportUrl('192.168.1.5', 'deadbeef00112233');
      expect(url, 'http://192.168.1.5:47811/pair?t=deadbeef00112233');
      // The pairing code is a 6-digit secret; the URL format
      // has no slot for it (no code parameter exists at all).
      expect(url.contains('code'), isFalse);
    });
  });

  group('joinLinkIp', () {
    test('accepts a well-formed IPv4 from the bridge map', () {
      expect(joinLinkIp(<String, dynamic>{'ip': '192.168.1.5', 'port': 47810}),
          '192.168.1.5');
      // Port is informational: an odd one does not kill the link.
      expect(joinLinkIp(<String, dynamic>{'ip': '10.0.0.2', 'port': 9999}),
          '10.0.0.2');
    });

    test('drops malformed links whole', () {
      expect(joinLinkIp(null), isNull);
      expect(joinLinkIp(<String, dynamic>{}), isNull);
      expect(joinLinkIp(<String, dynamic>{'ip': 'not-an-ip'}), isNull);
      expect(joinLinkIp(<String, dynamic>{'ip': '192.168.1.256'}), isNull);
      expect(joinLinkIp(<String, dynamic>{'ip': 42}), isNull);
    });
  });

  group('buildReportPage', () {
    const ip = '192.168.1.23';

    test('shows the visitor their number and full address', () {
      final html = buildReportPage(
        visitorIp: ip,
        userAgent: 'Mozilla/5.0 (Linux; Android 14)',
        hostIp: '192.168.1.5',
        sessionPort: 47810,
      );
      expect(html.contains('>23<'), isTrue);
      expect(html.contains(ip), isTrue);
      expect(html.contains('把这个号码告诉对方'), isTrue);
      // No scripts, ever: the page is display-only.
      expect(html.contains('<script'), isFalse);
    });

    test('Android visitors get the open-in-app deep link', () {
      final html = buildReportPage(
        visitorIp: ip,
        userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 8)',
        hostIp: '192.168.1.5',
        sessionPort: 47810,
      );
      expect(
          html.contains('tuxunassist://join?ip=192.168.1.5&port=47810'),
          isTrue);
      expect(html.contains('在 TuxunAssist 中打开'), isTrue);
      expect(html.contains('iPhone 暂时只能查看号码'), isFalse);
    });

    test('iPhone visitors get the honest view-only line, no button', () {
      final html = buildReportPage(
        visitorIp: ip,
        userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)',
        hostIp: '192.168.1.5',
        sessionPort: 47810,
      );
      expect(html.contains('iPhone 暂时只能查看号码，还不能被协助'), isTrue);
      expect(html.contains('tuxunassist://'), isFalse);
    });

    test('other visitors see just the number', () {
      final html = buildReportPage(
        visitorIp: ip,
        userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
        hostIp: '192.168.1.5',
        sessionPort: 47810,
      );
      expect(html.contains('>23<'), isTrue);
      expect(html.contains('tuxunassist://'), isFalse);
      expect(html.contains('iPhone 暂时只能查看号码'), isFalse);
    });
  });
}

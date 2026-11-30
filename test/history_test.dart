import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tuxunassist/history.dart';

void main() {
  group('RecentDevices.upsert', () {
    RecentDevice dev(String host, int at, [String name = '手机']) =>
        RecentDevice(name: name, host: host, lastConnectedUnix: at);

    test('newest first, same host replaced not duplicated', () {
      var list = RecentDevices.upsert(<RecentDevice>[], dev('1.1.1.1', 10));
      list = RecentDevices.upsert(list, dev('2.2.2.2', 20));
      list = RecentDevices.upsert(list, dev('1.1.1.1', 30, '新名字'));
      expect(list.length, 2);
      expect(list.first.host, '1.1.1.1');
      expect(list.first.name, '新名字');
      expect(list.first.lastConnectedUnix, 30);
    });

    test('caps at maxEntries', () {
      var list = <RecentDevice>[];
      for (var i = 0; i < 12; i++) {
        list = RecentDevices.upsert(list, dev('10.0.0.$i', i));
      }
      expect(list.length, RecentDevices.maxEntries);
      expect(list.first.host, '10.0.0.11');
    });
  });

  group('RecentDevices.without', () {
    test('removes only the matching host, keeps order and aliases', () {
      final list = <RecentDevice>[
        const RecentDevice(
            name: 'A', host: '1.1.1.1', lastConnectedUnix: 3, alias: '甲'),
        const RecentDevice(name: 'B', host: '2.2.2.2', lastConnectedUnix: 2),
        const RecentDevice(name: 'C', host: '3.3.3.3', lastConnectedUnix: 1),
      ];
      final back = RecentDevices.without(list, '2.2.2.2');
      expect(back.map((d) => d.host), ['1.1.1.1', '3.3.3.3']);
      expect(back.first.alias, '甲');
      expect(RecentDevices.without(list, '9.9.9.9').length, 3);
    });
  });

  group('SessionHistory.without', () {
    SessionRecord rec(String peer, int at, int dur, [double? fps]) =>
        SessionRecord(
            peerName: peer, startedUnix: at, durationSeconds: dur, fps: fps);

    test('removes only the full-field match, keeps order', () {
      final list = <SessionRecord>[
        rec('甲', 30, 60, 2.5),
        rec('乙', 20, 60),
        rec('甲', 10, 30),
      ];
      final back = SessionHistory.without(list, rec('甲', 30, 60, 2.5));
      expect(back.map((r) => r.startedUnix), [20, 10]);
      // Same peer and time but different duration must survive.
      final back2 = SessionHistory.without(list, rec('甲', 30, 61, 2.5));
      expect(back2.length, 3);
      // A record that is not there changes nothing.
      expect(SessionHistory.without(list, rec('丙', 1, 1)).length, 3);
    });

    test('identical duplicates: only the first is dropped', () {
      final list = <SessionRecord>[rec('甲', 30, 60), rec('甲', 30, 60)];
      expect(SessionHistory.without(list, rec('甲', 30, 60)).length, 1);
    });

    test('withoutRole drops only that direction, keeps order', () {
      SessionRecord grec(String peer, int at) => SessionRecord(
          peerName: peer, startedUnix: at, durationSeconds: 10, role: 'guest');
      final list = <SessionRecord>[
        grec('甲', 40),
        rec('乙', 30, 60),
        grec('丙', 20),
        rec('丁', 10, 30),
      ];
      final guestsGone = SessionHistory.withoutRole(list, 'guest');
      expect(guestsGone.map((r) => r.peerName), ['乙', '丁']);
      final hostsGone = SessionHistory.withoutRole(list, 'host');
      expect(hostsGone.map((r) => r.peerName), ['甲', '丙']);
    });

    test('role is part of the match: guest delete keeps the host twin', () {
      SessionRecord grec(String peer, int at, int dur) => SessionRecord(
          peerName: peer, startedUnix: at, durationSeconds: dur, role: 'guest');
      final list = <SessionRecord>[rec('甲', 30, 60), grec('甲', 30, 60)];
      final back = SessionHistory.without(list, grec('甲', 30, 60));
      expect(back.length, 1);
      expect(back.first.isGuest, isFalse);
      final back2 = SessionHistory.without(list, rec('甲', 30, 60));
      expect(back2.length, 1);
      expect(back2.first.isGuest, isTrue);
    });
  });

  group('history parse/encode', () {
    test('recent devices roundtrip', () {
      final list = <RecentDevice>[
        const RecentDevice(name: '妈妈的手机', host: '192.168.1.9', lastConnectedUnix: 99),
      ];
      final back = RecentDevices.parse(RecentDevices.encode(list));
      expect(back.length, 1);
      expect(back.first.name, '妈妈的手机');
      expect(back.first.host, '192.168.1.9');
    });

    test('session records roundtrip and cap', () {
      var list = <SessionRecord>[];
      for (var i = 0; i < 25; i++) {
        list = SessionHistory.prepend(
          list,
          SessionRecord(peerName: '对方$i', startedUnix: i, durationSeconds: i),
        );
      }
      expect(list.length, SessionHistory.maxEntries);
      final back = SessionHistory.parse(SessionHistory.encode(list));
      expect(back.length, SessionHistory.maxEntries);
      expect(back.first.peerName, '对方24');
    });

    test('session history cap is per direction, no cross eviction', () {
      var list = <SessionRecord>[];
      // Five guest records first (the older direction).
      for (var i = 0; i < 5; i++) {
        list = SessionHistory.prepend(
          list,
          SessionRecord(
              peerName: '被协助$i',
              startedUnix: 100 + i,
              durationSeconds: i,
              role: 'guest'),
        );
      }
      // Then a flood of host records beyond the cap.
      for (var i = 0; i < 25; i++) {
        list = SessionHistory.prepend(
          list,
          SessionRecord(peerName: '对方$i', startedUnix: i, durationSeconds: i),
        );
      }
      expect(list.where((r) => r.isGuest).length, 5);
      expect(list.where((r) => !r.isGuest).length, SessionHistory.maxEntries);
      expect(list.first.peerName, '对方24');
      // The saveAll path (capPerRole) agrees and is idempotent.
      expect(SessionHistory.capPerRole(list).length, list.length);
    });

    test('session record fps roundtrips, old records have none', () {
      final withFps = SessionHistory.parse(SessionHistory.encode(
        <SessionRecord>[
          const SessionRecord(
              peerName: '对方', startedUnix: 5, durationSeconds: 90, fps: 2.75),
        ],
      ));
      expect(withFps.first.fps, closeTo(2.75, 0.001));
      final legacy = SessionHistory.parse('[{"peer":"x","at":1,"dur":2}]');
      expect(legacy.first.fps, isNull);
      expect(formatFps(2.75), '约 2.8 帧/秒');
    });

    test('session record role roundtrips, legacy records parse as host', () {
      final back = SessionHistory.parse(SessionHistory.encode(
        <SessionRecord>[
          const SessionRecord(
              peerName: '被协助方',
              startedUnix: 7,
              durationSeconds: 30,
              role: 'guest'),
          const SessionRecord(
              peerName: '协助方', startedUnix: 6, durationSeconds: 20),
        ],
      ));
      expect(back.first.role, 'guest');
      expect(back.first.isGuest, isTrue);
      expect(back.last.role, 'host');
      expect(back.last.isGuest, isFalse);
      final legacy = SessionHistory.parse('[{"peer":"x","at":1,"dur":2}]');
      expect(legacy.first.role, 'host');
      // Unknown role values fall back to host, never guest.
      final weird =
          SessionHistory.parse('[{"peer":"x","at":1,"dur":2,"role":"?"}]');
      expect(weird.first.role, 'host');
    });

    test('recent device alias roundtrips and drives displayName', () {
      final list = <RecentDevice>[
        const RecentDevice(
            name: 'MEIZU 20',
            host: '192.168.1.9',
            lastConnectedUnix: 99,
            alias: '妈妈的手机'),
        const RecentDevice(
            name: 'Pixel', host: '192.168.1.10', lastConnectedUnix: 98),
      ];
      final back = RecentDevices.parse(RecentDevices.encode(list));
      expect(back.first.alias, '妈妈的手机');
      expect(back.first.displayName, '妈妈的手机');
      expect(back.last.displayName, 'Pixel');
      expect(back.last.withAlias('爸').displayName, '爸');
      expect(back.last.withAlias('').displayName, 'Pixel');
    });

    test('garbage input parses to empty, never throws', () {
      expect(RecentDevices.parse(null), isEmpty);
      expect(RecentDevices.parse('not json'), isEmpty);
      expect(RecentDevices.parse('{"a":1}'), isEmpty);
      expect(RecentDevices.parse('[{"name":"x"}]'), isEmpty);
      expect(SessionHistory.parse(']['), isEmpty);
    });
  });

  group('formatting', () {
    test('duration', () {
      expect(formatDuration(0), '0 秒');
      expect(formatDuration(45), '45 秒');
      expect(formatDuration(60), '1 分钟');
      expect(formatDuration(200), '3 分 20 秒');
      expect(formatDuration(3600), '1 小时');
      expect(formatDuration(3900), '1 小时 5 分');
    });

    test('session time has month/day and hh:mm', () {
      final s = formatSessionTime(1764345600); // 2025-11-29 08:00 UTC
      expect(s, contains('月'));
      expect(s, contains('日'));
      expect(s, contains(':'));
    });

    test('history summary counts records and sums durations', () {
      expect(historySummary(const <SessionRecord>[]), '共 0 条 · 总时长 0 秒');
      expect(
        historySummary(const <SessionRecord>[
          SessionRecord(peerName: '甲', startedUnix: 1, durationSeconds: 90),
          SessionRecord(peerName: '乙', startedUnix: 2, durationSeconds: 660),
        ]),
        '共 2 条 · 总时长 12 分 30 秒',
      );
    });

    test('latest record is null when both directions are empty', () {
      expect(latestRecord(const [], const []), isNull);
    });

    test('latest record picks the newest across both directions', () {
      const hostRec =
          SessionRecord(peerName: '甲', startedUnix: 100, durationSeconds: 60);
      const guestRec = SessionRecord(
          peerName: '乙',
          startedUnix: 200,
          durationSeconds: 30,
          role: 'guest');
      expect(latestRecord(const [hostRec], const [guestRec]), guestRec);
      expect(latestRecord(const [guestRec], const [hostRec]), guestRec);
      expect(latestRecord(const [hostRec], const []), hostRec);
      expect(latestRecord(const [], const [guestRec]), guestRec);
    });

    test('latest session line appends fps only when usable', () {
      const plain =
          SessionRecord(peerName: '甲', startedUnix: 100, durationSeconds: 90);
      expect(latestSessionLine(plain), contains('请求协助'));
      expect(latestSessionLine(plain), contains('1 分 30 秒'));
      expect(latestSessionLine(plain), isNot(contains('帧/秒')));
      const zero = SessionRecord(
          peerName: '甲', startedUnix: 100, durationSeconds: 90, fps: 0);
      expect(latestSessionLine(zero), isNot(contains('帧/秒')));
      const withFps = SessionRecord(
          peerName: '乙',
          startedUnix: 100,
          durationSeconds: 90,
          fps: 2.84,
          role: 'guest');
      expect(latestSessionLine(withFps), contains('协助别人'));
      expect(latestSessionLine(withFps), contains('约 2.8 帧/秒'));
    });

    test('history share text has title, summary, then record lines', () {
      final text = historyShareText(const <SessionRecord>[
        SessionRecord(
            peerName: '甲', startedUnix: 100, durationSeconds: 90, fps: 2.84),
        SessionRecord(peerName: '乙', startedUnix: 200, durationSeconds: 30),
      ]);
      final lines = text.split('\n');
      expect(lines.length, 4);
      expect(lines[0], 'TuxunAssist 协助记录');
      expect(lines[1], '共 2 条 · 总时长 2 分钟');
      expect(lines[2], contains('甲'));
      expect(lines[2], contains('约 2.8 帧/秒'));
      expect(lines[3], contains('乙'));
      expect(lines[3], isNot(contains('帧/秒')));
      expect(historyShareText(const []),
          'TuxunAssist 协助记录\n共 0 条 · 总时长 0 秒');
    });

    test('latest record scans whole lists and ties keep the guest side', () {
      const older =
          SessionRecord(peerName: '甲', startedUnix: 50, durationSeconds: 10);
      const hostNew =
          SessionRecord(peerName: '乙', startedUnix: 300, durationSeconds: 10);
      const guestTie = SessionRecord(
          peerName: '丙',
          startedUnix: 300,
          durationSeconds: 10,
          role: 'guest');
      expect(latestRecord(const [older, hostNew], const [older]), hostNew);
      expect(latestRecord(const [hostNew], const [guestTie]), guestTie);
    });
  });

  group('RecentDevices.setAlias (stored)', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('alias lands on the matching host only and survives reload',
        () async {
      await RecentDevices.saveAll([
        const RecentDevice(name: '甲机', host: '1.1.1.1', lastConnectedUnix: 10),
        const RecentDevice(name: '乙机', host: '2.2.2.2', lastConnectedUnix: 20),
      ]);
      await RecentDevices.setAlias('2.2.2.2', '卧室手机');
      final back = await RecentDevices.load();
      expect(back.firstWhere((d) => d.host == '1.1.1.1').displayName, '甲机');
      expect(
          back.firstWhere((d) => d.host == '2.2.2.2').displayName, '卧室手机');
    });

    test('unknown host leaves the stored list untouched', () async {
      await RecentDevices.saveAll([
        const RecentDevice(name: '甲机', host: '1.1.1.1', lastConnectedUnix: 10),
      ]);
      await RecentDevices.setAlias('9.9.9.9', '不存在');
      final back = await RecentDevices.load();
      expect(back.single.displayName, '甲机');
    });
  });

  group('SessionHistory.clearRole (stored)', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('clears only that direction, the other side survives reload',
        () async {
      SessionRecord rec(String peer, String role) => SessionRecord(
          peerName: peer, startedUnix: 100, durationSeconds: 30, role: role);
      await SessionHistory.saveAll([rec('甲', 'host'), rec('乙', 'guest')]);
      await SessionHistory.clearRole('host');
      final back = await SessionHistory.load();
      expect(back.single.role, 'guest');
      await SessionHistory.clearRole('guest');
      expect(await SessionHistory.load(), isEmpty);
    });
  });
}

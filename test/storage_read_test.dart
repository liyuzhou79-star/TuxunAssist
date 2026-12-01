import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tuxunassist/app_settings.dart';
import 'package:tuxunassist/history.dart';

/// v0.6.149 storage-read audit pins:
/// - both parse functions drop unusable entries one by one and
///   fall back per-field, instead of one bad field emptying the
///   whole stored list;
/// - the storage layer itself is total: a stored value of the
///   wrong type (which makes the platform getter throw) reads
///   as "unset" from every AppSettings getter and both loads.
///
/// v0.6.152 write-path pins: the read-modify-write helpers read
/// through the total load(), so a damaged store cannot throw
/// into a write (record used to kill an accepted connection
/// from inside the connect flow); the write replaces the
/// damage with the modified list.
///
/// v0.6.164 write-serialization pins: mutations ride a
/// per-store chain, so two writes in flight together both
/// land — the un-chained interleave let the later save
/// overwrite the earlier one from its stale load (a device
/// deleted during the connect wait was resurrected by the
/// connect flow's own record; a session-end add could erase
/// a history-card delete the same way).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecentDevices.parse', () {
    test('null, empty, garbage and non-list read as empty', () {
      expect(RecentDevices.parse(null), isEmpty);
      expect(RecentDevices.parse(''), isEmpty);
      expect(RecentDevices.parse('not json'), isEmpty);
      expect(RecentDevices.parse('{"a":1}'), isEmpty);
    });

    test('unusable entries drop one by one, good ones survive', () {
      final list = RecentDevices.parse(
          '[{"name":"甲","host":"192.168.1.5","at":100},'
          '"junk",{"name":"no host"},'
          '{"host":"192.168.1.9","at":200}]');
      expect(list, hasLength(2));
      expect(list[0].host, '192.168.1.5');
      expect(list[1].host, '192.168.1.9');
    });

    test('a wrong-typed field falls back, the entry survives', () {
      final list = RecentDevices.parse(
          '[{"name":42,"host":"192.168.1.5","at":"soon","alias":7}]');
      expect(list, hasLength(1));
      expect(list.single.name, '对方设备');
      expect(list.single.lastConnectedUnix, 0);
      expect(list.single.alias, '');
    });
  });

  group('SessionHistory.parse', () {
    test('garbage reads as empty', () {
      expect(SessionHistory.parse(null), isEmpty);
      expect(SessionHistory.parse('###'), isEmpty);
      expect(SessionHistory.parse('42'), isEmpty);
    });

    test('wrong-typed fields fall back per field', () {
      final list = SessionHistory.parse(
          '[{"peer":42,"at":"then","dur":null,"fps":"fast","role":"guest"},'
          '{"peer":"乙","at":100,"dur":60,"fps":2.5,"role":"host"}]');
      expect(list, hasLength(2));
      expect(list[0].peerName, '对方');
      expect(list[0].startedUnix, 0);
      expect(list[0].durationSeconds, 0);
      expect(list[0].fps, isNull);
      expect(list[0].isGuest, isTrue);
      expect(list[1].peerName, '乙');
      expect(list[1].fps, 2.5);
      expect(list[1].isGuest, isFalse);
    });
  });

  group('storage layer totality (wrong-typed stored values)', () {
    test('premise: the platform getter itself throws', () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{'device_name': 42});
      final prefs = await SharedPreferences.getInstance();
      expect(() => prefs.getString('device_name'), throwsA(anything));
    });

    test('AppSettings getters read wrong types as unset', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'device_name': 42,
        'stream_width': 'wide',
        'keep_screen_on': 'yes',
        'shizuku_prompt_on_launch': 1,
      });
      expect(await AppSettings.deviceName(), '');
      expect(await AppSettings.streamWidth(), 540);
      expect(await AppSettings.keepScreenOn(), isFalse);
      expect(await AppSettings.shizukuPromptOnLaunch(), isTrue);
    });

    test('both loads read a wrong-typed value as empty', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'recent_devices': 42,
        'session_history': true,
      });
      expect(await RecentDevices.load(), isEmpty);
      expect(await SessionHistory.load(), isEmpty);
    });
  });

  group('write paths on a damaged store (v0.6.152)', () {
    test('RecentDevices.record completes and self-heals', () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{'recent_devices': 42});
      await RecentDevices.record(name: '甲', host: '192.168.1.5');
      final list = await RecentDevices.load();
      expect(list, hasLength(1));
      expect(list.single.host, '192.168.1.5');
      expect(list.single.name, '甲');
    });

    test('RecentDevices.remove and setAlias complete on damage',
        () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{'recent_devices': true});
      await RecentDevices.remove('192.168.1.5');
      expect(await RecentDevices.load(), isEmpty);
      await RecentDevices.setAlias('192.168.1.5', '别名');
      expect(await RecentDevices.load(), isEmpty);
    });

    test('SessionHistory.add completes and self-heals', () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{'session_history': 42});
      await SessionHistory.add(const SessionRecord(
          peerName: '乙', startedUnix: 100, durationSeconds: 60));
      final list = await SessionHistory.load();
      expect(list, hasLength(1));
      expect(list.single.peerName, '乙');
    });

    test('SessionHistory.remove and clearRole complete on damage',
        () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{'session_history': true});
      await SessionHistory.remove(const SessionRecord(
          peerName: '乙', startedUnix: 100, durationSeconds: 60));
      expect(await SessionHistory.load(), isEmpty);
      await SessionHistory.clearRole('host');
      expect(await SessionHistory.load(), isEmpty);
    });
  });

  group('concurrent writes both land (v0.6.164)', () {
    test('RecentDevices record in flight with a remove', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'recent_devices':
            '[{"name":"旧","host":"192.168.1.9","at":100}]',
      });
      // The connect-wait interleave: the flow's record and
      // the user's swipe-delete run at the same time; the
      // delete must stay deleted AND the new device must be
      // recorded.
      await Future.wait(<Future<void>>[
        RecentDevices.record(name: '新', host: '192.168.1.5'),
        RecentDevices.remove('192.168.1.9'),
      ]);
      final list = await RecentDevices.load();
      expect(list, hasLength(1));
      expect(list.single.host, '192.168.1.5');
    });

    test('RecentDevices setAlias in flight with a record keeps both',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'recent_devices':
            '[{"name":"旧","host":"192.168.1.9","at":100}]',
      });
      await Future.wait(<Future<void>>[
        RecentDevices.setAlias('192.168.1.9', '别名'),
        RecentDevices.record(name: '新', host: '192.168.1.5'),
      ]);
      final list = await RecentDevices.load();
      expect(list, hasLength(2));
      expect(
          list.firstWhere((d) => d.host == '192.168.1.9').alias, '别名');
    });

    test('SessionHistory add in flight with a remove', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'session_history':
            '[{"peer":"旧","at":100,"dur":60,"role":"host"}]',
      });
      await Future.wait(<Future<void>>[
        SessionHistory.add(const SessionRecord(
            peerName: '新', startedUnix: 200, durationSeconds: 30)),
        SessionHistory.remove(const SessionRecord(
            peerName: '旧', startedUnix: 100, durationSeconds: 60)),
      ]);
      final list = await SessionHistory.load();
      expect(list, hasLength(1));
      expect(list.single.peerName, '新');
    });
  });
}

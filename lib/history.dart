import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local-only pairing history (v0.4.1): devices this phone has helped
/// before, and past sessions on both sides (v0.6.7: records carry a
/// role). Nothing here ever leaves the device; only addresses and
/// names are kept, never pairing codes.

class RecentDevice {
  const RecentDevice({
    required this.name,
    required this.host,
    required this.lastConnectedUnix,
    this.alias = '',
  });

  final String name;
  final String host;
  final int lastConnectedUnix;

  /// Local-only nickname set by the user (v0.4.9); shown instead of
  /// [name] when non-empty. Never leaves the device.
  final String alias;

  String get displayName => alias.isNotEmpty ? alias : name;

  RecentDevice withAlias(String a) => RecentDevice(
        name: name,
        host: host,
        lastConnectedUnix: lastConnectedUnix,
        alias: a,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'host': host,
        'at': lastConnectedUnix,
        if (alias.isNotEmpty) 'alias': alias,
      };

  static RecentDevice? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final host = raw['host'];
    if (host is! String || host.isEmpty) return null;
    // Total field reads (v0.6.149): the casts used before
    // threw on a wrong-typed field, and the throw escaped
    // through parse's lazy map into its catch — one bad
    // field emptied the WHOLE stored list, the opposite of
    // the per-entry filtering parse is built around. A bad
    // field now falls back to its default and the entry
    // itself survives; only a non-Map entry or a missing
    // host drops the entry.
    final name = raw['name'];
    final at = raw['at'];
    final alias = raw['alias'];
    return RecentDevice(
      name: name is String ? name : '对方设备',
      host: host,
      lastConnectedUnix: at is num ? at.toInt() : 0,
      alias: alias is String ? alias : '',
    );
  }
}

class RecentDevices {
  static const String _key = 'recent_devices';
  static const int maxEntries = 8;

  /// Write serialization (v0.6.164): every mutation is a
  /// load-modify-save over the whole stored list, and two
  /// mutations in flight together used to interleave —
  /// the later save overwrote the earlier one with its
  /// stale load (a device deleted during the connect wait
  /// came back when the connect flow's own record landed;
  /// a rename in the same window was lost the same way).
  /// All mutations now run inside this chain, one whole
  /// load-modify-save at a time. load() stays outside:
  /// callers await their own writes, so read-after-write
  /// already holds. A failed op still completes its own
  /// returned future with the error (the callers' rulings
  /// rely on it) but the chain itself swallows it, so one
  /// failure never wedges the writes behind it.
  static Future<void> _chain = Future<void>.value();

  static Future<void> _enqueue(Future<void> Function() op) {
    final run = _chain.then((_) => op());
    _chain = run.catchError((_) {});
    return run;
  }

  /// Newest first; an existing entry for the same host is replaced.
  static List<RecentDevice> upsert(
      List<RecentDevice> list, RecentDevice device) {
    final rest = list.where((d) => d.host != device.host).toList();
    return <RecentDevice>[device, ...rest].take(maxEntries).toList();
  }

  static List<RecentDevice> parse(String? raw) {
    if (raw == null || raw.isEmpty) return <RecentDevice>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <RecentDevice>[];
      return decoded
          .map(RecentDevice.fromJson)
          .whereType<RecentDevice>()
          .toList();
    } catch (_) {
      return <RecentDevice>[];
    }
  }

  static String encode(List<RecentDevice> list) =>
      jsonEncode(list.map((d) => d.toJson()).toList());

  static Future<List<RecentDevice>> load() async {
    // Total at the storage layer (v0.6.149): getString
    // itself throws when the stored value is not a String
    // (and getInstance can fail at the platform) — outside
    // parse's own try. A damaged store reads as "nothing
    // stored" instead of an uncaught error at every caller.
    try {
      final prefs = await SharedPreferences.getInstance();
      return parse(prefs.getString(_key));
    } catch (_) {
      return <RecentDevice>[];
    }
  }

  static Future<void> record({
    required String name,
    required String host,
  }) =>
      _enqueue(() => _record(name: name, host: host));

  static Future<void> _record({
    required String name,
    required String host,
  }) async {
    // The internal read rides the total load() (v0.6.152):
    // the raw getString here threw on a wrong-typed stored
    // value — the door v0.6.149 closed for load() was still
    // open inside the write paths. record is the worst
    // landing: it is awaited inside the connect flow AFTER
    // the host accepted, so the throw destroyed the channel
    // and blamed the network for a healthy session. A
    // damaged store now reads as empty and this write
    // replaces it (self-healing, load()'s semantics).
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // A user-set alias survives re-recording the same device.
    var alias = '';
    for (final d in list) {
      if (d.host == host) {
        alias = d.alias;
        break;
      }
    }
    await prefs.setString(
      _key,
      encode(upsert(
        list,
        RecentDevice(
          name: name,
          host: host,
          lastConnectedUnix: now,
          alias: alias,
        ),
      )),
    );
  }

  /// The list without the entry for [host] (v0.6.2).
  static List<RecentDevice> without(List<RecentDevice> list, String host) =>
      list.where((d) => d.host != host).toList();

  static Future<void> remove(String host) => _enqueue(() => _remove(host));

  static Future<void> _remove(String host) async {
    // Internal read via the total load() (v0.6.152), same
    // ruling as record above.
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(without(list, host)));
  }

  /// Replace the whole list (undo restore, v0.6.2).
  static Future<void> saveAll(List<RecentDevice> list) =>
      _enqueue(() => _saveAll(list));

  static Future<void> _saveAll(List<RecentDevice> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(list.take(maxEntries).toList()));
  }

  /// Set (or clear, with an empty string) a device's local alias.
  static Future<void> setAlias(String host, String alias) =>
      _enqueue(() => _setAlias(host, alias));

  static Future<void> _setAlias(String host, String alias) async {
    // Internal read via the total load() (v0.6.152), same
    // ruling as record above.
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      encode(list.map((d) => d.host == host ? d.withAlias(alias) : d).toList()),
    );
  }

  static Future<void> clear() => _enqueue(() async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_key);
      });
}

class SessionRecord {
  const SessionRecord({
    required this.peerName,
    required this.startedUnix,
    required this.durationSeconds,
    this.fps,
    this.role = 'host',
    this.hiddenAppAlerts = 0,
  });

  final String peerName;
  final int startedUnix;
  final int durationSeconds;

  /// Average frame rate the controller reported at disconnect (v0.4.4).
  /// Null for older records and for sessions with no usable stats.
  final double? fps;

  /// How many times the peer opened an app on the owner's
  /// invisible-apps list during this session (v0.6.206, host
  /// records only). Zero for older records and for sessions
  /// with no hit; the key is only written when positive.
  final int hiddenAppAlerts;

  /// Which side of the session this phone was on (v0.6.7): 'host'
  /// (this phone was assisted) or 'guest' (this phone assisted the
  /// peer). Records written before v0.6.7 have no field and parse
  /// as 'host' — they were all written by the host side.
  final String role;

  bool get isGuest => role == 'guest';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'peer': peerName,
        'at': startedUnix,
        'dur': durationSeconds,
        if (fps != null) 'fps': fps,
        'role': role,
        if (hiddenAppAlerts > 0) 'alerts': hiddenAppAlerts,
      };

  static SessionRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    // Total field reads (v0.6.149): twin of RecentDevice
    // above — a wrong-typed field falls back to its
    // default instead of throwing the whole list away.
    final peer = raw['peer'];
    final at = raw['at'];
    final dur = raw['dur'];
    final fps = raw['fps'];
    final alerts = raw['alerts'];
    return SessionRecord(
      peerName: peer is String ? peer : '对方',
      startedUnix: at is num ? at.toInt() : 0,
      durationSeconds: dur is num ? dur.toInt() : 0,
      fps: fps is num ? fps.toDouble() : null,
      role: raw['role'] == 'guest' ? 'guest' : 'host',
      hiddenAppAlerts: alerts is num ? alerts.toInt() : 0,
    );
  }
}

class SessionHistory {
  static const String _key = 'session_history';

  /// Write serialization (v0.6.164): twin of the
  /// RecentDevices chain above — the session-end add and
  /// the history cards' remove/undo/clear mutations are
  /// all load-modify-save over one stored list, and an
  /// interleave lost one of them. Same failure semantics:
  /// the error reaches only its own caller, the chain
  /// keeps moving.
  static Future<void> _chain = Future<void>.value();

  static Future<void> _enqueue(Future<void> Function() op) {
    final run = _chain.then((_) => op());
    _chain = run.catchError((_) {});
    return run;
  }

  /// Retention cap per direction (v0.6.44): host and guest
  /// records are presented as two independent lists, so
  /// each direction keeps its own [maxEntries].
  static const int maxEntries = 20;

  /// The list with each direction capped at [maxEntries]:
  /// walking newest-first, records of a direction beyond
  /// its cap are dropped, the other direction is untouched
  /// and the relative order is preserved. One helper for
  /// every write path so they can never disagree.
  static List<SessionRecord> capPerRole(List<SessionRecord> list) {
    final counts = <String, int>{};
    final out = <SessionRecord>[];
    for (final r in list) {
      final n = (counts[r.role] ?? 0) + 1;
      counts[r.role] = n;
      if (n <= maxEntries) out.add(r);
    }
    return out;
  }

  /// Newest first, capped per direction via [capPerRole].
  static List<SessionRecord> prepend(
      List<SessionRecord> list, SessionRecord record) {
    return capPerRole(<SessionRecord>[record, ...list]);
  }

  static List<SessionRecord> parse(String? raw) {
    if (raw == null || raw.isEmpty) return <SessionRecord>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <SessionRecord>[];
      return decoded
          .map(SessionRecord.fromJson)
          .whereType<SessionRecord>()
          .toList();
    } catch (_) {
      return <SessionRecord>[];
    }
  }

  static String encode(List<SessionRecord> list) =>
      jsonEncode(list.map((r) => r.toJson()).toList());

  static Future<List<SessionRecord>> load() async {
    // Total at the storage layer (v0.6.149): twin of
    // RecentDevices.load above.
    try {
      final prefs = await SharedPreferences.getInstance();
      return parse(prefs.getString(_key));
    } catch (_) {
      return <SessionRecord>[];
    }
  }

  static Future<void> add(SessionRecord record) => _enqueue(() => _add(record));

  static Future<void> _add(SessionRecord record) async {
    // Internal read via the total load() (v0.6.152), same
    // ruling as RecentDevices.record above — the callers'
    // v0.6.143 containment stays for the write step itself.
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(prepend(list, record)));
  }

  /// The list without the first record matching [record] on every
  /// field (v0.6.5). Records carry no id; the full-field match is
  /// the identity, and identical duplicates are interchangeable.
  static List<SessionRecord> without(
      List<SessionRecord> list, SessionRecord record) {
    final out = <SessionRecord>[];
    var dropped = false;
    for (final r in list) {
      if (!dropped &&
          r.peerName == record.peerName &&
          r.startedUnix == record.startedUnix &&
          r.durationSeconds == record.durationSeconds &&
          r.fps == record.fps &&
          r.role == record.role &&
          r.hiddenAppAlerts == record.hiddenAppAlerts) {
        dropped = true;
        continue;
      }
      out.add(r);
    }
    return out;
  }

  static Future<void> remove(SessionRecord record) =>
      _enqueue(() => _remove(record));

  static Future<void> _remove(SessionRecord record) async {
    // Internal read via the total load() (v0.6.152), same
    // ruling as RecentDevices.record above.
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(without(list, record)));
  }

  /// The list with every record of [role] dropped (v0.6.8): each
  /// side's history card clears only its own direction.
  static List<SessionRecord> withoutRole(
          List<SessionRecord> list, String role) =>
      list.where((r) => r.role != role).toList();

  /// Clear only one direction's records, keeping the other side's.
  static Future<void> clearRole(String role) =>
      _enqueue(() => _clearRole(role));

  static Future<void> _clearRole(String role) async {
    // Internal read via the total load() (v0.6.152), same
    // ruling as RecentDevices.record above.
    final list = await load();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(withoutRole(list, role)));
  }

  /// Replace the whole list (undo restore, v0.6.5), capped
  /// per direction like every other write (v0.6.44).
  static Future<void> saveAll(List<SessionRecord> list) =>
      _enqueue(() => _saveAll(list));

  static Future<void> _saveAll(List<SessionRecord> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(capPerRole(list)));
  }

  static Future<void> clear() => _enqueue(() async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_key);
      });
}

/// 'M月d日 HH:mm' for a unix-seconds timestamp (local time).
String formatSessionTime(int unixSeconds) {
  final t = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  return '${t.month}月${t.day}日 $hh:$mm';
}

/// '约 2.8 帧/秒' for a session average frame rate.
String formatFps(double fps) => '约 ${fps.toStringAsFixed(1)} 帧/秒';

/// The newest record across both directions (v0.6.16), or null
/// when there is none. Ties keep the guest-side record, matching
/// the order the two directions are merged for display.
SessionRecord? latestRecord(
    List<SessionRecord> host, List<SessionRecord> guest) {
  SessionRecord? best;
  for (final r in <SessionRecord>[...guest, ...host]) {
    if (best == null || r.startedUnix > best.startedUnix) best = r;
  }
  return best;
}

/// Subtitle line for the home latest-session card (v0.6.18):
/// direction, time and duration, plus the average frame rate
/// when the record carries a usable one — the same rule the
/// history rows on both pages use.
/// Suffix for a record whose session hit the owner's
/// invisible-apps list (v0.6.206): carried by the history
/// rows and the home latest-session line; empty when the
/// count is zero (every older record, every guest record).
String sessionAlertsSuffix(SessionRecord r) =>
    r.hiddenAppAlerts > 0 ? ' · 名单应用打开过 ${r.hiddenAppAlerts} 次' : '';

String latestSessionLine(SessionRecord r) {
  var line = '${r.isGuest ? '协助别人' : '请求协助'} · '
      '${formatSessionTime(r.startedUnix)} · '
      '${formatDuration(r.durationSeconds)}';
  if (r.fps != null && r.fps! > 0) line += ' · ${formatFps(r.fps!)}';
  line += sessionAlertsSuffix(r);
  return line;
}

/// Plain-text share body for one direction's history (v0.6.19):
/// title, the same summary line the cards show, then one line
/// per record. Names, dates, durations and frame rates only —
/// no addresses, no pairing codes.
String historyShareText(List<SessionRecord> records) {
  final lines = <String>['TuxunAssist 协助记录', historySummary(records)];
  for (final r in records) {
    var line = '${r.peerName} · ${formatSessionTime(r.startedUnix)} · '
        '${formatDuration(r.durationSeconds)}';
    if (r.fps != null && r.fps! > 0) line += ' · ${formatFps(r.fps!)}';
    lines.add(line);
  }
  return lines.join('\n');
}

/// One-line summary for a history card (v0.6.14): record count
/// plus total assisted time, e.g. '共 3 条 · 总时长 12 分 30 秒'.
String historySummary(List<SessionRecord> records) {
  final total = records.fold<int>(0, (sum, r) => sum + r.durationSeconds);
  return '共 ${records.length} 条 · 总时长 ${formatDuration(total)}';
}

/// Short Chinese duration: '45 秒' / '3 分 20 秒' / '1 小时 5 分'.
String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds 秒';
  if (seconds < 3600) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0 ? '$m 分钟' : '$m 分 $s 秒';
  }
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return m == 0 ? '$h 小时' : '$h 小时 $m 分';
}

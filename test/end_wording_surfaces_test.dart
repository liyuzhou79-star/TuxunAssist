// v0.6.335 third-order cross-surface pass #123: the '结束'
// wording — 4 occurrences. End means only "the session is
// over": a line said after the fact, or the action that ends
// it. It never swaps with '停止' (an action stopping) or '断开'
// (the connection going away — the lost-heartbeat line names
// the dropped connection as the cause, but its point is that
// the session has ended). The host and guest post-session lines
// mirror each other: the host hands out a new code, the guest
// types one in.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 4 结束 across the library', () {
    expect(_count(_lib(), '结束'), 4);
  });

  test('host end picker: lost line and plain line, once each', () {
    final src = _lib();
    expect(_count(src, '对方连接中断，会话已结束。'), 1);
    expect(_count(src, '上一次协助已结束。需要再次协助时，把新配对码给对方。'), 1);
  });

  test('guest end line: once', () {
    expect(
      _count(_lib(), '协助已结束。再次协助时，请输入对方的新配对码。'),
      1,
    );
  });

  test('end button: one 结束协助 in the stop menu', () {
    expect(_count(_lib(), "child: const Text('结束协助')"), 1);
  });
}

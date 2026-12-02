// v0.6.270 third-order cross-surface pass #63: the host request
// card and consent wording — one sentence on the card, one
// decision entry (_decide, one definition, four calls: agree,
// refuse, peer-gone auto-refuse, error auto-refuse), one waiting
// line on the join page. The reject vocabulary itself is pass
// #58's rejectText, not re-pinned here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one decision entry, four calls', () {
    expect(_count('_decide('), 5);
    expect(_count('void _decide('), 1);
  });

  test('card sentence and status lines appear once each', () {
    expect(_count('想协助您'), 1);
    expect(_count('协助请求'), 2);
    expect(_count('收到协助请求，请确认是否同意。'), 1);
    expect(_count('正在连接，等待对方点'), 1);
  });

  test('agree once; refuse shared with the file-offer dialog', () {
    expect(_count("child: const Text('同意')"), 1);
    // Two '拒绝' buttons: the request card and the file-offer
    // confirm dialog — same word, two independent dialogs.
    expect(_count("child: const Text('拒绝')"), 2);
  });
}

// v0.6.283 third-order cross-surface pass #76: the
// anti-fraud warning page is the single gate before
// the first request-assist flow of a cold start. One
// warning card, four rules, one checkbox, and the
// continue button stays disabled until the box is
// ticked. The acknowledgement lives in process
// memory only and resets on cold start.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _file() => File('lib/main.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_file()).length;

void main() {
  test('one page, one gated entry', () {
    expect(_count('FraudWarningPage('), 2);
    expect(_count("Text('安全提醒')"), 1);
    // One definition + two call sites (hero card, latest card).
    expect(_count('_openHost'), 3);
    // One field + one read + one write; never persisted.
    expect(_count('warningAcknowledged'), 3);
  });

  test('one warning card, the only error container', () {
    expect(_count('errorContainer'), 1);
    expect(_count('warning_amber'), 1);
    expect(_count('只把配对码给您认识并信任的人。'), 1);
    expect(_count('请牢记这几条：'), 1);
  });

  test('four rules, one each', () {
    expect(_count('银行、警察、客服不会让您装协助软件看屏幕，遇到就是诈骗。'), 1);
    expect(_count('协助期间不要打开银行和支付软件，不要把短信验证码告诉任何人。'), 1);
    expect(_count('输密码、支付、锁屏这类画面会自动变黑，对方看不到。'), 1);
    expect(_count('屏幕上方一直会显示“正在共享”，您可以随时点停止，立刻断开。'), 1);
  });

  test('one checkbox gates continue', () {
    expect(_count('CheckboxListTile'), 1);
    expect(_count('我已看懂上面的提醒，只和可信的人使用'), 1);
    expect(_count("Text('继续')"), 1);
    expect(_count("Text('取消')"), 1);
    // Continue is disabled until the box is ticked.
    expect(_count('_checked ? () => Navigator.of(context).pop(true) : null'), 1);
  });
}

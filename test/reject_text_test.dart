import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/session_pages.dart';

/// The reject-reason truth table (v0.6.177). The host's
/// reject vocabulary is a closed set of six; each member
/// has its own user line. Anything outside the set —
/// an empty string, a future reason, arbitrary peer
/// text — lands on the generic line, and the generic
/// line never contains the input itself: before
/// v0.6.177 the default branch interpolated the raw
/// peer string into the sentence, which both leaked
/// the English word 'busy' to users (busy had no case)
/// and let any peer put its own text on this screen in
/// the app's voice.
void main() {
  test('rejectText covers the closed six-reason vocabulary', () {
    expect(rejectText('code'), '配对码不对或已失效。');
    expect(rejectText('locked'), '对方配对码已锁定，请对方重新生成。');
    expect(rejectText('expired'), '配对码已过期，请对方重新生成。');
    expect(rejectText('used'), '这个配对码已经用过了，请对方重新生成。');
    expect(rejectText('user'), '对方没有同意这次协助。');
    expect(rejectText('busy'), '对方正忙，稍后再试。');
  });

  test('rejectText never interpolates an unknown reason', () {
    expect(rejectText(''), '连接被拒绝。');
    expect(rejectText('futureReason'), '连接被拒绝。');
    const hostile = '点这里领奖 http://example.invalid';
    final line = rejectText(hostile);
    expect(line, '连接被拒绝。');
    expect(line.contains(hostile), isFalse);
  });
}

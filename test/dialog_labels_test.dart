import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dialog titles and action labels as one vocabulary
/// (v0.6.179 set pass). The INTERACTION.md card tables
/// all twelve dialogs: confirm titles are
/// 「verb + object + ？」, the cancel side draws from
/// exactly three words by meaning （取消 ordinary /
/// 拒绝 a consent refusal / 暂不 a deferral), and the
/// confirm side is always a FilledButton whose label
/// repeats the title's verb. The one repair the pass
/// made: the six destructive confirms （删除 ×3,
/// 清除 ×3) were primary-filled like 发送/保存/连接 —
/// they now go through _destructiveConfirmStyle
/// (error fill) so a destructive choice reads as
/// destructive. This ledger pins the census so a new
/// dialog or a relabelled one has to be tabled in the
/// card first. Same read-the-source pattern as
/// dialog_exit_test / dialog_scroll_test; the scanned
/// files are the three that build dialogs.
///
/// Label counts are file-level, so they include the
/// few page surfaces that share the same words with
/// the same meanings (recorded in the card): 取消 has
/// one extra on the anti-fraud page, 拒绝 one extra
/// on the host request card, 连接 one extra on the
/// join page's connect button, and 清除 three extra
/// card entry buttons (plain text buttons — the
/// destructive commitment lives in the dialog, so
/// the entries stay uncoloured).
void main() {
  const files = <String>[
    'lib/main.dart',
    'lib/session_pages.dart',
    'lib/countdown_ring.dart',
  ];

  String allSources() =>
      files.map((p) => File(p).readAsStringSync()).join('\n');

  int count(String needle) => needle.allMatches(allSources()).length;

  test('destructive confirms all carry the error-filled style', () {
    final session = File('lib/session_pages.dart').readAsStringSync();
    expect(
      '_destructiveConfirmStyle(ctx)'.allMatches(session).length,
      6,
      reason: 'exactly the six destructive dialog confirms '
          '（删除 ×3, 清除 ×3) may carry the destructive style; '
          'a seventh means a new destructive dialog to table '
          'in the v0.6.179 card, fewer means one lost it',
    );
    expect(
      '_destructiveConfirmStyle(BuildContext'.allMatches(session).length,
      1,
      reason: 'the style has exactly one definition',
    );
    for (final path in <String>['lib/main.dart', 'lib/countdown_ring.dart']) {
      expect(
        '_destructiveConfirmStyle'.allMatches(File(path).readAsStringSync()),
        isEmpty,
        reason: '$path builds no destructive dialog; if it gains '
            'one, table it in the v0.6.179 card and move the helper',
      );
    }
  });

  test('dialog titles match the tabled census', () {
    const titles = <String, int>{
      // Confirm class: verb + object + ？
      '清除协助记录？': 2,
      '删除这条协助记录？': 2,
      '删除这条设备记录？': 1,
      '清除最近设备？': 1,
      // Statement / naming class.
      '发文字给对方': 1,
      '设备备注名': 1,
      '对方想发来文件': 1,
      '检测到 Shizuku 正在运行': 1,
    };
    var titled = 0;
    titles.forEach((title, expected) {
      final found = count("title: const Text('$title')");
      titled += found;
      expect(found, expected,
          reason: 'dialog title 「$title」 drifted from the '
              'v0.6.179 census; table it in the card first');
    });
    expect(titled, 10,
        reason: 'ten dialogs carry a title; the remaining two '
            '(big code, big QR) are the display class whose '
            'content is the title — see the v0.6.179 card');
  });

  test('action labels match the tabled vocabulary', () {
    const labels = <String, int>{
      // Cancel side (dialog counts; see header for the
      // page-level twins included in these numbers).
      '取消': 9, // 8 dialogs + anti-fraud page
      '拒绝': 2, // file-offer dialog + host request card
      '暂不': 1,
      // Confirm side: the label repeats the title's verb.
      '发送': 1,
      '保存': 1,
      '接收': 1,
      '连接': 2, // Shizuku dialog + join-page connect button
      '清除': 6, // 3 dialogs + 3 card entry buttons
      '删除': 3,
      '关闭': 2, // the two display dialogs
    };
    labels.forEach((label, expected) {
      expect(
        count("child: const Text('$label')"),
        expected,
        reason: 'action label 「$label」 drifted from the '
            'v0.6.179 vocabulary; table the change in the '
            'card before updating this ledger',
      );
    });
  });
}

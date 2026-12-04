// v0.6.325 third-order cross-surface pass #112: the '对方'
// wording — 82 occurrences, 60 distinct sentences (74 / 54
// before v0.6.353 added 6: three connect-failure triage
// sentences + three short diagnostics labels). Most live in
// single-source pure functions in lan_session.dart; the shared
// sentences are pinned with their reasons: the waiting line is
// one status slot with four writers (3 inline + 1 pure fn),
// the listen-failure line sits in two sibling ternaries, the
// disconnect line is unified across #58/#209, the fingerprint
// line is a deliberate twin on both session faces. '对方设备'
// (x6) is #52's placeholder, counted here but not re-pinned.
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
  test('total: 82 对方 across the library', () {
    expect(_count(_lib(), '对方'), 82);
  });

  test('pure functions: each sentence once', () {
    final src = _lib();
    for (final s in [
      '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。',
      '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。',
      '对方连接中断，会话已结束。',
      '上一次协助已结束。需要再次协助时，把新配对码给对方。',
      '无障碍已开启，对方可操作。',
      '无障碍未开启，但对方可经 Root 操作。',
      '无障碍未开启，但对方可经 Shizuku 操作。',
      '无障碍未开启，对方只能看。',
      '对方已取消连接。',
      '对方那台手机没在监听：它可能已经离开了“请求协助”页面，或者那页的监听没起来。让对方回到那页、看一眼有没有报监听没启动，再试一次。',
      '连接超时：网络把连接拦住了。先确认两台手机连的是同一个 Wi-Fi（别一个 2.4G、一个 5G，也别一台走了移动数据），再让对方回到“请求协助”页重试。',
      '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。',
      "label = '对方没回应';",
      "label = '对方已断开';",
      "label = '找不到对方';",
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('shared sentences: waiting line x4, listen failure x2, disconnect x2, fingerprint x2', () {
    final src = _lib();
    expect(_count(src, '把码给对方，等对方连接。'), 4);
    expect(_count(src, '监听没能启动，对方连不进来。'), 2);
    expect(_count(src, '对方已断开连接。'), 2);
    expect(_count(src, '密钥指纹：\${widget.fingerprint}（与对方一致才对）'), 2);
    // 7th hit is inside '发现局域网里的对方设备。' (main.dart:1266);
    // the placeholder itself has 6 sites (#52).
    expect(_count(src, '对方设备'), 7);
    expect(_count(src, "peer is String ? peer : '对方'"), 1);
  });

  test('verify results and controller status: five plus three, once each', () {
    final src = _lib();
    for (final s in [
      '对方配对码已锁定，请对方重新生成。',
      '配对码已过期，请对方重新生成。',
      '这个配对码已经用过了，请对方重新生成。',
      '对方没有同意这次协助。',
      '对方正忙，稍后再试。',
      '对方的屏幕共享被系统暂停，等对方重新开始。',
      '对方已暂停协助',
      '当前应用已被对方设为不可见',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('file, session faces, join and entry lines: once each', () {
    final src = _lib();
    for (final s in [
      '文件没发出去：对方没确认或拒绝了。',
      '对方的文件没发过来，这次接收已取消。',
      '收到的文件和对方确认的不一致，已拒绝。',
      '发文字给对方',
      '对方想发来文件',
      '对方发来文字',
      '对方暂时点不了。',
      '对方打开了不可见的应用',
      '「\$name」在你的名单里，画面已暂停，对方看不到。',
      '对方打开了「\$name」，画面已暂停。',
      '对方画面\${formatFps(_peerFps!)}',
      '对方的屏幕画面',
      '等对方开始共享，画面会出现在这里。',
      '对方还没开无障碍：能看画面，点按和按键不会生效。',
      '对方未开启无障碍或 Shizuku，快捷键没生效。',
      '正在连接，等待对方点“同意”…',
      '请填写对方的地址和 6 位配对码。',
      '协助已结束。再次协助时，请输入对方的新配对码。',
      '让对方打开「扫一扫」对准它。',
      '念给对方听，或让对方照着输。',
      '将对方屏幕上的配对二维码放入框内',
      '对方地址（如 192.168.1.23）',
      '对方用自带相机扫一扫，就能看到他的号码。',
      '把这个号码告诉对方。',
      '输入对方的配对码',
      '3. 输密码、支付、锁屏这类画面会自动变黑，对方看不到。',
      '让对方看你的屏幕，帮你操作。',
      '看对方屏幕，帮对方操作。',
      '发现局域网里的对方设备。',
      '未开启，对方只能看不能操作。',
      '对方看到的这台手机的名字。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });
}

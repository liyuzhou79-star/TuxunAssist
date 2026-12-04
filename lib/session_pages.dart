import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'app_visibility.dart';
import 'countdown_ring.dart';
import 'history.dart';
import 'motion.dart';
import 'lan_session.dart';
import 'main.dart';
import 'native_bridge.dart';
import 'scan_report.dart';
import 'security_core.dart';

/// Cap for in-session text messages (v0.4.6), enforced on both sides.
/// Counted in user-perceived characters (grapheme clusters) — the
/// unit the input field's maxLength counts (v0.6.146).
const int kTextMessageMax = 500;

/// Receiver-side enforcement of the [kTextMessageMax] cap
/// (v0.4.6): a peer that ignores the sender-side limit still
/// cannot make this side display or store more than the cap.
/// Public (not file-private) since v0.6.139 so the cap's truth
/// table is pinned by unit tests like every other pure rule.
/// The cap counts grapheme clusters, not UTF-16 code units
/// (v0.6.146): the sender field's maxLength counts clusters
/// (Flutter's LengthLimitingTextInputFormatter), so a code-unit
/// truncation cut conforming emoji-heavy messages short and
/// could split a surrogate pair, leaving a lone surrogate to
/// display and copy. Cluster truncation never splits a pair,
/// and a conforming message always passes unchanged.
String truncateTextMessage(String s) {
  final chars = s.characters;
  return chars.length <= kTextMessageMax
      ? s
      : chars.take(kTextMessageMax).toString();
}

/// Style of a dialog's destructive confirm action （删除/清除，
/// v0.6.179): error-filled so the destructive choice reads as
/// destructive at a glance, unlike every other dialog confirm,
/// which is primary-filled. Position, label and result of the
/// button are unchanged; only the fill differs. All six
/// destructive confirms in this file go through this one helper
/// so the set cannot drift apart (pinned by
/// test/dialog_labels_test.dart).
ButtonStyle _destructiveConfirmStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
  );
}

// Compact pairing-code action buttons (v0.6.317): the five default
// icon buttons flowed 2+3 on a 392dp phone and 2+2+1 on a 360dp
// phone; 8dp horizontal padding + 16dp icons bring the two
// deliberate rows to 249dp and 144.4dp. Shared by both pairing
// cards (this file's host card + main.dart's pairing page) so
// the pair cannot drift apart (pinned by
// test/pairing_code_actions_surfaces_test.dart).
const ButtonStyle kPairingActionStyle = ButtonStyle(
  padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(horizontal: 8)),
);

/// Input dialog for an outgoing in-session text message. Returns the
/// trimmed text, or null when cancelled. The send button stays disabled
/// while the field is empty.
class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog();

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final TextEditingController _input = TextEditingController();
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      final can = _input.text.trim().isNotEmpty;
      if (can != _canSend) setState(() => _canSend = can);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('发文字给对方'),
      content: TextField(
        controller: _input,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        maxLength: kTextMessageMax,
        decoration: const InputDecoration(hintText: '输入要发的文字'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _canSend
              ? () => Navigator.of(context).pop(_input.text.trim())
              : null,
          child: const Text('发送'),
        ),
      ],
    );
  }
}

Future<String?> _promptOutgoingText(BuildContext context) {
  return showM3Dialog<String>(
    context: context,
    builder: (_) => const _TextInputDialog(),
  );
}

/// Rename dialog for a recent device (v0.4.9). Returns the trimmed
/// alias on save (empty string clears it), or null on cancel.
class _RenameDeviceDialog extends StatefulWidget {
  const _RenameDeviceDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDeviceDialog> createState() => _RenameDeviceDialogState();
}

class _RenameDeviceDialogState extends State<_RenameDeviceDialog> {
  late final TextEditingController _input =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('设备备注名'),
      content: TextField(
        controller: _input,
        autofocus: true,
        maxLength: 12,
        // The keyboard's done key is the 保存 button
        // (v0.6.175): every other single-line field in
        // the app submits from its action key, this one
        // used to leave it dead.
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => Navigator.of(context).pop(_input.text.trim()),
        decoration: const InputDecoration(hintText: '比如：妈妈的手机'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_input.text.trim()),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

/// Card shown for a received in-session text message. Display only:
/// nothing is copied, opened or executed unless the receiver taps 复制.
class _ReceivedTextCard extends StatelessWidget {
  const _ReceivedTextCard({
    super.key,
    required this.text,
    required this.onClose,
  });

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.chat_bubble_outline),
                const SizedBox(width: 8),
                Text('对方发来文字', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '关闭',
                  onPressed: onClose,
                ),
              ],
            ),
            const SizedBox(height: 4),
            // The text region is height-capped and scrolls
            // internally (v0.6.168): the 500-grapheme cap
            // alone does not bound the rendered height —
            // a text full of newlines would otherwise grow
            // this card without limit (a hard overflow in
            // the controller page's non-scrolling column).
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    receivedTextMaxHeight(MediaQuery.sizeOf(context).height),
              ),
              child: SingleChildScrollView(
                child: SelectableText(text),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => NativeBridge.shareText(text),
                  icon: const Icon(Icons.share),
                  label: const Text('分享'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('已复制。')),
                    );
                  },
                  icon: const Icon(Icons.content_copy),
                  label: const Text('复制'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Self-ticking session elapsed time (v0.5.1). Starts when the
/// session page opens; a reconnect does not reset it.
class _SessionElapsed extends StatefulWidget {
  const _SessionElapsed({this.style, this.compact = false});

  final TextStyle? style;
  final bool compact;

  @override
  State<_SessionElapsed> createState() => _SessionElapsedState();
}

class _SessionElapsedState extends State<_SessionElapsed> {
  final DateTime _start = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = formatDuration(DateTime.now().difference(_start).inSeconds);
    if (widget.compact) return Text(text, style: widget.style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.timer_outlined, size: 16),
        const SizedBox(width: 6),
        Text('已进行 $text', style: widget.style),
      ],
    );
  }
}

/// Card shown after a received in-session file was saved (v0.4.8).
class _ReceivedFileCard extends StatelessWidget {
  const _ReceivedFileCard({
    required this.name,
    required this.size,
    required this.onClose,
    this.onShare,
  });

  final String name;
  final int size;
  final VoidCallback onClose;

  /// Share the saved file (v0.5.3); null hides the button.
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.insert_drive_file_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name),
                  Text(
                    '${formatBytes(size)} · 已保存到应用文件夹',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (onShare != null)
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: '分享文件',
                onPressed: onShare,
              ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: '关闭',
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// In-session file transfer (v0.4.8), shared by both session pages:
/// offer -> receiver confirms in a dialog -> data -> saved locally.
/// One pending transfer at a time; every transfer needs the receiver's
/// explicit tap, nothing is ever received silently.
mixin _FileTransfer<T extends StatefulWidget> on State<T> {
  SecureChannel get activeSecure;

  bool _fileBusy = false;
  Completer<bool>? _fileAnswer;
  bool _offerOpen = false;
  bool _expectFile = false;
  int _pendingFileSize = 0;
  String _pendingFileName = '';
  Timer? _expectTimer;
  String? _receivedFileName;
  int _receivedFileSize = 0;
  String? _receivedFilePath;

  bool get fileBusy => _fileBusy;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> sendFile() async {
    if (_fileBusy) return;
    final picked = await FilePicker.platform.pickFiles(withData: true);
    final file = picked?.files.single;
    if (file == null || !mounted) return;
    final bytes = file.bytes;
    if (bytes == null) {
      _snack('读不到这个文件。');
      return;
    }
    if (bytes.length > kMaxFileBytes) {
      _snack('文件超过 4 MB，发不了。');
      return;
    }
    setState(() => _fileBusy = true);
    final completer = Completer<bool>();
    _fileAnswer = completer;
    try {
      await activeSecure.sendJson(<String, dynamic>{
        't': 'fileOffer',
        'name': file.name,
        'size': bytes.length,
      });
      final ok = await completer.future
          .timeout(const Duration(seconds: 60), onTimeout: () => false);
      if (ok) {
        await activeSecure.sendJson(<String, dynamic>{
          't': 'fileData',
          'name': file.name,
          'data': base64Encode(bytes),
        });
        _snack('文件已发送。');
      } else {
        _snack('文件没发出去：对方没确认或拒绝了。');
      }
    } catch (_) {
      _snack('文件没发出去：连接有问题。');
    }
    _fileAnswer = null;
    if (mounted) setState(() => _fileBusy = false);
  }

  /// Route a file-transfer message; returns true when handled.
  Future<bool> handleFileMessage(Map<String, dynamic> msg) async {
    // Per-message isolation (v0.6.80): a type-mismatched
    // field from the peer (a 'size' that is not a number,
    // say) must not escape as an uncaught error — the
    // host page awaits this call inside its own guard,
    // but the controller page calls it fire-and-forget,
    // so the guard lives here where both call sites are
    // covered. A throwing message is dropped; the
    // sender's own timeouts remain the backstop, exactly
    // as when this side is killed mid-transfer.
    try {
      switch (msg['t']) {
        case 'fileAnswer':
          // A duplicate answer must not complete an already-
          // completed completer — that throws (v0.6.45).
          final answer = _fileAnswer;
          if (answer != null && !answer.isCompleted) {
            answer.complete(msg['ok'] == true);
          }
          return true;
        case 'fileOffer':
          await _onFileOffer(msg);
          return true;
        case 'fileData':
          await _onFileData(msg);
          return true;
        default:
          return false;
      }
    } catch (_) {
      return true;
    }
  }

  Future<void> _answerOffer(bool ok) async {
    try {
      await activeSecure
          .sendJson(<String, dynamic>{'t': 'fileAnswer', 'ok': ok});
    } catch (_) {
      // A dead channel is handled by the liveness checks.
    }
  }

  Future<void> _onFileOffer(Map<String, dynamic> msg) async {
    final name = sanitizeFileName(msgString(msg, 'name') ?? 'file');
    final size = msgInt(msg, 'size');
    if (size <= 0 || size > kMaxFileBytes || !mounted) {
      await _answerOffer(false);
      return;
    }
    // One offer decision at a time (v0.6.45): a second
    // offer while the confirm dialog is up is refused at
    // once instead of stacking another dialog — the same
    // rule the host applies to join requests (v0.6.40).
    if (_offerOpen) {
      await _answerOffer(false);
      return;
    }
    _offerOpen = true;
    bool? ok;
    try {
      ok = await showM3Dialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('对方想发来文件'),
          content: Text('$name\n${formatBytes(size)}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('拒绝'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('接收'),
            ),
          ],
        ),
      );
    } finally {
      _offerOpen = false;
    }
    if (ok == true) {
      _armFileExpectation(name, size);
      await _answerOffer(true);
    } else {
      await _answerOffer(false);
    }
  }

  /// Arm the receiver-side expectation (v0.6.52): the 接收 tap
  /// covers the file that is about to arrive, not the rest of
  /// the session. The sender sends data immediately after a
  /// true answer, so 60 s — the same budget as the sender's own
  /// answer wait — only ever fires when the sender died or got
  /// stuck; until now the expectation (and the offered size the
  /// received-file card shows) stayed armed forever, and a much
  /// later fileData would still be saved under the stale tap.
  void _armFileExpectation(String name, int size) {
    _expectTimer?.cancel();
    _expectFile = true;
    // The confirmed offer is the ledger for the landing
    // (v0.6.145): the name the user saw in the dialog and
    // the size they confirmed are what the arriving data
    // is checked against and saved under — the data
    // message's own name field no longer takes part.
    _pendingFileName = name;
    _pendingFileSize = size;
    _expectTimer = Timer(const Duration(seconds: 60), () {
      _expectTimer = null;
      if (!_expectFile) return;
      _expectFile = false;
      _pendingFileName = '';
      _pendingFileSize = 0;
      _snack('对方的文件没发过来，这次接收已取消。');
    });
  }

  /// Settle both transfer ledgers when a fresh channel leg
  /// attaches (v0.6.93). The controller page lives across
  /// reconnect legs while the host page is rebuilt per leg,
  /// so on the controller the previous leg's transfer state
  /// would otherwise leak into the new leg:
  /// - an expectation armed by a 接收 tap on the old leg
  ///   stays armed (up to its 60 s timer), and a fileData
  ///   arriving on the new leg would be saved with no tap
  ///   on THIS leg — the tap covered the file that was
  ///   about to arrive on that leg (v0.6.52), never the
  ///   rest of the session, let alone the next leg;
  /// - a send still waiting for its answer can only ever
  ///   be answered on the leg that carried the offer, so
  ///   at a leg change it has already failed: settle it as
  ///   refused and the send flow takes its normal failure
  ///   exit now instead of pinning 发文件 disabled until
  ///   the 60 s timeout lands in the wrong leg.
  /// The host page never calls this: its mixin state is
  /// born and dies with its leg. On the first leg both
  /// ledgers are empty, so the call is a no-op.
  void resetTransferForNewLeg() {
    _expectTimer?.cancel();
    _expectTimer = null;
    _expectFile = false;
    _pendingFileName = '';
    _pendingFileSize = 0;
    final answer = _fileAnswer;
    if (answer != null && !answer.isCompleted) {
      answer.complete(false);
    }
  }

  // This page's own route, captured for popSelfAsSessionEnd
  // (v0.6.67). Same linearization as dispose below: neither
  // session-page state overrides didChangeDependencies, so
  // this mixin version runs for both.
  ModalRoute<dynamic>? _ownRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ownRoute = ModalRoute.of(context);
  }

  /// End-of-session navigation (v0.6.67): dismiss any dialog
  /// this page currently has open (file offer, text prompt),
  /// then pop the page itself, forwarding [result]. A bare
  /// Navigator.pop() at session end used to eat the DIALOG
  /// when one was up and a non-UI path ended the session
  /// (heartbeat loss, peer bye, watchdog): the session was
  /// over — capture stopped, channel destroyed — but its
  /// page stayed on screen with its end button already
  /// spent. With no dialog open this is exactly the old pop.
  void popSelfAsSessionEnd([Object? result]) {
    if (!mounted) return;
    final nav = Navigator.of(context);
    final route = _ownRoute;
    if (route != null && !route.isCurrent) {
      nav.popUntil((r) => r == route);
    }
    nav.pop(result);
  }

  @override
  void dispose() {
    // Both session-page states end their dispose() with
    // super.dispose(), and this mixin sits between them and
    // State in the linearization, so this always runs.
    _expectTimer?.cancel();
    super.dispose();
  }

  Future<void> _onFileData(Map<String, dynamic> msg) async {
    if (!_expectFile) return;
    _expectFile = false;
    _expectTimer?.cancel();
    _expectTimer = null;
    final expectedSize = _pendingFileSize;
    final expectedName = _pendingFileName;
    _pendingFileSize = 0;
    _pendingFileName = '';
    final data = msgString(msg, 'data') ?? '';
    // The landing is bound to the confirmed offer (v0.6.145):
    // a payload that is not exactly the declared size is not
    // what the user tapped 接收 for, so it never reaches the
    // save path; the save itself uses the confirmed name.
    if (!fileDataMatchesOffer(data, expectedSize)) {
      _snack('收到的文件和对方确认的不一致，已拒绝。');
      return;
    }
    String? path;
    try {
      path = await NativeBridge.saveReceivedFile(expectedName, data);
    } catch (_) {
      // A bridge failure is a save failure (v0.6.80):
      // same user-facing path as a null return below.
      path = null;
    }
    if (!mounted) return;
    if (path != null) {
      setState(() {
        _receivedFileName = expectedName;
        // The card reports what actually arrived (v0.6.87),
        // not the size the offer declared.
        _receivedFileSize = receivedFileDisplaySize(data, expectedSize);
        _receivedFilePath = path;
      });
    } else {
      _snack('文件保存失败。');
    }
  }

  /// The received-file card slot (shrinks away when nothing received).
  Widget receivedFileSlot({
    EdgeInsets padding = const EdgeInsets.only(top: 16),
  }) {
    return AnimatedSize(
      duration: motionDuration(context, 300),
      curve: kEmphasizedDecelerate,
      child: _receivedFileName == null
          ? const SizedBox.shrink()
          : Padding(
              padding: padding,
              child: _ReceivedFileCard(
                name: _receivedFileName!,
                size: _receivedFileSize,
                onShare: _receivedFilePath == null
                    ? null
                    : () => NativeBridge.shareFile(_receivedFilePath!),
                onClose: () => setState(() {
                  _receivedFileName = null;
                  _receivedFilePath = null;
                }),
              ),
            ),
    );
  }
}

/// Join-page reject copy (v0.6.177): the reject-reason
/// vocabulary is a closed set of six (code / locked /
/// expired / used / user / busy — the host sends all six,
/// 'busy' on its resume branch). Every member has its own
/// line; anything else a peer sends lands on the generic
/// line WITHOUT interpolation — before v0.6.177 the
/// default branch spliced the peer's raw string into the
/// sentence, so a 'busy' reaching the fresh path showed
/// the English word to the user and any peer could put
/// arbitrary text on this screen in the app's own voice.
String rejectText(String why) {
  switch (why) {
    case 'code':
      return '配对码不对或已失效。';
    case 'locked':
      return '对方配对码已锁定，请对方重新生成。';
    case 'expired':
      return '配对码已过期，请对方重新生成。';
    case 'used':
      return '这个配对码已经用过了，请对方重新生成。';
    case 'user':
      return '对方没有同意这次协助。';
    case 'busy':
      return '对方正忙，稍后再试。';
    default:
      return '连接被拒绝。';
  }
}

/// The big-QR dialog as one stateful whole (v0.6.104): it owns a
/// 1 s tick and re-reads the page's live payload + expiry through
/// the getters, so the QR on screen is never a stale snapshot.
/// Address changes ride the same tick (the page's 2 s poll
/// refreshes the IP; the payload getter picks the new address up
/// here within a second, swapped in place with no transition —
/// the card's own rule since v0.6.56). At expiry it flips to its
/// expired face — QR dimmed, expired line, 关闭 stays live — the
/// same ledger as the big-code dialog (v0.6.99). Silent on
/// purpose: the hosting page's PairingCountdown under the dialog
/// owns the expiry buzz, and the dialog never closes itself.
/// Regeneration cannot happen while it is open (modal route;
/// _regenerate's call sites are setup, the blocked button, and
/// the session-end path), so expiry and address are the only two
/// things it has to track. Opened with the code already expired
/// it lands directly on the expired face and starts no timer.
class _BigQrDialog extends StatefulWidget {
  const _BigQrDialog({required this.payload, required this.expiresAtUnix});

  final String Function() payload;
  final int? Function() expiresAtUnix;

  @override
  State<_BigQrDialog> createState() => _BigQrDialogState();
}

class _BigQrDialogState extends State<_BigQrDialog> {
  Timer? _timer;
  late String _data = widget.payload();

  int get _nowUnix => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  int? get _expiresAt => widget.expiresAtUnix();

  bool get _expired => bigCodeExpired(_expiresAt, _nowUnix);

  int get _left => (_expiresAt ?? 0) - _nowUnix;

  @override
  void initState() {
    super.initState();
    if (!_expired) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _data = widget.payload());
        if (_expired) _timer?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final expired = _expired;
    return AlertDialog(
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          fadeSwitch(
            context: context,
            ms: 200,
            child: Opacity(
              key: ValueKey<bool>(expired),
              opacity: expired ? 0.38 : 1.0,
              child: QrImageView(
                data: _data,
                semanticsLabel: '配对二维码',
                version: QrVersions.auto,
                // Sized to the viewport height (v0.6.168):
                // the fixed 260 side overflowed the dialog
                // on short (landscape) screens; the whole
                // code must stay in one view to be scanned.
                size: bigQrSize(MediaQuery.sizeOf(context).height),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('让对方打开「扫一扫」对准它。'),
          if (_expiresAt != null) ...[
            const SizedBox(height: 8),
            Text(
              expired ? '配对码已失效，请重新生成。' : '还剩 $_left 秒',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: expired ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}

/// Assisted side: shows the pairing code + QR, waits for a join request,
/// and lets the user accept or reject it by device name.
class HostPage extends StatefulWidget {
  const HostPage({super.key});

  @override
  State<HostPage> createState() => _HostPageState();
}

class _HostPageState extends State<HostPage> with WidgetsBindingObserver {
  PairingCode? _pairing;
  HostPairing? _hostPairing;
  // The create() future for the CURRENT pairing (v0.6.65):
  // the hello branch awaits this pair-consistently with
  // _hostPairing. (Pre-v0.6.65 the branch read a _crypto
  // field set from a .then — null at first open, and the
  // ENDED session's object right after a regeneration.)
  Future<SessionCrypto>? _cryptoFuture;
  ServerSocket? _server;
  bool _listenFailed = false;
  // In-flight gate for the listen retry (v0.6.161), same spec
  // as the session page's _startBusy (v0.6.108).
  bool _serverBusy = false;
  String? _ip;
  String _status = '正在准备…';
  JoinRequest? _pending;
  Completer<bool>? _decision;
  bool _sessionActive = false;
  bool _pendingPeerGone = false;
  SessionCrypto? _resumeCrypto;
  ResumeGuard? _resumeGuard;
  // Flipped once by PairingCountdown when the code expires
  // (v0.6.46); starts true because before _setup lands the page
  // presents the not-yet-generated code as expired, exactly as
  // the old build-derived left<=0 did.
  bool _codeExpired = true;
  Timer? _nsdTimer;
  Map<String, dynamic> _nsd = <String, dynamic>{};
  bool _a11y = false;

  // 扫码报号 (v0.6.204): the report token rides the pairing —
  // minted in _regenerate, dead the moment the pairing is.
  // The server lives only while this page does and no
  // session is active; _syncReportServer owns its lifecycle.
  String _reportToken = '';
  final ScanReportServer _reportServer = ScanReportServer();
  bool _reportBusy = false;
  bool _reportFailed = false;
  String? _scannedIp;
  String? _expectedGuestIp;

  /// Tier states feeding the status-card input line
  /// (v0.6.60): read and refreshed together with _a11y, so
  /// the line can name a working tier instead of claiming
  /// the peer can only watch. Unknown reads as not
  /// authorized until the first real read lands.
  String _rootStatus = 'unavailable';
  String _shizukuStatus = 'unavailable';
  String _customName = '';
  List<SessionRecord> _history = <SessionRecord>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setup();
    SessionHistory.load().then((h) {
      if (mounted) setState(() => _history = h);
    });
    _nsdTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      final s = await NativeBridge.nsdStatus();
      final ip = await NativeBridge.localIp();
      if (!mounted) return;
      // Identical polls skip the rebuild (v0.6.47): _nsd holds
      // only scalars, and every reader depends on the values.
      // The local IP rides the same tick (v0.6.56): it used to
      // be fetched once in _setup, so after a Wi-Fi switch the
      // QR payload, the share text and the broadcast line kept
      // offering the dead old address while discovery (which
      // the network callback restarts) had long recovered. A
      // failed lookup keeps the old value rather than blanking
      // the display.
      final ipChanged = ip != null && ip.isNotEmpty && ip != _ip;
      if (!mapEquals(_nsd, s) || ipChanged) {
        setState(() {
          _nsd = s;
          if (ipChanged) _ip = ip;
        });
        // The report server binds the address itself
        // (v0.6.204): a Wi-Fi switch moves it too.
        if (ipChanged) _syncReportServer();
      }
    });
  }

  // Pure copy table lives in lan_session.dart (v0.6.92),
  // next to its joiner-side twin discoveryStatusText.
  String get _broadcastText => hostBroadcastText(
      bridgeMapString(_nsd, 'hostState'), _nsd['hostError'], _ip);

  Future<void> _setup() async {
    _ip = await NativeBridge.localIp();
    _a11y = await NativeBridge.accessibilityEnabled();
    _rootStatus = await NativeBridge.rootStatus();
    _shizukuStatus = await NativeBridge.shizukuStatus();
    final customName = await AppSettings.deviceName();
    _customName = customName;
    // Left mid-setup (v0.6.88): start nothing — dispose
    // already ran and found nothing to stop or close. The
    // check sits immediately before the call with no await
    // in between, so when the page IS alive at issuance, a
    // later dispose's stop lands after this start on the
    // platform channel and still wins.
    if (!mounted) return;
    await NativeBridge.startNsdHost(customName.isEmpty ? null : customName);
    final listening = await _startServer();
    _regenerate();
    await _syncReportServer();
    if (mounted) {
      setState(() {
        _listenFailed = !listening;
        // A failed start used to be overwritten by the waiting
        // text right below it (pre-v0.6.13): the page looked
        // fine while nobody could connect. The failure now
        // stays visible until a retry succeeds.
        _status = listening ? '把码给对方，等对方连接。' : '监听没能启动，对方连不进来。';
      });
    }
  }

  /// Starts the listen socket peers connect to. Split out of
  /// _setup (v0.6.13) so a failed start can be retried from the
  /// status card. shared binding lets a quick leave/re-enter
  /// rebind the port instead of failing while the previous
  /// listener's connections are still draining.
  Future<bool> _startServer() async {
    try {
      final server = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        sessionPort,
        shared: true,
      );
      if (!mounted) {
        // The page left while the bind was in flight
        // (v0.6.88): dispose already ran and found no
        // server to close, so close this one here instead
        // of leaving a listener nobody owns — with the
        // shared binding, a later page's peers could be
        // routed to it and hang on a dead state.
        await server.close();
        return false;
      }
      _server = server;
      _server!.listen(_onSocket);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Retry after a failed listen start (v0.6.13).
  Future<void> _retryServer() async {
    // In-flight gate (v0.6.161): this was the page's last
    // unguarded async flow (the v0.6.103/108 family). The
    // button stays live during the bind await, and a double
    // tap binds TWO listeners — shared:true lets both
    // succeed, _server keeps only the second, and dispose
    // closes only that one. The leaked listener keeps
    // answering hellos against this dead page's pairing: a
    // joiner holding the LIVE page's code can be routed to
    // it and refused as a wrong code (counted against the
    // dead pairing's lock, too).
    if (_serverBusy) return;
    _serverBusy = true;
    try {
      final ok = await _startServer();
      if (!mounted) return;
      setState(() {
        _listenFailed = !ok;
        _status = ok ? '把码给对方，等对方连接。' : '监听没能启动，对方连不进来。';
      });
    } finally {
      if (mounted) _serverBusy = false;
    }
  }

  void _regenerate() {
    final pairing = SecurityCore.instance.generatePairing();
    _pairing = pairing;
    _hostPairing = HostPairing(pairing.code, pairing.expiresAtUnix);
    _codeExpired = false;
    _cryptoFuture = SessionCrypto.create();
    // The report token rotates with the pairing (v0.6.204):
    // the old scan-report URL dies here, the server reads the
    // token through a closure so no restart is needed.
    _reportToken = mintReportToken();
  }

  /// Owns the 扫码报号 server's lifecycle (v0.6.204): runs
  /// only while this page is alive, has an address, and no
  /// session is active. Called after setup, after an IP
  /// change, and around session pushes; dispose stops it
  /// directly. The busy gate mirrors _retryServer's
  /// (v0.6.161): overlapping starts must not stack listeners.
  Future<void> _syncReportServer() async {
    if (_reportBusy) return;
    _reportBusy = true;
    try {
      final ip = _ip;
      if (!mounted || ip == null || _sessionActive) {
        await _reportServer.stop();
        return;
      }
      final ok = await _reportServer.start(
        bindIp: ip,
        token: () => _reportToken,
        hostIp: () => _ip ?? '',
        sessionPort: sessionPort,
        onVisit: (visitorIp) {
          if (!mounted) return;
          setState(() => _scannedIp = visitorIp);
        },
      );
      if (!mounted) {
        // The page left while the bind was in flight
        // (v0.6.88 shape): no listener outlives its page.
        await _reportServer.stop();
        return;
      }
      final failed = !ok;
      if (failed != _reportFailed) {
        setState(() => _reportFailed = failed);
      }
    } finally {
      _reportBusy = false;
    }
  }

  /// The value the accept's 'a11y' field carries (v0.6.59):
  /// whether ANY input path works right now — accessibility,
  /// or the Root / Shizuku tier (dispatch routes Root >
  /// Shizuku > accessibility, so a tier lands input with
  /// accessibility off). All three reads are passive and
  /// fresh at accept time; the root read never executes su.
  /// One implementation for the fresh and resume accepts.
  Future<bool> _acceptInputCapable() async {
    final a11y = await NativeBridge.accessibilityEnabled();
    final root = await NativeBridge.rootStatus();
    final shizuku = await NativeBridge.shizukuStatus();
    return acceptInputCapable(
        a11y: a11y, rootStatus: root, shizukuStatus: shizuku);
  }

  Future<void> _onSocket(Socket socket) async {
    final channel = FrameChannel(socket);
    // First-frame deadline (v0.6.79): a peer that connects
    // but never sends a hello/resume — or sends only
    // undecodable or non-handshake frames, both silently
    // dropped below — would otherwise hold this socket,
    // channel and subscription on the host forever; a LAN
    // listener cannot let silent sockets accumulate. The
    // timer lives in this socket's closure, not the page's
    // lifecycle, so it still reaps after the page is gone.
    // A greeted socket is off this clock: a pending request
    // waits for the user's tap under the decision /
    // peer-gone / dispose settlement, and a session owns
    // its channel outright.
    final greetTimer = Timer(kHandshakeTimeout, () {
      unawaited(channel.destroy());
    });
    channel.messages.listen((payload) async {
      try {
        Map<String, dynamic> msg;
        try {
          msg = jsonDecode(utf8.decode(payload)) as Map<String, dynamic>;
        } catch (_) {
          return;
        }
        if (msg['t'] == 'hello' || msg['t'] == 'resume') {
          greetTimer.cancel();
        }
        if (msg['t'] == 'resume') {
          // The peer name is decoded first, totally
          // (v0.6.132): it used to be read with a cast
          // AFTER the session slot was claimed and the
          // accept sent, so a wrong-typed name threw into
          // the outer catch — which rolls nothing back —
          // and stranded the claim with no session behind
          // it, wedging this host busy for the page's life.
          // Fallback unified with the fresh-hello path in
          // v0.6.211: one missing-name fact, one placeholder
          // (the app-wide canonical generic device name).
          final peerName = msgString(msg, 'name') ?? '对方设备';
          // One session at a time, resumes included
          // (v0.6.72): the hello branch got its busy gate
          // in v0.6.40, but the previous leg's ResumeGuard
          // stays armed for its whole 30 s window even
          // while a NEW session — a fresh pairing with
          // another controller, or an earlier resume — is
          // already running. Without this check the old
          // controller's reconnect loop would be accepted
          // on top of it and two host session pages would
          // pump frames and inject input at once. The
          // check runs BEFORE guard.accept so a refused
          // resume does not burn the guard's resume
          // count; the controller retries until its own
          // deadline and then ends as peer-gone, which is
          // honest — its session was superseded.
          if (_sessionActive) {
            channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'busy'});
            // Terminal answer: the host closes its side
            // too (v0.6.79). destroy() flushes first, so
            // the reject is not truncated; the joiner's
            // retries always arrive on fresh sockets.
            await channel.destroy();
            return;
          }
          final guard = _resumeGuard;
          final resumeCrypto = _resumeCrypto;
          final nowR = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          if (guard == null ||
              resumeCrypto == null ||
              !guard.accept(msgString(msg, 'fp') ?? '', nowR)) {
            channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'code'});
            await channel.destroy();
            return;
          }
          // Claim the session slot synchronously, before
          // the first await below: two resumes arriving
          // together must not both pass the busy check
          // while the flag is still false. The claim is
          // guarded: if the input-capability read throws,
          // nothing was sent and no session started, so
          // the slot is released again instead of wedging
          // the busy gate shut (v0.6.73).
          _sessionActive = true;
          _syncReportServer();
          // Re-report the input-path state on every leg
          // (v0.6.59): it may have been toggled during the
          // break, and the controller's hint otherwise keeps
          // the first leg's value for the whole session.
          final bool resumeA11y;
          try {
            resumeA11y = await _acceptInputCapable();
          } catch (_) {
            _sessionActive = false;
            _syncReportServer();
            // Nothing was sent; close the socket so the
            // joiner fails at once instead of hanging on
            // a host that keeps holding it (v0.6.79).
            await channel.destroy();
            return;
          }
          channel.sendJson(<String, dynamic>{
            't': 'accept',
            'resume': true,
            'a11y': resumeA11y,
          });
          final secure = SecureChannel(channel, resumeCrypto);
          if (!mounted) {
            // The slot was claimed above, but no session
            // ever started — release it again (v0.6.72).
            _sessionActive = false;
            _syncReportServer();
            // The accept already went out, but nobody owns
            // this channel now: close it so the joiner's
            // leg ends at once instead of idling until its
            // watchdog notices (v0.6.79).
            await channel.destroy();
            return;
          }
          final resumeResult = await Navigator.of(context).push<String>(
            MaterialPageRoute<String>(
              builder: (_) => HostSessionPage(
                secure: secure,
                controllerName: peerName,
                fingerprint: resumeCrypto.fingerprint,
              ),
            ),
          );
          _sessionActive = false;
          _syncReportServer();
          await _reloadHistory();
          // The input states may have changed mid-session;
          // the status card is the guidance for the NEXT
          // session, so refresh it on return too (v0.6.64).
          _refreshInputState();
          if (mounted) {
            // Same end-of-session copy as the fresh path
            // (v0.6.33): a resumed session that drops again
            // must say the connection broke, not read like a
            // normal end. The resume guard is NOT re-armed
            // and the code is NOT regenerated here — the
            // window stays anchored at the first disconnect
            // and the on-screen code was already refreshed
            // when the original session ended (audit card).
            setState(() => _status = hostSessionEndText(resumeResult));
          }
          return;
        }
        if (msg['t'] != 'hello') return;
        // Capture the pairing and its crypto future as a
        // pair, then wait for the crypto minted for THIS
        // code (v0.6.65): reading the _crypto field here
        // either rejected a correct code as wrong (still
        // null at first open) or silently reused the ended
        // session's keypair (right after a regeneration).
        // create() is cheap (FFI keypair / one platform
        // X25519), and this handler is per-socket async, so
        // awaiting never stalls the listener. Verify still
        // runs exactly once, after the wait.
        final hp = _hostPairing;
        final cryptoFuture = _cryptoFuture;
        if (hp == null || cryptoFuture == null) {
          channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'code'});
          await channel.destroy();
          return;
        }
        final crypto = await cryptoFuture;
        // Regeneration straddle (v0.6.142): the pairing was
        // captured before the await above, and the 重新生成
        // button stays live until a request is pending, so
        // the owner can kill this code while its hello is in
        // flight — the captured pairing must not verify it
        // after the swap. A pairing that is no longer the
        // page's pairing verifies nothing: reject with the
        // plain code reason, the same terminal shape as a
        // wrong code (v0.6.79). Identity, not value: the
        // pairing object is the ledger (two pairings can
        // share an expiry second, never a body). Between
        // this check and verify there is no await, so no
        // second window opens.
        if (!identical(hp, _hostPairing)) {
          channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'code'});
          await channel.destroy();
          return;
        }
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final result = hp.verify(msgString(msg, 'code') ?? '', now);
        if (result != 'ok') {
          channel.sendJson(<String, dynamic>{
            't': 'reject',
            'why': result == 'wrong' ? 'code' : result,
          });
          // Terminal answer, host closes its side too
          // (v0.6.79): a refused socket must not linger
          // here still feeding frames into this handler —
          // the conversation is over, and a legitimate
          // joiner's next attempt uses a fresh socket
          // anyway. destroy() flushes the reject first.
          await channel.destroy();
          return;
        }
        Uint8List peerPublic;
        try {
          peerPublic = unb64(msg['pub'] as String);
        } catch (_) {
          channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'code'});
          await channel.destroy();
          return;
        }
        // One decision at a time (v0.6.40): while a request
        // is waiting for the user's tap, or a session page
        // is up, a further verified hello is refused at
        // once with the plain 'user' reason. It must never
        // replace the pending request (the first joiner
        // would be orphaned with no answer at all) or queue
        // invisibly under a session page. The code verify
        // above ran first, so wrong-code counting and the
        // lock behave exactly as before.
        if (hostBusyForNewRequest(
            hasPending: _pending != null, sessionActive: _sessionActive)) {
          channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'user'});
          await channel.destroy();
          // The verify above CONSUMED the single-use code
          // (v0.6.161): reachable with a verified hello only
          // while a session is up — in practice a resumed
          // leg, whose end does NOT regenerate (v0.6.33
          // assumed resume leaves the on-screen code alone,
          // but a fresh hello inside the window spends it).
          // Swap in a fresh code now: the fields change
          // silently under the session page (its crypto and
          // the ResumeGuard are separate objects), and the
          // page the user returns to shows a live code
          // instead of a spent one presented as live.
          _regenerate();
          return;
        }
        final request = JoinRequest(
          deviceName: msgString(msg, 'name') ?? '对方设备',
          peerPublic: peerPublic,
          channel: channel,
          crypto: crypto,
          remoteAddress: socket.remoteAddress.address,
        );
        if (!mounted) {
          // The page is gone before the request could be
          // shown: nobody will ever decide on this socket,
          // so close it — the joiner's reply stream ends
          // and it stops waiting at once (v0.6.79).
          await channel.destroy();
          return;
        }
        setState(() {
          _pending = request;
          _status = '收到协助请求，请确认是否同意。';
        });
        // One haptic tap per request (v0.5.2): noticeable on a desk
        // or in a pocket; follows the system haptics setting.
        HapticFeedback.mediumImpact();
        final completer = Completer<bool>();
        _decision = completer;
        _pendingPeerGone = false;
        final accepted = await completer.future;
        if (!accepted) {
          // The reject goes out even when this page is
          // already gone: dispose() completes the decision
          // with false, and the joiner must hear it instead
          // of hanging until its own timeout (v0.6.40).
          // FrameChannel.send never throws.
          channel.sendJson(<String, dynamic>{'t': 'reject', 'why': 'user'});
          // And the socket itself closes (v0.6.79): this
          // continuation runs regardless of mounted, so
          // the dispose case is covered by the same line —
          // _server.close() in dispose only closes the
          // listener, never an accepted socket.
          await channel.destroy();
          if (mounted) {
            // The status line follows the cause (v0.6.42):
            // it used to keep claiming a request was still
            // waiting even after the request had ended.
            final peerGone = _pendingPeerGone;
            _pendingPeerGone = false;
            // The rejected requester verified against the
            // on-screen code, which consumed it (v0.6.161):
            // issue a fresh one, the same rule the accepted
            // path applies when its session ends — otherwise
            // the card keeps presenting a spent code as live
            // and the next person reads it into a 'used'
            // refusal this page never mentions.
            _regenerate();
            setState(() {
              _pending = null;
              _status = hostRejectStatusText(peerGone: peerGone);
            });
          }
          return;
        }
        if (!mounted) {
          // Agreed, but the page vanished before the
          // session could start: nothing was sent yet, so
          // close the socket — the joiner's reply stream
          // ends and it stops waiting at once instead of
          // hanging until its own timeout (v0.6.79).
          await channel.destroy();
          return;
        }
        setState(() => _pending = null);
        // Claim the session slot the moment the decision
        // is made (v0.6.73): the awaits below (derive +
        // input-capability reads + device name) leave a
        // window where the pending gate is already down
        // and the slot is still unclaimed — and the
        // PREVIOUS leg's resume guard is still armed
        // until this session ends and replaces it, so the
        // old controller's reconnect could pass both the
        // v0.6.72 busy check and guard.accept and stack
        // its session page under this one. Same claim
        // rule as the resume branch: whoever commits
        // first, claims first.
        _sessionActive = true;
        _syncReportServer();
        try {
          await crypto.derive(peerPublic);
          // Tell the controller whether input can land at all
          // (v0.5.0; since v0.6.59 the value covers the Root /
          // Shizuku tiers too, not accessibility alone): read
          // fresh at accept time, rides along with the accept.
          // The host's own name rides along the same way (v0.6.51),
          // so scan/manual connects know who they reached, not
          // just picked connects.
          final a11yNow = await _acceptInputCapable();
          final hostName = await AppSettings.effectiveDeviceName(
              await NativeBridge.deviceName());
          channel.sendJson(<String, dynamic>{
            't': 'accept',
            'pub': b64(crypto.publicKey),
            'a11y': a11yNow,
            'name': hostName,
          });
        } catch (_) {
          // The session never started (a derivation or
          // bridge read failed): release the claim instead
          // of wedging the busy gate shut (v0.6.73). The
          // joiner hears nothing and times out honestly.
          _sessionActive = false;
          _syncReportServer();
          await channel.destroy();
          // The code was still consumed by the verify
          // (v0.6.161): swap in a fresh one and put the
          // status line back to waiting — it otherwise keeps
          // claiming a request is waiting for a decision
          // that already failed. _regenerate is field-only,
          // safe even if the page is on its way out.
          _regenerate();
          if (mounted) {
            setState(() => _status = '把码给对方，等对方连接。');
          }
          return;
        }
        final secure = SecureChannel(channel, crypto);
        if (!mounted) {
          // The slot was claimed at decision time, but
          // no session ever started — release it again
          // (v0.6.73).
          _sessionActive = false;
          _syncReportServer();
          // The accept already went out; close the
          // orphaned channel so the joiner's leg ends at
          // once (v0.6.79, same as the resume twin above).
          await channel.destroy();
          return;
        }
        final sessionResult = await Navigator.of(context).push<String>(
          MaterialPageRoute<String>(
            builder: (_) => HostSessionPage(
              secure: secure,
              controllerName: request.deviceName,
              fingerprint: crypto.fingerprint,
            ),
          ),
        );
        _sessionActive = false;
        _syncReportServer();
        await _reloadHistory();
        // Same return refresh as the resume path (v0.6.64).
        _refreshInputState();
        // Arm a 30 s resume window for this controller (same session key
        // only; the pairing code itself stays single-use).
        _resumeCrypto = crypto;
        _resumeGuard = ResumeGuard(
          fingerprint: crypto.fingerprint,
          expiresAtUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000 +
              ResumeGuard.windowSeconds,
        );
        // Code was single-use: issue a fresh one for any next session.
        _regenerate();
        if (mounted) {
          setState(() => _status = hostSessionEndText(sessionResult));
        }
      } catch (_) {
        // One bad socket must never affect the listener or others.
      }
    }, onDone: () {
      greetTimer.cancel();
      // If the socket that just died belonged to the request
      // still waiting for a decision, that requester is gone
      // (v0.6.42): settle the decision so the card clears
      // instead of sitting there — and, since v0.6.40, busy-
      // refusing every later request. Scoped by channel
      // identity: accepted sessions and busy-refused sockets
      // never match the pending request.
      // The isCompleted guard matters: dispose() also
      // completes the decision, and completing a completer
      // twice throws — whichever path settles first wins.
      if (identical(_pending?.channel, channel) &&
          _decision != null &&
          !_decision!.isCompleted) {
        _pendingPeerGone = true;
        _decide(false);
      }
    }, onError: (_, __) {
      // Same landing as onDone (v0.6.150): this listener was
      // the last message-stream subscriber without an error
      // landing — the two session pages hold identical
      // done/error contracts (host page from the start, the
      // controller aligned in v0.6.148). No error event can
      // reach here today (FrameChannel turns socket errors
      // into close, so this stream only ever closes), but if
      // the framing layer ever emitted one, the pending
      // decision and the greet timer would otherwise never
      // settle on the error path and the error itself would
      // surface as an uncaught async error.
      greetTimer.cancel();
      if (identical(_pending?.channel, channel) &&
          _decision != null &&
          !_decision!.isCompleted) {
        _pendingPeerGone = true;
        _decide(false);
      }
    });
  }

  void _decide(bool ok) {
    _decision?.complete(ok);
    _decision = null;
  }

  /// Re-register the NSD broadcast without leaving the page (v0.4.7):
  /// for when the router changed or the broadcast got stuck and the
  /// other side cannot find this phone.
  Future<void> _rebroadcast() async {
    await NativeBridge.stopNsdHost();
    await NativeBridge.startNsdHost(_customName.isEmpty ? null : _customName);
    if (mounted) {
      setState(() => _nsd = <String, dynamic>{'hostState': 'registering'});
    }
  }

  /// This page's card shows only sessions where this phone was
  /// assisted (v0.6.7); guest records live on the JoinPage card.
  List<SessionRecord> get _hostHistory =>
      _history.where((r) => !r.isGuest).toList();

  /// Session records are written by HostSessionPage itself (v0.4.4,
  /// it also holds the reported frame rate); this page only reads
  /// them back for display. Records stay on this device only.
  Future<void> _reloadHistory() async {
    final h = await SessionHistory.load();
    if (mounted) setState(() => _history = h);
  }

  Future<void> _clearHistory() async {
    final ok = await showM3Dialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('清除协助记录？'),
        content: const Text('只清除这台手机上「别人协助你」的记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: _destructiveConfirmStyle(ctx),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // Per-direction clear (v0.6.8): guest records stay in storage,
    // so reload the full list instead of blanking the state.
    await SessionHistory.clearRole('host');
    await _reloadHistory();
  }

  /// Delete one history record, with undo (v0.6.5) — same pattern
  /// as recent-device single delete.
  Future<void> _removeHistoryRecord(SessionRecord r) async {
    // Fresh snapshot for the undo restore, like the JoinPage
    // twin (v0.6.66): the in-memory _history happens to be
    // current at any tappable moment (reload-on-pop), but
    // the undo must not depend on that discipline.
    final before = await SessionHistory.load();
    await SessionHistory.remove(r);
    final now = await SessionHistory.load();
    if (!mounted) return;
    setState(() => _history = now);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('已删除一条协助记录。'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () async {
            await SessionHistory.saveAll(before);
            final restored = await SessionHistory.load();
            if (mounted) setState(() => _history = restored);
          },
        ),
      ),
    );
  }

  /// Share the local session history as plain text (v0.4.9). Names,
  /// dates and durations only — no addresses, no codes. Body built
  /// by historyShareText (v0.6.19, shared with the guest side).
  Future<void> _shareHistory() async {
    await NativeBridge.shareText(historyShareText(_hostHistory));
  }

  /// The pairing QR payload, assembled from the live fields. The
  /// card's small QR and the big-QR dialog both read it through
  /// here, so the two surfaces can never drift apart (v0.6.104).
  String get _qrData => jsonEncode(<String, dynamic>{
        'ip': _ip ?? '',
        'port': sessionPort,
        'code': _pairing?.code ?? '',
      });

  /// Big view of the pairing QR (v0.4.9): display only. Since
  /// v0.6.104 the dialog re-reads the live payload and expiry
  /// through these getters instead of freezing the string at tap
  /// time — before, the code could expire (or the address change
  /// after a Wi-Fi switch) while the big QR sat on screen, and it
  /// kept presenting the dead snapshot with no indication: the
  /// same two-ledger shape the big-code dialog had until v0.6.99.
  void _showBigQr() {
    showM3Dialog<void>(
      context: context,
      builder: (_) => _BigQrDialog(
        payload: () => _qrData,
        expiresAtUnix: () => _hostPairing?.expiresAtUnix,
      ),
    );
  }

  void _copyCode() {
    final code = _pairing?.code;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('配对码已复制。')),
    );
  }

  void _shareCode() {
    final code = _pairing?.code;
    if (code == null) return;
    final ip = _ip;
    NativeBridge.shareText(ip == null
        ? 'TuxunAssist 配对码 $code，5 分钟内有效'
        : 'TuxunAssist 配对码 $code，5 分钟内有效，地址 $ip');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Records are written by the session page when a session
    // ends; if this page sat in the stack meanwhile, pick the
    // new state up when the app comes back (v0.6.12).
    if (state != AppLifecycleState.resumed) return;
    _reloadHistory();
    _refreshInputState();
  }

  /// The status card's input line is read once in _setup;
  /// the 去开启 button re-reads it on its own path, but
  /// toggling the service in system settings directly
  /// (this page waiting in the stack) only becomes visible
  /// here (v0.6.58). Since v0.6.60 the refresh covers the
  /// Root / Shizuku tier states too — the line speaks of
  /// input capability, not accessibility alone. Session
  /// behaviour never depended on this copy — accept reads
  /// the state fresh (v0.5.0).
  Future<void> _refreshInputState() async {
    final a11y = await NativeBridge.accessibilityEnabled();
    final root = await NativeBridge.rootStatus();
    final shizuku = await NativeBridge.shizukuStatus();
    if (!mounted) return;
    if (a11y == _a11y && root == _rootStatus && shizuku == _shizukuStatus) {
      return;
    }
    setState(() {
      _a11y = a11y;
      _rootStatus = root;
      _shizukuStatus = shizuku;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nsdTimer?.cancel();
    _decision?.complete(false);
    _server?.close();
    // The report server dies with the page (v0.6.204):
    // no scan-report listener ever runs in the background.
    _reportServer.stop();
    NativeBridge.stopNsdHost();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expired = _codeExpired;
    final qrData = _qrData;
    // The expiry this frame's countdown counts to (v0.6.142):
    // captured per build so the countdown's expiry flip can
    // tell whether it still belongs to the pairing on screen
    // after a regeneration swapped it.
    final countdownExpiry = _hostPairing?.expiresAtUnix;
    return Scaffold(
      appBar: AppBar(title: const Text('请求协助')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.pin),
                      const SizedBox(width: 8),
                      Text('我的配对码',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, 300),
                      reverseDuration: motionDuration(context, 200),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: CurvedAnimation(
                            parent: animation, curve: kEmphasizedDecelerate),
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.96, end: 1.0).animate(
                              CurvedAnimation(
                                  parent: animation,
                                  curve: kEmphasizedDecelerate)),
                          child: child,
                        ),
                      ),
                      child: Text(
                        expired ? '已过期' : (_pairing?.code ?? '------'),
                        key: ValueKey<String>(
                            expired ? 'expired' : (_pairing?.code ?? '')),
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: expired
                        ? const Text('配对码已失效，请重新生成。')
                        : PairingCountdown(
                            key: ValueKey<int>(countdownExpiry!),
                            expiresAtUnix: countdownExpiry,
                            onExpired: () {
                              // A stale countdown belonging to the
                              // pairing this frame replaced must not
                              // flip the new code to expired
                              // (v0.6.142).
                              if (mounted &&
                                  pairingExpiryFlipApplies(countdownExpiry,
                                      _hostPairing?.expiresAtUnix)) {
                                setState(() => _codeExpired = true);
                              }
                            },
                          ),
                  ),
                  // A dead listener must not hide behind a
                  // live-looking code (v0.6.353): the status
                  // card below already says the listen failed,
                  // but the big code above it reads as usable
                  // — this line says so right under the code.
                  // It quotes the retry button's name exactly,
                  // and takes the status line's plain face: no
                  // fresh TextStyle here, the text-style census
                  // pins seven literals.
                  if (_listenFailed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        '监听没起来，这个码现在连不上，先点下面的「重新开启监听」。',
                      ),
                    ),
                  const SizedBox(height: 12),
                  // Two deliberate rows, not a Wrap (v0.6.317):
                  // five default buttons flowed 2+3 on a 392dp
                  // phone and 2+2+1 on a 360dp phone. Row 1 is
                  // the code actions, row 2 the display actions.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        // While a request waits for a decision
                        // the code must not change under it
                        // (v0.6.40): regenerating would swap
                        // the pairing and orphan the waiting
                        // requester.
                        onPressed: _pending == null
                            ? () => setState(_regenerate)
                            : null,
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('重新生成'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            expired || _pairing == null ? null : _copyCode,
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.content_copy, size: 16),
                        label: const Text('复制'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            expired || _pairing == null ? null : _shareCode,
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.share, size: 16),
                        label: const Text('分享'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: expired || _pairing == null
                            ? null
                            : () => showBigCodeDialog(context, _pairing!.code,
                                expiresAtUnix: _hostPairing?.expiresAtUnix),
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.format_size, size: 16),
                        label: const Text('大字'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: expired || _pairing == null
                            ? null
                            : () => speakPairingCode(context, _pairing!.code),
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.volume_up, size: 16),
                        label: const Text('朗读'),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Center(
                    // Spoken name for the tappable code
                    // (v0.6.173): the QR paints no text, so
                    // without this the button reaches a
                    // screen reader with no label at all.
                    child: Semantics(
                      button: true,
                      label: '放大配对二维码',
                      child: InkWell(
                        // Same disable rule as the button row above
                        // (v0.6.105): an expired code's QR is not
                        // tappable, matching 复制/分享/大字/朗读.
                        onTap: expired || _pairing == null
                            ? null
                            : () => _showBigQr(),
                        borderRadius: BorderRadius.circular(12),
                        // Expired face, same spec as the two big
                        // dialogs (v0.6.99/v0.6.104): the QR dims to
                        // 0.38 over 200 ms instead of presenting a
                        // dead code at full strength under the
                        // card's own 已过期 line.
                        child: AnimatedOpacity(
                          opacity: expired ? 0.38 : 1.0,
                          duration: motionDuration(context, 200),
                          curve: kEmphasizedDecelerate,
                          child: QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            size: 180,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text('或扫码连接（${_ip ?? '获取中'}）'),
                  ),
                  const SizedBox(height: 8),
                  Text('安全核心：${SecurityCore.instance.backendName}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.qr_code_2),
                      const SizedBox(width: 8),
                      Text('扫码报号',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('对方用自带相机扫一扫，就能看到他的号码。'),
                  if (_reportFailed) ...[
                    const SizedBox(height: 12),
                    const Text('扫码报号暂时不可用。'),
                  ] else ...[
                    const SizedBox(height: 12),
                    Center(
                      // Same expired face as the pairing QR
                      // (v0.6.204): the token dies with the
                      // pairing, so the web QR dims on the
                      // same 0.38 / 200 ms spec.
                      child: _ip == null
                          ? const SizedBox.square(dimension: 180)
                          : AnimatedOpacity(
                              opacity: expired ? 0.38 : 1.0,
                              duration: motionDuration(context, 200),
                              curve: kEmphasizedDecelerate,
                              child: QrImageView(
                                data: buildReportUrl(_ip!, _reportToken),
                                version: QrVersions.auto,
                                size: 180,
                              ),
                            ),
                    ),
                  ],
                  fadeSwitch(
                    context: context,
                    ms: 200,
                    child: _scannedIp == null
                        ? const SizedBox.shrink(
                            key: ValueKey<String>('no-visit'))
                        : Padding(
                            key: ValueKey<String>('visit-$_scannedIp'),
                            padding: const EdgeInsets.only(top: 12),
                            child: Row(
                              children: [
                                const Icon(Icons.phone_android),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                      '刚刚扫码的设备：$_scannedIp（号码 ${reportTail(_scannedIp!) ?? '?'}）'),
                                ),
                                if (_expectedGuestIp == _scannedIp)
                                  const Text('已带入')
                                else
                                  TextButton(
                                    onPressed: () => setState(
                                        () => _expectedGuestIp = _scannedIp),
                                    child: const Text('带入'),
                                  ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: motionDuration(context, 300),
            reverseDuration: motionDuration(context, 200),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: CurvedAnimation(
                  parent: animation, curve: kEmphasizedDecelerate),
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0, -0.04), end: Offset.zero)
                    .animate(CurvedAnimation(
                        parent: animation, curve: kEmphasizedDecelerate)),
                child: child,
              ),
            ),
            child: _pending == null
                ? const SizedBox.shrink(key: ValueKey<String>('no-request'))
                : Column(
                    key: const ValueKey<String>('request'),
                    children: [
                      const SizedBox(height: 16),
                      Card(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.person_add_alt),
                                  const SizedBox(width: 8),
                                  Text('协助请求',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                  '「${_pending!.deviceName}」想协助您，同意后能看您的屏幕并操作。'),
                              if (_expectedGuestIp != null &&
                                  _pending!.remoteAddress ==
                                      _expectedGuestIp) ...[
                                const SizedBox(height: 4),
                                const Text('刚刚扫码的就是这台。'),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () => _decide(true),
                                      child: const Text('同意'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _decide(false),
                                      child: const Text('拒绝'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fadeSwitch(
                    context: context,
                    ms: 200,
                    child: Text(
                      _status,
                      key: ValueKey<String>(_status),
                    ),
                  ),
                  const SizedBox(height: 4),
                  fadeSwitch(
                    context: context,
                    ms: 200,
                    child: Text(
                      _broadcastText,
                      key: ValueKey<String>(_broadcastText),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (_listenFailed)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _serverBusy ? null : _retryServer,
                        child: const Text('重新开启监听'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(hostInputStatusText(
                    a11y: _a11y,
                    rootStatus: _rootStatus,
                    shizukuStatus: _shizukuStatus,
                  )),
                  if (!_a11y)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () async {
                          await NativeBridge.openAccessibilitySettings();
                          await _refreshInputState();
                        },
                        child: const Text('去开启无障碍'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _rebroadcast,
                    icon: const Icon(Icons.campaign),
                    label: const Text('重新广播'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.history),
                      const SizedBox(width: 8),
                      Text('协助记录',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      if (_hostHistory.isNotEmpty)
                        IconButton(
                          onPressed: _shareHistory,
                          icon: const Icon(Icons.share_outlined),
                          tooltip: '分享记录',
                        ),
                      if (_hostHistory.isNotEmpty)
                        TextButton(
                          onPressed: _clearHistory,
                          child: const Text('清除'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (_hostHistory.isEmpty)
                    Row(
                      children: [
                        Icon(Icons.history_outlined,
                            color: Theme.of(context).colorScheme.outline),
                        const SizedBox(width: 8),
                        const Text('还没有协助记录。'),
                      ],
                    )
                  else ...[
                    Text('${historySummary(_hostHistory)} · 左滑可删单条。',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    for (final (i, r) in _hostHistory.indexed) ...[
                      Dismissible(
                        key: ValueKey<String>(
                            'hist-${r.startedUnix}-${r.peerName}-${r.durationSeconds}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Icon(
                            Icons.delete_outline,
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                        confirmDismiss: (_) => showM3Dialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            scrollable: true,
                            title: const Text('删除这条协助记录？'),
                            content: const Text('只删这台手机上的这条记录。'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('取消'),
                              ),
                              FilledButton(
                                style: _destructiveConfirmStyle(ctx),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('删除'),
                              ),
                            ],
                          ),
                        ),
                        onDismissed: (_) => _removeHistoryRecord(r),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_outline),
                          title: Text(r.peerName),
                          subtitle: Text(
                              '${formatSessionTime(r.startedUnix)} · ${formatDuration(r.durationSeconds)}'
                              '${r.fps != null && r.fps! > 0 ? ' · ${formatFps(r.fps!)}' : ''}'
                              '${sessionAlertsSuffix(r)}'),
                        ),
                      ),
                      // Divider sits outside the Dismissible
                      // (v0.6.318, same as the recents list in
                      // v0.6.316): a swipe must not carry it,
                      // and a deleted row leaves no orphan line.
                      if (i < _hostHistory.length - 1)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Controller side: discover nearby devices, enter/scan the code, connect.
class JoinPage extends StatefulWidget {
  const JoinPage({super.key, this.initialAddress});

  /// Address prefilled on open (v0.6.204): set only by the
  /// 扫码报号 deep link, which carries an address and nothing
  /// else — the code still has to be typed, the host still
  /// has to tap 同意.
  final String? initialAddress;

  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> with WidgetsBindingObserver {
  final TextEditingController _ipInput = TextEditingController();
  final TextEditingController _codeInput = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  final Map<String, Map<String, dynamic>> _devices =
      <String, Map<String, dynamic>>{};
  StreamSubscription<Map<String, dynamic>>? _nsdSub;
  Timer? _nsdTimer;
  Map<String, dynamic> _nsd = <String, dynamic>{};
  String _message = '';
  bool _connecting = false;
  List<RecentDevice> _recents = <RecentDevice>[];
  String? _pickedName;
  List<SessionRecord> _guestHistory = <SessionRecord>[];

  // Tail-number completion (v0.6.204): this phone's own
  // address supplies the subnet a bare tail number is
  // completed with; _tailCompletion is the derived hint,
  // recomputed whenever the field text or the address moves.
  String? _ownIp;
  String? _tailCompletion;

  void _refreshTailCompletion() {
    final c = completeTailAddress(_ipInput.text, _ownIp);
    if (c != _tailCompletion && mounted) {
      setState(() => _tailCompletion = c);
    }
  }

  /// Recent devices shown above the form; loaded on entry and
  /// again when the app comes back to the foreground (v0.6.12).
  Future<void> _reloadRecents() async {
    final r = await RecentDevices.load();
    if (mounted) setState(() => _recents = r);
  }

  /// Guest-side records only (v0.6.7): sessions where this phone
  /// assisted someone. Host records live on the HostPage card.
  Future<void> _reloadGuestHistory() async {
    final h = await SessionHistory.load();
    if (mounted) {
      setState(() => _guestHistory = h.where((r) => r.isGuest).toList());
    }
  }

  /// Share the guest-side history as plain text (v0.6.8). Names,
  /// dates and durations only — no addresses, no codes. Body built
  /// by historyShareText (v0.6.19, shared with the host side).
  Future<void> _shareGuestHistory() async {
    await NativeBridge.shareText(historyShareText(_guestHistory));
  }

  /// Clear only the guest-side records (v0.6.8); host records on
  /// the other card are untouched.
  Future<void> _clearGuestHistory() async {
    final ok = await showM3Dialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('清除协助记录？'),
        content: const Text('只清除这台手机上「你协助别人」的记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: _destructiveConfirmStyle(ctx),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await SessionHistory.clearRole('guest');
    await _reloadGuestHistory();
  }

  /// Delete one guest record, with undo (v0.6.7) — same spec as
  /// the host-side single delete (v0.6.5). The undo snapshot is
  /// the full stored list, not just the guest slice.
  Future<void> _removeGuestRecord(SessionRecord r) async {
    final before = await SessionHistory.load();
    await SessionHistory.remove(r);
    await _reloadGuestHistory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('已删除一条协助记录。'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () async {
            await SessionHistory.saveAll(before);
            await _reloadGuestHistory();
          },
        ),
      ),
    );
  }

  String get _discoveryText => discoveryStatusText(
      bridgeMapString(_nsd, 'discoveryState'),
      _nsd['discoveryError'],
      _devices.length);

  bool get _selfHosting => nsdSelfHosting(_nsd['hostState']);

  /// Whether [host] is the address currently filled by a list
  /// tap (v0.6.15). Manual address edits clear _pickedName,
  /// which clears the mark too — the mark always matches the
  /// '已选设备' message line.
  bool _isPicked(String? host) =>
      host != null && _pickedName != null && host == _ipInput.text;

  /// Trailing icon for device/recent rows: a primary check
  /// for the picked row, the usual arrow otherwise.
  Widget _pickedTrailing(String? host, String keyPrefix) {
    final picked = _isPicked(host);
    return fadeSwitch(
      context: context,
      ms: 200,
      child: Icon(
        picked ? Icons.check_circle : Icons.arrow_forward_ios,
        key: ValueKey<String>('$keyPrefix-${picked ? 'on' : 'off'}'),
        color: picked ? Theme.of(context).colorScheme.primary : null,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reloadRecents();
    _reloadGuestHistory();
    // Deep-link prefill (v0.6.204): address only — the code
    // is still typed by hand, the host still has to agree.
    final initial = widget.initialAddress;
    if (initial != null) {
      _ipInput.text = initial;
      _message = '已填入地址，输入配对码即可。';
    }
    NativeBridge.localIp().then((ip) {
      if (!mounted || ip == null || ip.isEmpty) return;
      _ownIp = ip;
      _refreshTailCompletion();
    });
    // Manually editing the address clears the remembered device name;
    // the tap handlers below set the name after setting the text.
    _ipInput.addListener(() => _pickedName = null);
    _ipInput.addListener(_refreshTailCompletion);
    NativeBridge.startDiscovery();
    _nsdTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      final s = await NativeBridge.nsdStatus();
      final ip = await NativeBridge.localIp();
      if (!mounted) return;
      // Identical polls skip the rebuild (v0.6.47), same guard
      // as the host page's poll. The own address rides the
      // same tick (v0.6.204): after a Wi-Fi switch the tail
      // completion must complete against the NEW subnet.
      final ipChanged = ip != null && ip.isNotEmpty && ip != _ownIp;
      if (ipChanged) _ownIp = ip;
      if (!mapEquals(_nsd, s) || ipChanged) {
        setState(() => _nsd = s);
        if (ipChanged) _refreshTailCompletion();
      }
    });
    _nsdSub = NativeBridge.nsdEvents.listen((event) {
      if (!mounted) return;
      setState(() {
        if (event['type'] == 'found') {
          // One row per service name (v0.6.57): NSD names are
          // unique on the LAN, so a 'found' carrying a new
          // host for a known name is the same device at a new
          // address (DHCP renewal / Wi-Fi roam) — replace its
          // stale row instead of listing the device twice,
          // once at a dead address. No 'lost' ever fires for
          // the old address: the service never went away.
          _devices.removeWhere((_, v) => v['name'] == event['name']);
          _devices['${event['name']}|${event['host']}'] = event;
          // The picked device at a new address (v0.6.112):
          // the list row followed, so the address field
          // follows too — otherwise 连接 would dial the
          // dead address while the fresh one sits in this
          // page's own list. pickedAddressFollow gates it
          // to the standing pick, out of connect attempts,
          // and the pick handler's own write order applies:
          // setting the text fires the field listener that
          // clears the picked name, so the name is written
          // back right after.
          final follow = pickedAddressFollow(
            connecting: _connecting,
            pickedName: _pickedName,
            eventName: bridgeMapString(event, 'name') ?? '',
            eventHost: bridgeMapString(event, 'host'),
            fieldText: _ipInput.text,
          );
          if (follow != null) {
            final picked = _pickedName;
            _ipInput.text = follow;
            _pickedName = picked;
          }
        } else if (event['type'] == 'lost') {
          _devices.removeWhere((_, v) => v['name'] == event['name']);
        }
      });
    }, onError: (_, __) {
      // Deliberate swallow (v0.6.151): the native sink only
      // ever sends success events, but an event-channel error
      // envelope (platform teardown, say) bypasses the total
      // transform in NativeBridge.nsdEvents and would surface
      // here as an unhandled async error — the gap the
      // v0.6.131 card already noted. There is nothing to
      // settle: the 2 s status poll owns the status line and
      // the device list is best-effort display, so an error
      // must neither clear the list nor fight the poll.
    });
  }

  /// Manual discovery restart (v0.5.3), mirroring the host side's
  /// re-broadcast: stop, clear the list, start again. Like the
  /// host side (v0.4.7), the status flips to searching at once
  /// (v0.6.30) instead of waiting for the next 2 s poll — most
  /// visible right after the v0.6.29 terminal state. The polled
  /// map is merged, not replaced: it also carries the host link
  /// state the self-check card reads.
  Future<void> _restartDiscovery() async {
    await NativeBridge.stopDiscovery();
    // Left mid-restart (v0.6.88): do not re-issue the start
    // after dispose already stopped discovery for good.
    if (!mounted) return;
    setState(() => _devices.clear());
    await NativeBridge.startDiscovery();
    if (mounted) {
      setState(() => _nsd = <String, dynamic>{
            ..._nsd,
            'discoveryState': 'searching',
          });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Same refresh-on-return as the host page (v0.6.12): the
    // session page writes records on the way out, and an undo on
    // either history card restores the full stored list.
    if (state == AppLifecycleState.resumed) {
      _reloadGuestHistory();
      _reloadRecents();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nsdTimer?.cancel();
    _nsdSub?.cancel();
    NativeBridge.stopDiscovery();
    _ipInput.dispose();
    _codeInput.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _clearRecents() async {
    final ok = await showM3Dialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('清除最近设备？'),
        content: const Text('只清除这台手机上的记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: _destructiveConfirmStyle(ctx),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await RecentDevices.clear();
    if (mounted) setState(() => _recents = <RecentDevice>[]);
  }

  /// Swipe-delete one recent device, with undo (v0.6.2).
  Future<void> _removeRecent(RecentDevice d) async {
    final before = List<RecentDevice>.of(_recents);
    await RecentDevices.remove(d.host);
    final now = await RecentDevices.load();
    if (!mounted) return;
    setState(() => _recents = now);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已删除「${d.displayName}」。'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () async {
            await RecentDevices.saveAll(before);
            final restored = await RecentDevices.load();
            if (mounted) setState(() => _recents = restored);
          },
        ),
      ),
    );
  }

  /// Long-press a recent device to give it a local nickname (v0.4.9).
  Future<void> _renameRecent(RecentDevice d) async {
    final alias = await showM3Dialog<String>(
      context: context,
      builder: (_) => _RenameDeviceDialog(initial: d.alias),
    );
    if (alias == null) return;
    await RecentDevices.setAlias(d.host, alias);
    final r = await RecentDevices.load();
    if (mounted) setState(() => _recents = r);
  }

  // Re-entry guard for the scanner push (v0.6.162), the
  // v0.6.96 home-nav shape: set synchronously at entry,
  // cleared when the pushed route returns.
  bool _scanOpen = false;

  Future<void> _scan() async {
    // A second tap inside the push transition stacked a
    // second ScannerPage: two camera controllers fighting
    // over one camera, the later one landing in its error
    // state, and the first scan's result returning to a
    // form still covered by the twin page.
    if (_scanOpen) return;
    _scanOpen = true;
    final String? raw;
    try {
      raw = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(builder: (_) => const ScannerPage()),
      );
    } finally {
      _scanOpen = false;
    }
    if (raw == null || !mounted) return;
    // Only a real pairing payload fills the form (v0.6.50):
    // a foreign QR must not clear what the user already typed.
    final parsed = parsePairingQr(raw);
    if (parsed == null) {
      setState(() => _message = '不是 TuxunAssist 的配对二维码。');
      return;
    }
    _ipInput.text = parsed.ip;
    _codeInput.text = parsed.code;
    setState(() => _message = '已填入地址和配对码。');
  }

  Future<void> _connect() async {
    HapticFeedback.lightImpact();
    // One effective address for the whole attempt (v0.6.204):
    // a bare tail number is completed against this phone's
    // own subnet FIRST — dialling, the recent-device record
    // and the session page all read this same value. The
    // completion runs before the broken-IP check on purpose:
    // a bare '23' is digits-only and that check would call
    // it malformed.
    final host =
        completeTailAddress(_ipInput.text, _ownIp) ?? _ipInput.text.trim();
    final code = _codeInput.text.trim();
    if (host.isEmpty || code.length != 6) {
      setState(() => _message = '请填写对方的地址和 6 位配对码。');
      return;
    }
    if (looksLikeBrokenIpv4(host)) {
      setState(() => _message = '地址格式不对，看起来不像完整的 IP 地址。');
      return;
    }
    setState(() {
      _connecting = true;
      _message = '正在连接，等待对方点“同意”…';
    });
    FrameChannel? channel;
    // Phase marker for failure classification (v0.6.70): a
    // timeout BEFORE the hello is a reachability problem;
    // a timeout AFTER it means the host got the request and
    // simply did not answer — the two need different texts.
    var awaitingDecision = false;
    try {
      final socket = await Socket.connect(host, sessionPort,
          timeout: const Duration(seconds: 10));
      channel = FrameChannel(socket);
      final crypto = await SessionCrypto.create();
      final name = await AppSettings.effectiveDeviceName(
          await NativeBridge.deviceName());
      channel.sendJson(<String, dynamic>{
        't': 'hello',
        'name': name,
        'pub': b64(crypto.publicKey),
        'code': code,
      });
      awaitingDecision = true;
      final reply =
          await channel.messages.first.timeout(const Duration(seconds: 120));
      final msg = jsonDecode(utf8.decode(reply)) as Map<String, dynamic>;
      // If the user left this page while waiting for the
      // reply, the connection belongs to nobody (v0.6.43):
      // close it instead of acting on the reply — no state
      // updates on a dead page, no recent-device record, no
      // session page — and the host's pending request is
      // settled at once by the channel closing, instead of
      // the host waiting out a phantom session.
      if (!mounted) {
        await channel.destroy();
        return;
      }
      if (msg['t'] == 'reject') {
        final why = msgString(msg, 'why') ?? '';
        setState(() {
          _connecting = false;
          _message = rejectText(why);
          // A code the host calls used or expired is dead for
          // good (v0.6.37): leaving it in the field invites a
          // retry that can only fail the same way. Wrong-code,
          // locked and refused codes stay — a typo can be
          // fixed, a lock or refusal can change.
          if (why == 'used' || why == 'expired') _codeInput.clear();
        });
        await channel.destroy();
        return;
      }
      if (msg['t'] != 'accept') {
        throw Exception(' unexpected reply');
      }
      await crypto.derive(unb64(msg['pub'] as String));
      // Hosts older than v0.5.0 do not send this; absence means
      // "unknown", which shows no hint.
      final hostA11y = msg['a11y'] != false;
      // Connected: remember this device locally (address only, the
      // pairing code is never stored and a fresh one is always needed).
      // The display name prefers the name the host reported in
      // its accept (v0.6.51) over the picked list name.
      final displayName =
          controllerDisplayName(msgString(msg, 'name'), _pickedName);
      // The name a reconnect may re-resolve by (v0.6.61):
      // captured here, next to the display name, from the
      // same picked name. Discovery keeps running under the
      // session page for this page's whole life, so the
      // resolver reads a live list; with no picked name
      // (scan / manual) there is nothing safe to look up.
      final pickedName = _pickedName;
      await RecentDevices.record(
        name: displayName,
        host: host,
      );
      final secure = SecureChannel(channel, crypto);
      // Left during the derive/record awaits above: same
      // cleanup as the reply check (v0.6.43).
      if (!mounted) {
        await channel.destroy();
        return;
      }
      setState(() => _connecting = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ControllerSessionPage(
            secure: secure,
            crypto: crypto,
            hostAddress: host,
            fingerprint: crypto.fingerprint,
            usingRust: crypto.usingRust,
            hostA11y: hostA11y,
            hostName: displayName,
            hostAddressResolver: pickedName == null
                ? null
                : () => resolveDiscoveredAddress(_devices.values, pickedName),
          ),
        ),
      );
      // The pairing code was consumed when the host accepted
      // (single-use by design): clear it so the natural
      // "connect again" tap cannot replay a dead code, and
      // replace the pre-connect waiting line, which would
      // otherwise go on claiming we wait for consent after
      // the session already ended (v0.6.37). The clear now
      // sits inside the mounted guard (v0.6.153): it was the
      // continuation's only unguarded touch of a possibly
      // disposed controller — if the whole stack was torn
      // down during the session it fired on a dead
      // TextEditingController. Clearing only has a purpose
      // on a live page anyway (it guards a live user's
      // reconnect tap); _reloadGuestHistory below guards
      // itself.
      if (mounted) {
        _codeInput.clear();
        setState(() => _message = '协助已结束。再次协助时，请输入对方的新配对码。');
      }
      // The session page wrote a guest record on the way out
      // (v0.6.7); pick it up for the card below.
      await _reloadGuestHistory();
    } catch (e) {
      await channel?.destroy();
      // Record the kind for the diagnostics snapshot
      // (v0.6.353): the message line scrolls away, the
      // snapshot keeps the kind readable. Recorded even
      // when this page is already gone — the failure
      // still happened on this phone.
      LastConnectFailure.record(
        awaitingDecision: awaitingDecision,
        isTimeout: e is TimeoutException,
        isStreamClosed: e is StateError,
        connectErrorCode:
            e is SocketException ? e.osError?.errorCode : null,
      );
      if (mounted) {
        setState(() {
          _connecting = false;
          // Typed classification (v0.6.70), via the pure
          // connectFailureText since v0.6.90: a decision-
          // phase timeout proves the phones reached each
          // other — telling the user to check the network
          // would send them debugging a healthy one; a
          // reply stream that closed empty in that phase
          // is a vanished peer (v0.6.78). The connect
          // phase triages by the socket error code since
          // v0.6.353 (refused / timed out / unreachable),
          // so each death gets the debugging step that
          // fits it instead of one generic sentence.
          _message = connectFailureText(
            isTimeout: e is TimeoutException,
            isStreamClosed: e is StateError,
            awaitingDecision: awaitingDecision,
            connectErrorCode:
                e is SocketException ? e.osError?.errorCode : null,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('协助别人')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.wifi_find),
                      const SizedBox(width: 8),
                      Text('附近的设备',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  fadeSwitch(
                    context: context,
                    ms: 200,
                    child: Text(
                      _discoveryText,
                      key: ValueKey<String>(_discoveryText),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _restartDiscovery,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新搜索'),
                  ),
                  const SizedBox(height: 8),
                  if (_devices.isEmpty)
                    Row(
                      children: [
                        Icon(Icons.wifi_find,
                            color: Theme.of(context).colorScheme.outline),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(discoveryEmptyText(
                                bridgeMapString(_nsd, 'discoveryState')))),
                      ],
                    )
                  else
                    for (final (i, d) in _devices.values.indexed) ...[
                      ListTile(
                        leading: const Icon(Icons.phone_android),
                        title:
                            Text(bridgeMapString(d, 'name') ?? 'TuxunAssist'),
                        subtitle: Text('${d['host']}'),
                        trailing: _pickedTrailing(
                            bridgeMapString(d, 'host'), 'dev-${d['host']}'),
                        // Null while connecting (v0.6.55): a
                        // mid-wait pick would rewrite the
                        // address, the waiting message and —
                        // worst — _pickedName, which the
                        // in-flight attempt reads when its
                        // accept comes back.
                        onTap: _connecting
                            ? null
                            : () {
                                setState(() {
                                  _ipInput.text =
                                      bridgeMapString(d, 'host') ?? '';
                                  _pickedName = discoveryDisplayName(
                                      bridgeMapString(d, 'name') ?? '对方设备');
                                  _message = '已选设备，输入配对码即可。';
                                });
                                if (_codeInput.text.isEmpty) {
                                  _codeFocus.requestFocus();
                                }
                              },
                      ),
                      // Faint hairline between rows only (v0.6.316):
                      // same indent-16 form as the home entry card.
                      if (i < _devices.length - 1)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  if (_recents.isNotEmpty) ...[
                    const Divider(height: 24),
                    Row(
                      children: [
                        Text('最近连接',
                            style: Theme.of(context).textTheme.titleSmall),
                        const Spacer(),
                        TextButton(
                          onPressed: _clearRecents,
                          child: const Text('清除'),
                        ),
                      ],
                    ),
                    Text('点选填地址，长按改名，左滑删除；每次仍要新配对码。',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    for (final (i, r) in _recents.indexed) ...[
                      Dismissible(
                        key: ValueKey<String>(r.host),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Icon(
                            Icons.delete_outline,
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                        confirmDismiss: (_) => showM3Dialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            scrollable: true,
                            title: const Text('删除这条设备记录？'),
                            content: Text('只删这台手机上的「${r.displayName}」记录。'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('取消'),
                              ),
                              FilledButton(
                                style: _destructiveConfirmStyle(ctx),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('删除'),
                              ),
                            ],
                          ),
                        ),
                        onDismissed: (_) => _removeRecent(r),
                        child: ListTile(
                          leading: const Icon(Icons.phone_android),
                          title: Text(r.displayName),
                          subtitle: Text(
                              '${r.host} · ${formatSessionTime(r.lastConnectedUnix)}'),
                          trailing: _pickedTrailing(r.host, 'recent-${r.host}'),
                          // Null while connecting, same as the
                          // discovered rows (v0.6.55). Swipe
                          // delete / long-press rename / clear
                          // stay live: they act on stored
                          // records, not on the in-flight
                          // attempt.
                          onTap: _connecting
                              ? null
                              : () {
                                  setState(() {
                                    _ipInput.text = r.host;
                                    _pickedName = r.name;
                                    _message = '已选设备，输入配对码即可。';
                                  });
                                  if (_codeInput.text.isEmpty) {
                                    _codeFocus.requestFocus();
                                  }
                                },
                          onLongPress: () => _renameRecent(r),
                        ),
                      ),
                      // Divider sits outside the Dismissible
                      // (v0.6.316): a swipe must not carry it,
                      // and a deleted row leaves no orphan line.
                      if (i < _recents.length - 1)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (_selfHosting) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.fact_check_outlined),
                        const SizedBox(width: 8),
                        Text('本机自检',
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                        '广播：${_nsd['hostState'] == 'registered' ? '已注册（${_nsd['hostName'] ?? ''}）' : _nsd['hostState'] == 'failed' ? '失败，正在重试' : _nsd['hostState'] == 'failedFinal' ? '失败，已停止重试' : '开启中'}'),
                    Text(
                        '发现：${_nsd['discoveryState'] == 'failed' ? '失败，正在重试' : _nsd['discoveryState'] == 'failedFinal' ? '失败，已停止重试' : '搜索中'}'),
                    const SizedBox(height: 4),
                    Text('同一台手机一般搜不到自己，是系统限制；两台手机才能互搜。',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.keyboard),
                      const SizedBox(width: 8),
                      Text('输入连接信息',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ipInput,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _codeFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: '对方地址（如 192.168.1.23）',
                    ),
                  ),
                  fadeSwitch(
                    context: context,
                    ms: 200,
                    child: _tailCompletion == null
                        ? const SizedBox.shrink(
                            key: ValueKey<String>('no-tail'))
                        : Padding(
                            key: ValueKey<String>('tail-$_tailCompletion'),
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('只输了尾号，将连接 $_tailCompletion',
                                style: Theme.of(context).textTheme.bodySmall),
                          ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codeInput,
                    focusNode: _codeFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, letterSpacing: 6),
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) {
                      if (!_connecting) _connect();
                    },
                    decoration: const InputDecoration(
                      labelText: '6 位配对码',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: fadeSwitch(
                          context: context,
                          ms: 200,
                          child: _connecting
                              ? const FilledButton(
                                  key: ValueKey<String>('connecting'),
                                  onPressed: null,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text('连接中…'),
                                    ],
                                  ),
                                )
                              : FilledButton(
                                  key: const ValueKey<String>('connect'),
                                  onPressed: _connect,
                                  child: const Text('连接'),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        // While a connect attempt is waiting on
                        // the peer, a scan would overwrite the
                        // fields and the waiting message for an
                        // attempt that is already in flight
                        // (v0.6.55).
                        onPressed: _connecting ? null : _scan,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('扫码'),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: motionDuration(context, 300),
                    curve: kEmphasizedDecelerate,
                    child: _message.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: fadeSwitch(
                                context: context,
                                ms: 200,
                                child: Text(
                                  _message,
                                  key: ValueKey<String>(_message),
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.history),
                      const SizedBox(width: 8),
                      Text('协助记录',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      if (_guestHistory.isNotEmpty)
                        IconButton(
                          onPressed: _shareGuestHistory,
                          icon: const Icon(Icons.share_outlined),
                          tooltip: '分享记录',
                        ),
                      if (_guestHistory.isNotEmpty)
                        TextButton(
                          onPressed: _clearGuestHistory,
                          child: const Text('清除'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (_guestHistory.isEmpty)
                    Row(
                      children: [
                        Icon(Icons.history_outlined,
                            color: Theme.of(context).colorScheme.outline),
                        const SizedBox(width: 8),
                        const Text('还没有协助记录。'),
                      ],
                    )
                  else ...[
                    Text('${historySummary(_guestHistory)} · 左滑可删单条。',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    for (final (i, r) in _guestHistory.indexed) ...[
                      Dismissible(
                        key: ValueKey<String>(
                            'ghist-${r.startedUnix}-${r.peerName}-${r.durationSeconds}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Icon(
                            Icons.delete_outline,
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                        confirmDismiss: (_) => showM3Dialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            scrollable: true,
                            title: const Text('删除这条协助记录？'),
                            content: const Text('只删这台手机上的这条记录。'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('取消'),
                              ),
                              FilledButton(
                                style: _destructiveConfirmStyle(ctx),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('删除'),
                              ),
                            ],
                          ),
                        ),
                        onDismissed: (_) => _removeGuestRecord(r),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_outline),
                          title: Text(r.peerName),
                          subtitle: Text(
                              '${formatSessionTime(r.startedUnix)} · ${formatDuration(r.durationSeconds)}'
                              '${r.fps != null && r.fps! > 0 ? ' · ${formatFps(r.fps!)}' : ''}'
                              '${sessionAlertsSuffix(r)}'),
                        ),
                      ),
                      // Divider sits outside the Dismissible
                      // (v0.6.318, same as the recents list in
                      // v0.6.316): a swipe must not carry it,
                      // and a deleted row leaves no orphan line.
                      if (i < _guestHistory.length - 1)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen QR scanner returning the raw QR text.
/// Scanner-page error line (v0.6.36), picked by the typed
/// error code — never by matching message text, so a
/// localized platform message cannot break the branch.
String scannerErrorText(MobileScannerErrorCode code) {
  if (code == MobileScannerErrorCode.permissionDenied) {
    return '相机权限没开，去「权限检查」里开启后回来扫。';
  }
  return '相机打不开，可以先返回手动输入。';
}

/// Whether the scanner AppBar actions may call into the
/// controller (v0.6.101): switchCamera/toggleTorch throw
/// MobileScannerException(controllerUninitialized) while
/// the camera is still starting, and the buttons discard
/// the returned futures, so a tap in that window escaped
/// as an uncaught async error. Live means initialized
/// with no error standing; in the error state the page's
/// recovery is leave-and-re-enter, so both actions rest.
bool scannerActionsLive({
  required bool isInitialized,
  required bool hasError,
}) =>
    isInitialized && !hasError;

/// Scan-frame geometry (v0.6.203): the guide frame is a
/// centred square whose side is 72% of the preview area's
/// shortest side — big enough to aim another phone's screen
/// at, with a scrim margin left on every side. The frame is
/// a guide only; decoding always uses the whole preview.
double scanFrameSide(Size size) => size.shortestSide * 0.72;

Rect scanFrameRect(Size size) {
  final side = scanFrameSide(size);
  return Rect.fromLTWH(
    (size.width - side) / 2,
    (size.height - side) / 2,
    side,
    side,
  );
}

/// Paints the scanner overlay (v0.6.203): the scrim outside
/// the frame, the four corner brackets, and the sweep line
/// at [lineT] (0..1) inside the frame. The brackets take
/// [bracketColor] — the primary accent while scanning, the
/// tertiary accent for the detected flash.
class _ScanOverlayPainter extends CustomPainter {
  _ScanOverlayPainter({
    required this.frame,
    required this.bracketColor,
    required this.lineColor,
    required this.lineT,
  });

  final Rect frame;
  final Color bracketColor;
  final Color lineColor;
  final double lineT;

  @override
  void paint(Canvas canvas, Size size) {
    // Scrim outside the frame: the one tabled scanner alpha.
    final scrim = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRect(frame)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(scrim, Paint()..color = const Color(0x66000000));
    final bracket = Paint()
      ..color = bracketColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const arm = 26.0;
    final l = frame.left;
    final t = frame.top;
    final r = frame.right;
    final b = frame.bottom;
    final corners = Path()
      ..moveTo(l, t + arm)
      ..lineTo(l, t)
      ..lineTo(l + arm, t)
      ..moveTo(r - arm, t)
      ..lineTo(r, t)
      ..lineTo(r, t + arm)
      ..moveTo(r, b - arm)
      ..lineTo(r, b)
      ..lineTo(r - arm, b)
      ..moveTo(l + arm, b)
      ..lineTo(l, b)
      ..lineTo(l, b - arm);
    canvas.drawPath(corners, bracket);
    final y = frame.top + 6 + (frame.height - 12) * lineT;
    canvas.drawLine(
      Offset(frame.left + 10, y),
      Offset(frame.right - 10, y),
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ScanOverlayPainter old) =>
      old.frame != frame ||
      old.bracketColor != bracketColor ||
      old.lineT != lineT;
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _controller = MobileScannerController();
  bool _done = false;
  bool _detected = false;

  // Sweep line (v0.6.203), Entrance-shaped: gated by its
  // own disableAnimations check in didChangeDependencies.
  // Under reduced motion the controller never runs and the
  // line rests at the frame's middle.
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _sweepStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sweepStarted) return;
    _sweepStarted = true;
    if (MediaQuery.of(context).disableAnimations) {
      _sweep.value = 0.5;
      return;
    }
    _sweep.repeat(reverse: true);
  }

  @override
  void dispose() {
    _sweep.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('扫描配对二维码')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  // The error builder stays: without it the
                  // library shows a bare black box (plus a
                  // lone error icon on failure) — no words at
                  // all on the one page whose failure mode
                  // (camera permission denied) is the most
                  // common. The starting face moved to the
                  // overlay below (v0.6.203), which covers
                  // the camera's black warm-up window too.
                  errorBuilder: (context, error, child) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.photo_camera_outlined,
                                size: 44,
                                color: Theme.of(context).colorScheme.outline),
                            const SizedBox(height: 12),
                            Text(
                              scannerErrorText(error.errorCode),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('返回手动输入'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  onDetect: (capture) {
                    if (_done) return;
                    for (final barcode in capture.barcodes) {
                      final raw = barcode.rawValue;
                      if (raw != null && raw.isNotEmpty) {
                        _done = true;
                        // Detected flash (v0.6.203): the
                        // brackets swap to the tertiary accent
                        // in the same frame as the pop, so the
                        // exit transition carries the
                        // confirmation — no artificial hold,
                        // the join flow's timing is unchanged.
                        setState(() => _detected = true);
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop(raw);
                        return;
                      }
                    }
                  },
                ),
                ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _controller,
                  builder: (context, state, _) {
                    if (state.error != null) {
                      // The error face owns the area; the
                      // overlay draws nothing over it.
                      return const SizedBox.shrink();
                    }
                    if (!state.isInitialized) {
                      // Starting face (v0.6.203): an opaque
                      // cover in the permissions-gate
                      // composition (spinner + 12 gap + one
                      // line), so the camera's black warm-up
                      // window never reads as a broken page.
                      return ColoredBox(
                        color: scheme.surface,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 12),
                              Text('正在打开相机…'),
                            ],
                          ),
                        ),
                      );
                    }
                    return AnimatedBuilder(
                      animation: _sweep,
                      builder: (context, _) {
                        return LayoutBuilder(
                          builder: (context, constraints) {
                            return CustomPaint(
                              painter: _ScanOverlayPainter(
                                frame: scanFrameRect(constraints.biggest),
                                bracketColor: _detected
                                    ? scheme.tertiary
                                    : scheme.primary,
                                lineColor: scheme.primary,
                                lineT: _sweep.value,
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          // Bottom control bar (v0.6.203): the guide line
          // plus the two camera actions as labelled buttons,
          // moved down from the app bar for reachability.
          // Both actions are driven by the controller state:
          // the torch icon always shows the real state
          // (v0.6.0), and the buttons only call into the
          // controller while it is live — during start-up
          // and in the error state switchCamera/toggleTorch
          // would throw the library's uninitialized
          // exception into a discarded future (v0.6.101).
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('将对方屏幕上的配对二维码放入框内'),
                const SizedBox(height: 12),
                ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _controller,
                  builder: (context, state, _) {
                    final live = scannerActionsLive(
                      isInitialized: state.isInitialized,
                      hasError: state.error != null,
                    );
                    final torch = state.torchState;
                    return Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: Icon(
                              torch == TorchState.on
                                  ? Icons.flashlight_on
                                  : Icons.flashlight_off,
                            ),
                            label: const Text('手电筒'),
                            onPressed: !live || torch == TorchState.unavailable
                                ? null
                                : () => _controller.toggleTorch(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.cameraswitch_outlined),
                            label: const Text('切换摄像头'),
                            onPressed:
                                live ? () => _controller.switchCamera() : null,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Assisted side during a live session: banner, frame pump, gesture
/// execution, one-tap disconnect.
class HostSessionPage extends StatefulWidget {
  const HostSessionPage({
    super.key,
    required this.secure,
    required this.controllerName,
    required this.fingerprint,
  });

  final SecureChannel secure;
  final String controllerName;
  final String fingerprint;

  @override
  State<HostSessionPage> createState() => _HostSessionPageState();
}

class _HostSessionPageState extends State<HostSessionPage>
    with _FileTransfer<HostSessionPage> {
  @override
  SecureChannel get activeSecure => widget.secure;

  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _pump;
  Timer? _heartbeat;
  Timer? _sensitiveTimer;
  DateTime _lastActivity = DateTime.now();
  bool _sensitivePaused = false;

  /// Owner pause (v0.6.205): the assisted side deliberately
  /// paused — frames stop and input drops, but the session
  /// (socket, keys, history leg) stays alive. Signalled to
  /// the controller as its own wire state.
  bool _ownerPaused = false;

  /// Stop-menu freeze (v0.6.205): set synchronously the
  /// moment a stop surface is tapped, before the menu
  /// exists, and cleared when the menu resolves. While set,
  /// input drops and frames pause exactly like a pause —
  /// the controller can never reach a menu choice, because
  /// its gestures stop being dispatched from here on.
  bool _menuFrozen = false;
  bool _menuOpen = false;

  /// Invisible-apps list hit (v0.6.206): the foreground app
  /// is on the owner's list (or off the whitelist). Frames
  /// and input pause exactly like the sensitive pause, but
  /// the wire state and both faces are their own.
  bool _appHidden = false;

  /// Owner-alert bookkeeping (v0.6.206): one alert per
  /// entry into a listed app; the count lands in the
  /// session record at teardown.
  int _hiddenAppAlerts = 0;
  String? _lastAlertedPackage;
  bool _alertDialogOpen = false;
  VoidCallback? _alertCloser;
  Map<String, String>? _appLabels;
  bool _sharing = false;

  /// The host's remote-input gate right now (v0.6.205): the
  /// owner reason covers the deliberate pause and the stop
  /// menu's open freeze alike.
  bool get _inputDropped => hostInputPaused(
        ownerPaused: _ownerPaused || _menuFrozen,
        sensitivePaused: _sensitivePaused,
        captureRevoked: _captureRevoked,
        appHidden: _appHidden,
      );

  /// _startSharing in-flight gate (v0.6.108): set synchronously
  /// at entry, cleared in a mounted-guarded finally; the start
  /// buttons disable while it is set.
  bool _startBusy = false;
  bool _captureRevoked = false;
  int _sentFrames = 0;
  int _lastFrameCount = -1;
  String? _lastJpg;
  bool _ended = false;
  final DateTime _startedAt = DateTime.now();
  double? _peerFps;
  bool _recorded = false;
  String? _receivedText;

  /// Write this session into the local history exactly once (v0.4.4:
  /// the session page holds the peer name, start time and the frame
  /// rate the controller reported, so it records, the host page only
  /// displays).
  Future<void> _recordHistory() async {
    if (_recorded) return;
    _recorded = true;
    // Failure containment (v0.6.143): _end awaits this BEFORE
    // the bye / stopCapture / pop, so a storage-platform throw
    // here would abort the teardown mid-way with capture still
    // running and the page never popped. Bookkeeping degrades
    // to a missing record; the teardown always completes. The
    // guard above is already set, so a failed write is still
    // this session's one attempt — no retry, no double write.
    try {
      await SessionHistory.add(SessionRecord(
        peerName: widget.controllerName,
        startedUnix: _startedAt.millisecondsSinceEpoch ~/ 1000,
        durationSeconds: DateTime.now().difference(_startedAt).inSeconds,
        fps: _peerFps,
        role: 'host',
        hiddenAppAlerts: _hiddenAppAlerts,
      ));
    } catch (_) {
      // Record lost; the session teardown continues regardless.
    }
  }

  @override
  void initState() {
    super.initState();
    AppSettings.keepScreenOn().then((on) {
      // The mounted guard keeps dispose the last writer (v0.6.100):
      // a page closed before this read lands must not raise a flag
      // nothing will ever lower again.
      if (on && mounted) NativeBridge.setKeepScreenOn(true);
    });
    // The sensitive-app poll runs unconditionally (v0.6.63):
    // the native foregroundPackage self-guards — without the
    // usage-access grant it returns null, which reads as not
    // sensitive. Gating the timer on the grant at page open
    // (the pre-v0.6.63 shape) froze the feature for the whole
    // leg when the host granted access mid-session; now a
    // grant arms the pause within one tick and a revocation
    // clears it through the same path.
    _sensitiveTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      final pkg = await NativeBridge.foregroundPackage();
      if (!mounted) return;
      // The visibility decision (v0.6.206): the built-in
      // sensitive set and the owner's invisible-apps list
      // are judged together by the pure hiddenReasonFor,
      // from settings read fresh each tick — an edit saved
      // on this phone applies within one tick, whenever it
      // was made. The two wire states stay mutually
      // exclusive because the decision returns one reason.
      final mode = await AppSettings.hiddenAppsMode();
      final listed = await AppSettings.hiddenAppsPackages();
      if (!mounted) return;
      final reason = hiddenReasonFor(
        packageName: pkg,
        whitelistMode: mode == 'white',
        listedPackages: listed.toSet(),
      );
      final sensitive = reason == HiddenReason.builtin;
      final hidden = reason == HiddenReason.listed;
      if (sensitive != _sensitivePaused) {
        setState(() => _sensitivePaused = sensitive);
        await widget.secure
            .sendJson(<String, dynamic>{'t': 'sensitive', 'on': sensitive});
      }
      if (hidden != _appHidden) {
        if (!hidden) {
          // The alert popup leaves BEFORE the state flips
          // and the pump resumes (v0.6.206): it only ever
          // exists while frames are stopped, so it can
          // never be streamed.
          _dismissHiddenAppAlert();
        }
        if (mounted) setState(() => _appHidden = hidden);
        await widget.secure
            .sendJson(<String, dynamic>{'t': 'appHidden', 'on': hidden});
      }
      if (hidden && pkg != _lastAlertedPackage) {
        // A listed app just reached the foreground (or the
        // foreground moved between two listed apps): one
        // alert per entry — count, buzz, notification,
        // popup, and the optional Home press.
        _lastAlertedPackage = pkg;
        _hiddenAppAlerts += 1;
        unawaited(_fireHiddenAppAlert(pkg));
      }
      if (!hidden) _lastAlertedPackage = null;
    });
    _heartbeat = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        await widget.secure.sendJson(<String, dynamic>{'t': 'ping'});
      } catch (_) {
        // liveness check below handles a dead channel
      }
      if (DateTime.now().difference(_lastActivity).inSeconds > 10) {
        HapticFeedback.lightImpact();
        _end('lost');
      }
    });
    _sub = widget.secure.messages.listen(
      (msg) async {
        // Per-message isolation (v0.6.80): a paired peer can
        // still send type-mismatched fields, or a bridge call
        // can fail mid-handling — one bad message is dropped
        // here instead of escaping as an uncaught error, the
        // same isolation the handshake handler has had since
        // v0.3.0. Liveness stays the heartbeat's call: this
        // catch never touches _lastActivity or the
        // subscription, and the v0.6.76 _ended input gate
        // inside the body is unaffected.
        try {
          _lastActivity = DateTime.now();
          if (msg['t'] == 'ping') {
            await widget.secure.sendJson(<String, dynamic>{'t': 'pong'});
            return;
          }
          if (msg['t'] == 'pong') return;
          if (msg['t'] == 'stats') {
            // Total decode (v0.6.147): a wrong-typed fps reads
            // as absent instead of throwing into the guard —
            // same posture as the text branch (v0.6.146).
            final f = msgNum(msg, 'fps')?.toDouble();
            if (f != null && f > 0 && mounted) {
              // Same value that lands in the session record; the host
              // page also shows it live (v0.6.1).
              setState(() => _peerFps = f);
            }
            return;
          }
          if (msg['t'] == 'bye') {
            // Peer ended the session: one tap so the host notices even
            // without looking at the screen (v0.5.4).
            HapticFeedback.lightImpact();
            _end('ended');
            return;
          }
          if (msg['t'] == 'key') {
            // While sharing is paused the controller is looking
            // at a frozen frame: never dispatch its keys into
            // whatever app is really in front (v0.6.54). The
            // false result lets the controller say so honestly.
            if (_inputDropped) {
              await widget.secure
                  .sendJson(<String, dynamic>{'t': 'keyResult', 'ok': false});
              return;
            }
            final ok =
                await NativeBridge.dispatchKey(msgString(msg, 'key') ?? '');
            await widget.secure
                .sendJson(<String, dynamic>{'t': 'keyResult', 'ok': ok});
            return;
          }
          if (msg['t'] == 'text') {
            // Total decode (v0.6.146): a wrong-typed text field
            // reads as absent and lands on the empty rule below
            // instead of throwing into the per-message guard —
            // the posture every other display field has had
            // since v0.6.132.
            final t = msgString(msg, 'text') ?? '';
            if (t.isNotEmpty && mounted) {
              setState(() => _receivedText = truncateTextMessage(t));
            }
            return;
          }
          if (msg['t'] == 'fileOffer' && appLockEngaged.value) {
            // Locked (v0.6.207): the receive-confirm dialog
            // must not surface over the lock screen, so the
            // offer is declined honestly at once instead of
            // timing out behind the lock.
            await widget.secure
                .sendJson(<String, dynamic>{'t': 'fileAnswer', 'ok': false});
            return;
          }
          if (msg['t'] == 'fileAnswer' ||
              msg['t'] == 'fileOffer' ||
              msg['t'] == 'fileData') {
            await handleFileMessage(msg);
            return;
          }
          // Tap / swipe fall through to here. While sharing is
          // paused they are dropped, not dispatched (v0.6.54):
          // the controller's frame is frozen, so its gestures
          // would land blind on the real foreground app.
          if ((msg['t'] == 'tap' || msg['t'] == 'swipe') && _inputDropped) {
            return;
          }
          final size = await NativeBridge.screenSize();
          // The session ended while this gesture was in flight
          // (its handler started before _end cancelled the
          // subscription, v0.6.76): never dispatch into a
          // session the host has already stopped. A dispatch
          // already inside the native call cannot be recalled.
          if (_ended) return;
          final w = (size['width'] ?? 0).toDouble();
          final h = (size['height'] ?? 0).toDouble();
          if (w <= 0 || h <= 0) return;
          if (msg['t'] == 'tap') {
            await NativeBridge.dispatchTap(
              ((msg['x'] as num?)?.toDouble() ?? 0) * w,
              ((msg['y'] as num?)?.toDouble() ?? 0) * h,
            );
          } else if (msg['t'] == 'swipe') {
            await NativeBridge.dispatchSwipe(
              ((msg['x1'] as num?)?.toDouble() ?? 0) * w,
              ((msg['y1'] as num?)?.toDouble() ?? 0) * h,
              ((msg['x2'] as num?)?.toDouble() ?? 0) * w,
              ((msg['y2'] as num?)?.toDouble() ?? 0) * h,
              ((msg['ms'] as num?)?.toInt() ?? 300),
            );
          }
        } catch (_) {
          // dropped: one bad message, session carries on
        }
      },
      onDone: () {
        // Channel closed underneath us: let the heartbeat check end
        // the session promptly instead of waiting out the timeout.
        _lastActivity = DateTime.fromMillisecondsSinceEpoch(0);
      },
      onError: (_, __) {
        _lastActivity = DateTime.fromMillisecondsSinceEpoch(0);
      },
    );
  }

  Future<void> _startSharing() async {
    // In-flight gate (v0.6.108): this was the page's only
    // unguarded async flow — a fast double tap put two flows
    // in flight side by side; the bridge folded the loser's
    // request to false (its busy rejection) and the loser's
    // setState then flipped _sharing back off over a pump
    // that was already running and sending. Same spec as the
    // permissions page's capture check (v0.6.103).
    if (_startBusy) return;
    _startBusy = true;
    try {
      await _startSharingInner();
    } finally {
      if (mounted) _startBusy = false;
    }
  }

  Future<void> _startSharingInner() async {
    HapticFeedback.lightImpact();
    final wasRevoked = _captureRevoked;
    await NativeBridge.setStreamWidth(await AppSettings.streamWidth());
    final ok = await NativeBridge.requestCapture();
    if (!mounted || _ended) {
      // The session ended (or the page left) while the
      // system consent prompt was up: a capture granted
      // now has no session to serve, and the end path's
      // stopCapture may have run BEFORE the grant landed,
      // so the grant would leave an orphaned capture
      // running — stop it here (v0.6.68). A second stop
      // from the end path afterwards is harmless.
      if (ok) await NativeBridge.stopCapture();
      return;
    }
    setState(() {
      _sharing = ok;
      if (ok) {
        _captureRevoked = false;
        _lastFrameCount = -1;
        _lastJpg = null;
      }
    });
    if (!ok) return;
    if (wasRevoked) {
      // Capture is back after a system revoke: lift the pause
      // notice on the controller (v0.6.38). First starts send
      // nothing — the controller defaults to not paused.
      await widget.secure
          .sendJson(<String, dynamic>{'t': 'capturePaused', 'on': false});
    }
    _pump?.cancel();
    _pump = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      final status = await NativeBridge.captureStatus();
      // _end cancels this pump, but a tick already in flight
      // lives across _end's first await (v0.6.108): it must
      // not act on a session that has already ended. Same
      // guard as the start flow (v0.6.68) and the message
      // handler (v0.6.76); the pump was the last one without.
      if (_ended) return;
      if (status['stopMenuPending'] == true && !appLockEngaged.value) {
        // The floating bar was tapped (v0.6.205): input is
        // already frozen natively; take the request exactly
        // once and open the stop menu. While the app lock
        // covers the UI (v0.6.207) the request stays pending
        // natively — the freeze already made the session
        // safe, and the menu opens after the owner unlocks.
        final asked = await NativeBridge.takeStopMenuRequest();
        if (asked && mounted && !_ended) {
          unawaited(_openStopMenu());
        }
      }
      if (status['running'] != true) {
        if (status['stopReason'] == 'revoked') {
          // System revoked the projection: keep the session alive and
          // offer a restart (fresh system consent, as always).
          _pump?.cancel();
          if (mounted) {
            setState(() {
              _sharing = false;
              _captureRevoked = true;
            });
          }
          // Tell the controller why the frames stopped (v0.6.38):
          // the session is alive, only capture is paused — without
          // this the controller sits on its stale-frame guess
          // ("maybe a static screen, maybe disconnected") forever.
          await widget.secure
              .sendJson(<String, dynamic>{'t': 'capturePaused', 'on': true});
        } else {
          // Capture was stopped by the user (floating bar/notification).
          _end('ended');
        }
        return;
      }
      if (_sensitivePaused || _ownerPaused || _menuFrozen || _appHidden) {
        return;
      }
      final frame = await NativeBridge.captureFrame();
      if (_ended) return;
      final count = bridgeMapInt(frame, 'frames');
      final jpg = bridgeMapString(frame, 'jpeg');
      if (jpg == null || count == _lastFrameCount) return;
      // Backpressure: socket still flushing -> skip this frame instead
      // of queueing stale frames behind it.
      if (widget.secure.frames.congested) return;
      _lastFrameCount = count;
      // Static screen: the JPEG is identical, do not waste LAN bandwidth.
      if (jpg == _lastJpg) return;
      _lastJpg = jpg;
      try {
        await widget.secure.sendJson(<String, dynamic>{
          't': 'frame',
          'seq': count,
          'w': frame['width'],
          'h': frame['height'],
          'jpg': jpg,
        });
      } catch (_) {
        // A dead channel is handled by the heartbeat check;
        // this was the page's only unwrapped send (v0.6.108),
        // and a failed send must not count as sent.
        return;
      }
      if (mounted) setState(() => _sentFrames += 1);
    });
  }

  Future<void> _sendText() async {
    final text = await _promptOutgoingText(context);
    if (text == null || !mounted) return;
    try {
      await widget.secure
          .sendJson(<String, dynamic>{'t': 'text', 'text': text});
    } catch (_) {
      // A dead channel is handled by the heartbeat check.
    }
  }

  /// Sets or clears the owner pause (v0.6.205): the wire
  /// state and the floating bar's face both follow this one
  /// field, so the controller, the bar and this page can
  /// never disagree. The session itself is untouched.
  Future<void> _setOwnerPaused(bool paused) async {
    if (_ownerPaused == paused || _ended) return;
    setState(() => _ownerPaused = paused);
    await NativeBridge.setOverlayPaused(paused);
    try {
      await widget.secure
          .sendJson(<String, dynamic>{'t': 'ownerPaused', 'on': paused});
    } catch (_) {
      // A dead channel is handled by the heartbeat check.
    }
  }

  /// Display label for a package (v0.6.206), from the same
  /// launchable-apps list the picker uses; loaded lazily on
  /// the first alert and cached for the session. Falls back
  /// to the package name itself.
  Future<String> _appLabel(String? pkg) async {
    if (pkg == null || pkg.isEmpty) return '未知应用';
    var labels = _appLabels;
    if (labels == null) {
      final apps = await NativeBridge.installedApps();
      labels = <String, String>{
        for (final a in apps) a['package']!: a['label']!,
      };
      _appLabels = labels;
    }
    return labels[pkg] ?? pkg;
  }

  /// The owner alert (v0.6.206): fired once per entry into
  /// a listed app, after the hidden state is already set —
  /// frames are stopped, so nothing of this can be
  /// streamed. Buzz (attention tier), the notification
  /// record, the optional Home press, and the popup; the
  /// popup is skipped while the stop menu is open (the
  /// notification and the history count still land).
  Future<void> _fireHiddenAppAlert(String? pkg) async {
    HapticFeedback.mediumImpact();
    final name = await _appLabel(pkg);
    await NativeBridge.postOwnerNotification('名单应用被打开', '对方打开了「$name」，画面已暂停。');
    if (await AppSettings.hiddenAppsAutoHome()) {
      await NativeBridge.dispatchKey('home');
    }
    // While the stop menu is open, or the app lock covers
    // the UI (v0.6.207), the popup waits — the buzz, the
    // notification and the history count above still land.
    if (!mounted || _ended || _menuOpen || appLockEngaged.value) return;
    _alertDialogOpen = true;
    await showM3Dialog<void>(
      context: context,
      builder: (dialogContext) {
        _alertCloser = () {
          final route = ModalRoute.of(dialogContext);
          if (route != null && route.isCurrent) {
            Navigator.of(dialogContext).pop();
          }
        };
        return AlertDialog(
          scrollable: true,
          title: const Text('对方打开了不可见的应用'),
          content: Text('「$name」在你的名单里，画面已暂停，对方看不到。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );
    _alertDialogOpen = false;
    _alertCloser = null;
  }

  /// Closes the owner-alert popup if it is up (v0.6.206).
  /// Called before the hidden state lifts (the poll's
  /// ordering rule) and before the stop menu opens (the
  /// menu supersedes the popup).
  void _dismissHiddenAppAlert() {
    if (_alertDialogOpen) _alertCloser?.call();
  }

  /// The stop menu (v0.6.205): opened by the banner's
  /// 断开连接 button and by the floating bar (through the
  /// pump's pending check). The freeze is set FIRST, in this
  /// same synchronous step, before the menu exists — while
  /// it is set, remote input drops and frames pause, so the
  /// controller can never tap 继续协助 to veto the hangup,
  /// and can never block it at all. Doing nothing keeps the
  /// freeze; dismissing the menu counts as continuing.
  Future<void> _openStopMenu() async {
    if (_menuOpen || _ended) return;
    // The menu supersedes the owner-alert popup (v0.6.206):
    // one modal at a time, and the menu is the one that
    // decides what happens next.
    _dismissHiddenAppAlert();
    _menuOpen = true;
    setState(() => _menuFrozen = true);
    HapticFeedback.lightImpact();
    final paused = _ownerPaused;
    final choice = await showM3Dialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(paused ? '已暂停协助' : '协助已冻结'),
        content: const Text('对方暂时点不了。'),
        actions: [
          if (!paused)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('pause'),
              child: const Text('暂停协助'),
            )
          else
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('resume'),
              child: const Text('恢复协助'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('end'),
            child: const Text('结束协助'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('close'),
            child: Text(paused ? '关闭' : '继续协助'),
          ),
        ],
      ),
    );
    _menuOpen = false;
    if (!mounted || _ended) return;
    switch (choice) {
      case 'pause':
        setState(() => _menuFrozen = false);
        await _setOwnerPaused(true);
      case 'resume':
        setState(() => _menuFrozen = false);
        await _setOwnerPaused(false);
      case 'end':
        // _end owns the teardown; the native freeze clears
        // with the capture service's onDestroy.
        _end('ended');
        return;
      default:
        // 'close' or a dismissal: unfreeze to the pre-menu
        // state (live, or still owner-paused).
        setState(() => _menuFrozen = false);
    }
    // The native freeze (floating-bar path) clears on every
    // non-end resolution; from here the Dart-side state owns
    // any continuing pause.
    await NativeBridge.setOverlayInputFrozen(false);
  }

  Future<void> _end([String result = 'ended']) async {
    if (_ended) return;
    _ended = true;
    // Close the remote-input entrance FIRST (v0.6.76): the
    // subscription is where tap/swipe/key arrive, and it
    // used to stay live until dispose — across every await
    // below — so input starting in that window was still
    // dispatched after the host had already decided to
    // stop. dispose keeps its own cancel for the
    // system-back path.
    _sub?.cancel();
    await _recordHistory();
    _pump?.cancel();
    _heartbeat?.cancel();
    try {
      await widget.secure.sendJson(<String, dynamic>{'t': 'bye'});
    } catch (_) {
      // channel may already be gone
    }
    await NativeBridge.stopCapture();
    await widget.secure.frames.destroy();
    // Pop THIS page even if a dialog it opened is on top
    // (v0.6.67, see the mixin).
    popSelfAsSessionEnd(result);
  }

  @override
  void dispose() {
    NativeBridge.setKeepScreenOn(false);
    _pump?.cancel();
    _heartbeat?.cancel();
    _sensitiveTimer?.cancel();
    _sub?.cancel();
    if (!_ended) {
      // Page closed via the system back button: still stop everything.
      _ended = true;
      _recordHistory();
      NativeBridge.stopCapture();
      // The bye must actually leave before the channel is
      // destroyed (v0.6.155): the same race the controller's
      // dispose got chained for in v0.6.77, unfixed on this
      // twin until now — sendJson awaits the encryption
      // while destroy() closes the frame channel
      // synchronously, so fired off back-to-back the destroy
      // won and the bye was silently dropped. The controller
      // then read the bare close as a drop and reconnected,
      // and the host page's freshly armed resume guard
      // accepted: a session the assisted user had just
      // ended with the back button revived as a new session
      // page with no fresh consent. dispose cannot await;
      // chain the destroy behind the bye instead.
      final ch = widget.secure;
      unawaited(() async {
        try {
          await ch.sendJson(<String, dynamic>{'t': 'bye'});
        } catch (_) {
          // best effort only, same as _end
        }
        await ch.frames.destroy();
      }());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('正在协助中')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.visibility),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('「${widget.controllerName}」正在查看您的屏幕',
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('通知栏有“停止共享”，随时可断开。'),
                  const SizedBox(height: 4),
                  _SessionElapsed(style: Theme.of(context).textTheme.bodySmall),
                  if (_peerFps != null && _peerFps! > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '对方画面${formatFps(_peerFps!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  // One row, not a Wrap (v0.6.315): the three
                  // default buttons totalled 373dp and orphaned
                  // the file button onto a second line. While
                  // owner-paused the lead action is resume
                  // (v0.6.205); 断开连接 steps back to the
                  // outlined slot. Both faces open the stop
                  // menu — since v0.6.205 the banner button
                  // freezes first and asks, it no longer ends
                  // the session directly (the notification's
                  // 停止共享 still does).
                  AnimatedSize(
                    duration: motionDuration(context, 300),
                    curve: kEmphasizedDecelerate,
                    child: fadeSwitch(
                      context: context,
                      ms: 200,
                      child: _ownerPaused
                          ? Column(
                              key: const ValueKey<String>('paused'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => _setOwnerPaused(false),
                                  icon: const Icon(Icons.play_circle),
                                  label: const Text('恢复协助'),
                                ),
                                const SizedBox(height: 8),
                                _hostBannerRow(
                                  disconnect: OutlinedButton.icon(
                                    onPressed: _openStopMenu,
                                    style: _bannerActionStyle,
                                    icon: const Icon(Icons.stop_circle,
                                        size: 16),
                                    label: const Text('断开连接'),
                                  ),
                                ),
                              ],
                            )
                          : _hostBannerRow(
                              key: const ValueKey<String>('live'),
                              disconnect: FilledButton.icon(
                                onPressed: _openStopMenu,
                                style: _bannerActionStyle,
                                icon: const Icon(Icons.stop_circle, size: 16),
                                label: const Text('断开连接'),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: motionDuration(context, 300),
            curve: kEmphasizedDecelerate,
            child: _receivedText == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: fadeSwitch(
                      context: context,
                      ms: 300,
                      child: _ReceivedTextCard(
                        key: ValueKey<String>(_receivedText!),
                        text: _receivedText!,
                        onClose: () => setState(() => _receivedText = null),
                      ),
                    ),
                  ),
          ),
          receivedFileSlot(),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('密钥指纹：${widget.fingerprint}（与对方一致才对）'),
                  const SizedBox(height: 8),
                  fadeSwitch(
                    context: context,
                    ms: 300,
                    child: _ownerPaused
                        ? const Align(
                            key: ValueKey<String>('ownerPaused'),
                            alignment: Alignment.centerLeft,
                            child: Text('已暂停协助'),
                          )
                        : _appHidden
                            ? const Align(
                                key: ValueKey<String>('appHidden'),
                                alignment: Alignment.centerLeft,
                                child: Text('名单应用已暂停共享'),
                              )
                            : _sensitivePaused
                                ? const Align(
                                    key: ValueKey<String>('paused'),
                                    alignment: Alignment.centerLeft,
                                    child: Text('敏感应用已暂停共享'),
                                  )
                                : _captureRevoked
                                    ? Column(
                                        key: const ValueKey<String>('stopped'),
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text('共享已被系统停止，点按钮重新开始。'),
                                          const SizedBox(height: 12),
                                          FilledButton(
                                            onPressed: _startBusy
                                                ? null
                                                : _startSharing,
                                            child: const Text('开始共享屏幕'),
                                          ),
                                        ],
                                      )
                                    : _sharing
                                        ? Align(
                                            key: const ValueKey<String>(
                                                'sharing'),
                                            alignment: Alignment.centerLeft,
                                            child:
                                                Text('共享中，已发送 $_sentFrames 帧。'),
                                          )
                                        : Column(
                                            key: const ValueKey<String>('idle'),
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text('点按钮开始共享，系统会弹窗确认。'),
                                              const SizedBox(height: 12),
                                              FilledButton(
                                                onPressed: _startBusy
                                                    ? null
                                                    : _startSharing,
                                                child: const Text('开始共享屏幕'),
                                              ),
                                            ],
                                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Compact banner action buttons (v0.6.315): the three default
  // M3 icon buttons totalled 373dp and pushed the file button
  // onto a second row on a 392dp phone; 8dp horizontal padding + 16dp
  // icons bring the row to 261dp — one row on 328dp and 296dp
  // content widths. Height stays 48dp; the touch target does
  // not shrink, only the horizontal chrome does. Sits after
  // build so the host-region ledgers still see the row's labels.
  static const ButtonStyle _bannerActionStyle = ButtonStyle(
    padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 8)),
  );

  // The banner's one-row action strip (v0.6.315). The disconnect
  // button is passed in because it is Filled while live and
  // Outlined while owner-paused; the text and file buttons are
  // written once here and shared by both faces.
  Widget _hostBannerRow({Key? key, required Widget disconnect}) {
    return Row(
      key: key,
      children: [
        disconnect,
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: _sendText,
          style: _bannerActionStyle,
          icon: const Icon(Icons.chat_bubble, size: 16),
          label: const Text('发文字'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: fileBusy ? null : sendFile,
          style: _bannerActionStyle,
          // The up-to-60s wait for the peer's confirm gets the
          // connect button's busy face (v0.6.178), not a merely
          // greyed button. The busy label shortens (v0.6.315)
          // so the row still fits one line; the spinner
          // already says "waiting".
          icon: fileBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                  ),
                )
              : const Icon(Icons.attach_file, size: 16),
          label: Text(fileBusy ? '等确认' : '发文件'),
        ),
      ],
    );
  }
}

/// Controller side during a live session: live view, tap/swipe forwarding,
/// heartbeat with resume-reconnect, quality readout, disconnect.
class ControllerSessionPage extends StatefulWidget {
  const ControllerSessionPage({
    super.key,
    required this.secure,
    required this.crypto,
    required this.hostAddress,
    required this.fingerprint,
    required this.usingRust,
    this.hostA11y = true,
    this.hostName = '对方设备',
    this.hostAddressResolver,
  });

  final SecureChannel secure;
  final SessionCrypto crypto;
  final String hostAddress;
  final String fingerprint;
  final bool usingRust;

  /// Looks up the host's CURRENT address by device name in
  /// the join page's still-running discovery (v0.6.61), or
  /// null when the name is unknown there. Supplied only
  /// when the connection started from a picked device
  /// (discovered or recent); scan / manual connections pass
  /// null and reconnect keeps using [hostAddress] alone.
  final String? Function()? hostAddressResolver;

  /// Display name of the assisted device, as picked or remembered
  /// on the join page (v0.6.7); only used for the local guest-side
  /// session record.
  final String hostName;

  /// Whether the host had a working input path at accept time
  /// (v0.5.0; since v0.6.59 the accept value also covers the
  /// Root / Shizuku tiers, not accessibility alone). False shows
  /// a "view-only" hint; it never blocks input, because the host
  /// may enable a path mid-session. This is only the SEED: resume
  /// accepts re-report the value and the state keeps the latest
  /// one (v0.6.59).
  final bool hostA11y;

  @override
  State<ControllerSessionPage> createState() => _ControllerSessionPageState();
}

class _ControllerSessionPageState extends State<ControllerSessionPage>
    with _FileTransfer<ControllerSessionPage> {
  @override
  SecureChannel get activeSecure => secure;

  SecureChannel? _secure;
  StreamSubscription<Map<String, dynamic>>? _sub;
  Uint8List? _image;
  int _frameW = 0;
  int _frameH = 0;
  Offset? _panStart;
  DateTime? _panStartAt;
  bool _peerGone = false;
  bool _disconnected = false;
  bool _reconnecting = false;

  /// Latest input-path state reported by the host: seeded from
  /// the first accept (widget.hostA11y) and refreshed by every
  /// resume accept that carries the field (v0.6.59). A resume
  /// accept without the field (older host) leaves it untouched.
  bool _hostA11y = true;

  /// The address reconnects currently target: seeded from
  /// widget.hostAddress and re-resolved by name at every
  /// reconnect attempt (v0.6.61), so a host that changed
  /// address during the break (DHCP / roam) is found again
  /// inside the same 30 s window.
  String _address = '';
  DateTime? _reconnectDeadline;
  bool _sensitivePaused = false;
  bool _capturePaused = false;

  /// Owner pause (v0.6.205): the assisted side deliberately
  /// paused from its stop menu / floating bar. Distinct face
  /// from both automatic pauses; only the owner can resume,
  /// and this side gets no resume-request affordance.
  bool _ownerPaused = false;

  /// Invisible-apps list hit (v0.6.206): the host's current
  /// app is hidden by the owner's list. The face is neutral
  /// by design — it never says which list, which mode, or
  /// that the owner was alerted.
  bool _appHidden = false;
  DateTime? _lastFrameAt;
  DateTime _lastActivity = DateTime.now();
  final List<DateTime> _frameTimes = <DateTime>[];
  int _totalFrames = 0;
  DateTime? _firstFrameAt;
  String? _receivedText;
  final DateTime _startedAt = DateTime.now();
  bool _recorded = false;

  /// Write this session into the local history exactly once, as a
  /// guest record (v0.6.7, mirroring the host side in v0.4.4: the
  /// session page holds the peer name, start time and the received
  /// frame rate, so it records; the join page only displays).
  /// Reconnects keep the original start time.
  Future<void> _recordHistory() async {
    if (_recorded) return;
    _recorded = true;
    // Failure containment (v0.6.143): _disconnect awaits this
    // BEFORE destroying the channel and popping, so a
    // storage-platform throw here would abort the teardown
    // mid-way. Same ruling as the host twin: bookkeeping
    // degrades to a missing record, the guard is already set,
    // and a failed write is still the one attempt.
    try {
      await SessionHistory.add(SessionRecord(
        peerName: widget.hostName,
        startedUnix: _startedAt.millisecondsSinceEpoch ~/ 1000,
        durationSeconds: DateTime.now().difference(_startedAt).inSeconds,
        fps: _sessionAvgFps(),
        role: 'guest',
      ));
    } catch (_) {
      // Record lost; the session teardown continues regardless.
    }
  }

  /// Session average frame rate for the stats message (v0.4.4), or
  /// null when there is nothing meaningful to report.
  double? _sessionAvgFps() {
    final first = _firstFrameAt;
    if (first == null || _totalFrames < 2) return null;
    final secs = DateTime.now().difference(first).inSeconds;
    if (secs < 3) return null;
    return _totalFrames / secs;
  }

  Future<void> _sendStats() async {
    final fps = _sessionAvgFps();
    if (fps == null) return;
    try {
      await secure.sendJson(<String, dynamic>{'t': 'stats', 'fps': fps});
    } catch (_) {
      // best effort only
    }
  }

  Timer? _ticker;
  Timer? _heartbeat;

  SecureChannel get secure => _secure ?? widget.secure;

  @override
  void initState() {
    super.initState();
    _hostA11y = widget.hostA11y;
    _address = widget.hostAddress;
    // The session page opening means the host accepted (v0.5.4):
    // one light tap confirms "we're in" without watching the screen.
    HapticFeedback.lightImpact();
    AppSettings.keepScreenOn().then((on) {
      // The mounted guard keeps dispose the last writer (v0.6.100):
      // a page closed before this read lands must not raise a flag
      // nothing will ever lower again.
      if (on && mounted) NativeBridge.setKeepScreenOn(true);
    });
    _attach(widget.secure);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _watchdog();
    });
    _heartbeat = Timer.periodic(const Duration(seconds: 3), (_) async {
      // Same stand-down set as the watchdog (v0.6.110): one
      // shared predicate, so the two can never drift apart.
      if (livenessStandDown(
          reconnecting: _reconnecting,
          peerGone: _peerGone,
          disconnected: _disconnected)) {
        return;
      }
      try {
        await secure.sendJson(<String, dynamic>{'t': 'ping'});
      } catch (_) {
        // watchdog handles a dead channel
      }
    });
  }

  void _attach(SecureChannel channel) {
    _secure = channel;
    // A (re)attached channel starts a fresh session leg: pause
    // states from the previous leg must not leak into it
    // (v0.6.38). The host re-reports them if they still apply
    // only when they change, so carrying a stale "paused"
    // over could otherwise stick forever.
    _capturePaused = false;
    _sensitivePaused = false;
    _ownerPaused = false;
    _appHidden = false;
    // The transfer ledgers settle at the same boundary
    // (v0.6.93): a receive expectation or an unanswered
    // send from the previous leg must not live into this
    // one. See the mixin for the full reasoning.
    resetTransferForNewLeg();
    _sub?.cancel();
    _sub = channel.messages.listen(
      (msg) {
        // Per-message isolation (v0.6.80): same guard as the
        // host session page — a type-mismatched field or a
        // bad frame payload from the peer drops this one
        // message instead of escaping as an uncaught error.
        // The callback stays synchronous, so message order
        // is exactly as before.
        try {
          _lastActivity = DateTime.now();
          if (msg['t'] == 'ping') {
            secure.sendJson(<String, dynamic>{'t': 'pong'});
            return;
          }
          if (msg['t'] == 'pong') return;
          if (msg['t'] == 'sensitive') {
            setState(() => _sensitivePaused = msg['on'] == true);
            return;
          }
          if (msg['t'] == 'capturePaused') {
            setState(() => _capturePaused = msg['on'] == true);
            return;
          }
          if (msg['t'] == 'ownerPaused') {
            setState(() => _ownerPaused = msg['on'] == true);
            return;
          }
          if (msg['t'] == 'appHidden') {
            setState(() => _appHidden = msg['on'] == true);
            return;
          }
          if (msg['t'] == 'keyResult') {
            if (msg['ok'] != true && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('对方未开启无障碍或 Shizuku，快捷键没生效。')),
              );
            }
            return;
          }
          if (msg['t'] == 'text') {
            // Total decode (v0.6.146): twin of the host
            // session page's text branch — a wrong-typed
            // text field reads as absent and lands on the
            // empty rule instead of throwing into the guard.
            final t = msgString(msg, 'text') ?? '';
            if (t.isNotEmpty && mounted) {
              setState(() => _receivedText = truncateTextMessage(t));
            }
            return;
          }
          if (msg['t'] == 'fileAnswer' ||
              msg['t'] == 'fileOffer' ||
              msg['t'] == 'fileData') {
            handleFileMessage(msg);
            return;
          }
          if (msg['t'] == 'frame') {
            // Total decode (v0.6.147): a wrong-typed jpg
            // reads as absent instead of throwing into the
            // guard — twin of the host stats read.
            final jpg = msgString(msg, 'jpg');
            if (jpg != null) {
              setState(() {
                _image = base64Decode(jpg);
                // Only positive dimensions are believable
                // (v0.6.107): a literal 0 from a buggy or
                // foreign host must not poison the badge or
                // the letterbox gesture mapping.
                _frameW = frameDimOr(msgNum(msg, 'w'), _frameW);
                _frameH = frameDimOr(msgNum(msg, 'h'), _frameH);
                _lastFrameAt = DateTime.now();
                _frameTimes.add(DateTime.now());
                _totalFrames += 1;
                _firstFrameAt ??= DateTime.now();
              });
            }
          } else if (msg['t'] == 'bye') {
            setState(() => _peerGone = true);
          }
        } catch (_) {
          // dropped: one bad message, session carries on
        }
      },
      onDone: () {
        // Socket closed underneath us: the watchdog will reconnect.
        _lastActivity = DateTime.fromMillisecondsSinceEpoch(0);
      },
      onError: (_, __) {
        // Same landing as onDone, word-for-word the host
        // session page's stream contract (v0.6.148): no
        // error event can reach here today (FrameChannel
        // turns socket errors into close, decrypt is total
        // on both implementations — see the audit card),
        // but the two subscribers hold identical contracts
        // so a future loss of totality fails fast here too
        // instead of surfacing as an uncaught async error.
        _lastActivity = DateTime.fromMillisecondsSinceEpoch(0);
      },
    );
  }

  void _watchdog() {
    // Same stand-down set as the heartbeat (v0.6.110).
    if (livenessStandDown(
        reconnecting: _reconnecting,
        peerGone: _peerGone,
        disconnected: _disconnected)) {
      return;
    }
    if (DateTime.now().difference(_lastActivity).inSeconds > 10) {
      _reconnect();
    }
  }

  /// Reconnect with the SAME session key (resume window on the host is
  /// 30 s). The pairing code is never reused.
  Future<void> _reconnect() async {
    if (_reconnecting) return;
    setState(() => _reconnecting = true);
    final old = secure;
    await _sub?.cancel();
    await old.frames.destroy();
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    _reconnectDeadline = deadline;
    while (mounted && !_disconnected && DateTime.now().isBefore(deadline)) {
      FrameChannel? channel;
      try {
        // Re-resolve by name before every attempt (v0.6.61):
        // the host may have re-registered at a new address
        // during the break. The first attempt still uses the
        // connect-time address (the plain blip case); a
        // resolver miss keeps the address we had.
        final resolved = widget.hostAddressResolver?.call();
        if (resolved != null && resolved.isNotEmpty) _address = resolved;
        final socket = await Socket.connect(_address, sessionPort,
            timeout: const Duration(seconds: 4));
        channel = FrameChannel(socket);
        final name = await AppSettings.effectiveDeviceName(
            await NativeBridge.deviceName());
        channel.sendJson(<String, dynamic>{
          't': 'resume',
          'fp': widget.fingerprint,
          'name': name,
        });
        final reply =
            await channel.messages.first.timeout(const Duration(seconds: 5));
        final msg = jsonDecode(utf8.decode(reply)) as Map<String, dynamic>;
        if (msg['t'] == 'accept') {
          // The user may have tapped disconnect while this
          // attempt was in flight (v0.6.74): _disconnect
          // has already recorded the session and is popping
          // the page, and dispose() skips its channel
          // teardown because _disconnected is set — so
          // attaching here would resurrect the session and
          // leave the fresh channel open with nobody owning
          // it, while the host sits in a ghost session
          // until its heartbeat gives up (~10 s). Refuse
          // the attach and close the fresh channel instead;
          // the host sees it drop at once.
          if (_disconnected || !mounted) {
            await channel.destroy();
            return;
          }
          // Resume accepts from v0.6.59+ hosts re-report the
          // input-path state (it may have been toggled during
          // the break); older hosts omit the field and the
          // current value stands — the same absence rule as
          // the first accept in v0.5.0. Parse matches the join
          // page: anything but explicit false counts as true.
          if (msg.containsKey('a11y')) {
            _hostA11y = msg['a11y'] != false;
          }
          final channel2 = SecureChannel(channel, widget.crypto);
          _lastActivity = DateTime.now();
          _attach(channel2);
          if (mounted) {
            setState(() {
              _reconnecting = false;
              _reconnectDeadline = null;
            });
          }
          return;
        }
        await channel.destroy();
      } catch (_) {
        await channel?.destroy();
      }
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (mounted) {
      setState(() {
        _reconnecting = false;
        _reconnectDeadline = null;
        _peerGone = true;
      });
    }
  }

  @override
  void dispose() {
    NativeBridge.setKeepScreenOn(false);
    _ticker?.cancel();
    _heartbeat?.cancel();
    _sub?.cancel();
    if (!_disconnected) {
      _disconnected = true;
      // The bye must actually leave before the channel is
      // destroyed (v0.6.77): sendJson awaits the encryption
      // while destroy() closes the frame channel
      // synchronously up to its first await, so fired off
      // back-to-back the destroy used to win the race and
      // the bye was silently dropped — the host still ended
      // the session via the socket close, but a beat later
      // and with the wrong reason ('lost' instead of
      // 'ended'). dispose cannot await; chain the destroy
      // behind the bye instead. Both steps are local and
      // always complete.
      // The stats ride INSIDE the same chain, ahead of the
      // bye (v0.6.156): fired loose, the stats send raced
      // this chain — both sends await an async encrypt, so
      // if the bye landed first the destroy closed the
      // channel and the stats send became a silent no-op
      // on a closed channel. _disconnect has always awaited
      // stats before its bye; dispose now holds the same
      // order: stats, bye, destroy. _sendStats never throws
      // (internal catch, null early-return), so the chain
      // cannot stall on it.
      final ch = secure;
      unawaited(() async {
        await _sendStats();
        try {
          await ch.sendJson(<String, dynamic>{'t': 'bye'});
        } catch (_) {
          // best effort only, same as _disconnect
        }
        await ch.frames.destroy();
      }());
    }
    // Leaving the page by any route records the session once
    // (v0.6.7); _disconnect already awaited it, the guard makes
    // this a no-op then. Unawaited here: dispose cannot await, and
    // the write still lands because the app process stays alive.
    _recordHistory();
    super.dispose();
  }

  Future<void> _disconnect() async {
    if (_disconnected) return;
    _disconnected = true;
    await _sendStats();
    try {
      await secure.sendJson(<String, dynamic>{'t': 'bye'});
    } catch (_) {
      // ignore
    }
    await _recordHistory();
    await secure.frames.destroy();
    // Pop THIS page even if a dialog it opened is on top
    // (v0.6.67, see the mixin).
    popSelfAsSessionEnd();
  }

  Future<void> _sendText() async {
    final text = await _promptOutgoingText(context);
    if (text == null || !mounted) return;
    try {
      await secure.sendJson(<String, dynamic>{'t': 'text', 'text': text});
    } catch (_) {
      // A dead channel is handled by the watchdog.
    }
  }

  Future<void> _sendKey(String key) async {
    HapticFeedback.selectionClick();
    try {
      await secure.sendJson(<String, dynamic>{'t': 'key', 'key': key});
    } catch (_) {
      // A dead channel is handled by the watchdog; never fake success.
    }
  }

  bool get _frameStale =>
      _image != null &&
      _lastFrameAt != null &&
      DateTime.now().difference(_lastFrameAt!).inSeconds >= 5;

  double get _fps {
    final now = DateTime.now();
    _frameTimes.removeWhere((t) => now.difference(t).inSeconds > 4);
    return _frameTimes.length / 4.0;
  }

  /// Whether session controls can actually reach the peer
  /// (v0.6.35). Once the peer is gone (said bye, or the
  /// resume window ran out) or while a reconnect is still
  /// pointing at the destroyed old channel, every send is a
  /// silent no-op — so the controls disable instead of
  /// faking success (the quick keys even fired a haptic).
  /// The disconnect actions stay live: they are the exit.
  bool get _controlsLive => !_peerGone && !_reconnecting;

  /// Remote input (gestures + quick keys) is narrower than
  /// the other controls (v0.6.54): while the host's sharing
  /// is paused — sensitive app in front, capture revoked,
  /// the owner deliberately paused (v0.6.205), or a listed
  /// app in front (v0.6.206) — this side is looking at a
  /// frozen frame, so input would land blind.
  /// Text and file sending keep _controlsLive: they never
  /// touch the host's foreground app.
  bool get _inputLive =>
      _controlsLive &&
      !_sensitivePaused &&
      !_capturePaused &&
      !_ownerPaused &&
      !_appHidden;

  String get _statusCategory {
    if (_peerGone) return 'gone';
    if (_reconnecting) return 'reconnecting';
    // Capture revoked on the host (v0.6.38): no frames exist
    // at all, so this outranks both the sensitive pause (a
    // moot point while nothing is captured) and the stale
    // guess below.
    if (_capturePaused) return 'capturePaused';
    // Owner pause (v0.6.205): a deliberate act by the person
    // being helped outranks the automatic sensitive pause —
    // if both apply, this is the one they chose to show.
    if (_ownerPaused) return 'ownerPaused';
    // List hit (v0.6.206): mutually exclusive with the
    // sensitive pause by construction (the host's decision
    // returns one reason); ranked above it for determinism.
    if (_appHidden) return 'appHidden';
    if (_sensitivePaused) return 'sensitive';
    if (_frameStale) return 'stale';
    return 'connected';
  }

  String get _statusText {
    switch (_statusCategory) {
      case 'gone':
        // Wording unified with the connect-wait peer-gone
        // line (connectFailureText) in v0.6.209: same role,
        // same event, one sentence — the in-session face
        // had drifted to a shorter variant in v0.6.78's era.
        return '对方已断开连接。';
      case 'reconnecting':
        final left = _reconnectDeadline?.difference(DateTime.now()).inSeconds;
        return reconnectStatusText(left);
      case 'capturePaused':
        return '对方的屏幕共享被系统暂停，等对方重新开始。';
      case 'ownerPaused':
        return '对方已暂停协助';
      case 'appHidden':
        return '当前应用已被对方设为不可见';
      case 'sensitive':
        return '敏感应用已暂停共享';
      case 'stale':
        return '画面几秒没更新：可能屏幕没变化，也可能已断开。';
      default:
        return '已加密连接 · 指纹 ${widget.fingerprint} · 点=点击，拖=滑动';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '正在协助：${widget.hostName}',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          // Busy face (v0.6.178): the icon slot carries the
          // spinner while the peer-confirm wait runs.
          IconButton(
            onPressed: (fileBusy || !_controlsLive) ? null : sendFile,
            tooltip: '发文件',
            icon: fileBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.attach_file),
          ),
          IconButton(
            onPressed: _controlsLive ? _sendText : null,
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: '发文字',
          ),
          IconButton(
            onPressed: _disconnect,
            icon: const Icon(Icons.stop_circle),
            tooltip: '断开',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const Icon(Icons.lock, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: fadeSwitch(
                    context: context,
                    ms: 200,
                    child: Align(
                      key: ValueKey<String>(_statusCategory),
                      alignment: Alignment.centerLeft,
                      child: Text(_statusText),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_image != null && !_peerGone) ...[
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: _fps),
                        duration: motionDuration(context, 600),
                        curve: kEmphasizedDecelerate,
                        builder: (context, value, _) => Text(
                          // Through formatFps (v0.6.210): the
                          // live readout and the recorded fps
                          // share ONE format definition — the
                          // hand-built twin that lived here
                          // could have drifted silently.
                          '${formatFps(value)} · ',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                    _SessionElapsed(
                      compact: true,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '密钥指纹：${widget.fingerprint}（与对方一致才对）',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          if (!_hostA11y && !_peerGone)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(
                children: [
                  Icon(Icons.touch_app_outlined,
                      size: 16, color: Theme.of(context).colorScheme.error),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text('对方还没开无障碍：能看画面，点按和按键不会生效。'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Center(
              child: _image == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.screen_share_outlined,
                              size: 44,
                              color: Theme.of(context).colorScheme.outline),
                          const SizedBox(height: 12),
                          const Text(
                            '等对方开始共享，画面会出现在这里。',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        // Displayed rect of the frame under BoxFit.contain,
                        // so gesture coordinates map to the picture itself,
                        // not to any letterbox margin.
                        final aspect = (_frameW > 0 && _frameH > 0)
                            ? _frameW / _frameH
                            : 9 / 16;
                        var dispW = constraints.maxWidth;
                        var dispH = dispW / aspect;
                        if (dispH > constraints.maxHeight) {
                          dispH = constraints.maxHeight;
                          dispW = dispH * aspect;
                        }
                        return GestureDetector(
                          onTapUp: (details) async {
                            if (!_inputLive) return;
                            final local = details.localPosition;
                            await secure.sendJson(<String, dynamic>{
                              't': 'tap',
                              'x': (local.dx / dispW).clamp(0.0, 1.0),
                              'y': (local.dy / dispH).clamp(0.0, 1.0),
                            });
                          },
                          onPanStart: (details) {
                            if (!_inputLive) return;
                            _panStart = details.localPosition;
                            _panStartAt = DateTime.now();
                          },
                          onPanEnd: (details) async {
                            if (!_inputLive) return;
                            final start = _panStart;
                            if (start == null) return;
                            final end = details.localPosition;
                            final ms = DateTime.now()
                                .difference(_panStartAt ?? DateTime.now())
                                .inMilliseconds;
                            await secure.sendJson(<String, dynamic>{
                              't': 'swipe',
                              'x1': (start.dx / dispW).clamp(0.0, 1.0),
                              'y1': (start.dy / dispH).clamp(0.0, 1.0),
                              'x2': (end.dx / dispW).clamp(0.0, 1.0),
                              'y2': (end.dy / dispH).clamp(0.0, 1.0),
                              'ms': ms.clamp(50, 2000),
                            });
                          },
                          child: SizedBox(
                            width: dispW,
                            height: dispH,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Image.memory(
                                    _image!,
                                    fit: BoxFit.fill,
                                    gaplessPlayback: true,
                                    semanticLabel: '对方的屏幕画面',
                                  ),
                                ),
                                // Received-frame resolution badge
                                // (v0.5.5): sits on the picture, the
                                // stack is exactly the gesture box so
                                // tap mapping is unchanged.
                                if (_frameW > 0 && _frameH > 0)
                                  Positioned(
                                    right: 8,
                                    bottom: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.black54,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '$_frameW × $_frameH',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: Colors.white),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          AnimatedSize(
            duration: motionDuration(context, 300),
            curve: kEmphasizedDecelerate,
            child: _receivedText == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: fadeSwitch(
                      context: context,
                      ms: 300,
                      child: _ReceivedTextCard(
                        key: ValueKey<String>(_receivedText!),
                        text: _receivedText!,
                        onClose: () => setState(() => _receivedText = null),
                      ),
                    ),
                  ),
          ),
          receivedFileSlot(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _inputLive ? () => _sendKey('back') : null,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('返回'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _inputLive ? () => _sendKey('home') : null,
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('桌面'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _inputLive ? () => _sendKey('recents') : null,
                    icon: const Icon(Icons.layers_outlined),
                    label: const Text('最近'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _disconnect,
                icon: const Icon(Icons.stop_circle),
                label: const Text('断开连接'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

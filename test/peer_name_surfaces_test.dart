// v0.6.211 third-order cross-surface pass #4: the PEER's
// name is one fact per direction. On the controller side
// it resolves through controllerDisplayName (accept-
// reported name > picked name > generic placeholder) and
// that one result feeds the recents record, the session
// title and the guest history. On the host side the hello
// name travels one chain — JoinRequest.deviceName →
// request card → session controllerName → banner +
// history — with the resume leg entering the same slot.
// A missing name must fall back to the SAME placeholder
// everywhere: before v0.6.211 the host's fresh path said
// one word and its resume path another.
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
  test('one generic placeholder for an unnamed peer', () {
    // Six placeholder sites (controllerDisplayName,
    // RecentDevice.fromJson, discovery row fallback,
    // ControllerSessionPage default, fresh JoinRequest,
    // resume peerName) + one ordinary prose use in the
    // home permissions subtitle.
    expect(_count('对方设备'), 7);
    // The two drifted fallbacks must not exist.
    expect(_count('未知设备'), 0);
    expect(_count("?? '对方'"), 0);
  });

  test('controller-side peer name has one resolver', () {
    expect(_count('controllerDisplayName('), 2); // def + JoinPage call
  });

  test('host-side peer name enters one slot from both legs', () {
    expect(_count('controllerName: request.deviceName'), 1);
    expect(_count('controllerName: peerName'), 1);
  });
}

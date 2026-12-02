// v0.6.237 third-order cross-surface pass #30: when
// the controller opens a listed app (v0.6.206), ONE
// hit event produces the owner's three LOCAL
// surfaces — popup, system notification, history
// count — from a single fire point, and nothing
// about the app goes back on the wire (the
// controller only ever sees black frames and dead
// input). The alert function is the notification's
// only caller for this event.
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
  test('one fire point for the owner alert', () {
    // Rising-edge call + definition.
    expect(_count('_fireHiddenAppAlert('), 2);
  });

  test('the owner notification has one caller for this event', () {
    // Bridge definition + the alert function's call.
    expect(_count('postOwnerNotification('), 2);
    expect(_count("'名单应用被打开'"), 1);
  });

  test('the popup title exists once', () {
    expect(_count('对方打开了不可见的应用'), 1);
  });

  test('the dismiss path is a single function too', () {
    // Definition + two call sites: the falling edge
    // (foreground app leaves the listed state) and
    // the alert's own auto-dismiss.
    expect(_count('_dismissHiddenAppAlert('), 3);
  });
}

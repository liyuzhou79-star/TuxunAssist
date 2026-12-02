// v0.6.225 third-order cross-surface pass #18: the
// built-in sensitive-apps list (payment/banking) is
// ONE compile-time set, consulted at ONE call site —
// first, inside the single visibility verdict
// (hiddenReasonFor), ahead of the own-package and
// user-list logic, so the built-in protection always
// wins and cannot be switched off. The user list is
// stored separately; the two are only unioned inside
// that verdict, never in storage. The session tells
// 'sensitive pause' from 'list hidden' purely by the
// verdict value. The list page's wording carries no
// count, so it can never go stale when the list
// changes.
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
  test('one list definition with eight packages', () {
    expect(_count('static const Set<String> packages'), 1);
    final src = File('lib/sensitive_apps.dart').readAsStringSync();
    expect("'com.".allMatches(src).length, 8);
  });

  test('one check, one call site, first in the verdict', () {
    expect(_count('SensitiveApps.isSensitive('), 1);
    final src = File('lib/app_visibility.dart').readAsStringSync();
    final checkAt = src.indexOf('SensitiveApps.isSensitive(');
    final ownAt = src.indexOf('packageName == ownPackage');
    expect(checkAt, greaterThanOrEqualTo(0));
    expect(ownAt, greaterThan(checkAt));
  });

  test('the session branches on the verdict only', () {
    // Verdict return + the session's sensitive branch.
    expect(_count('HiddenReason.builtin'), 2);
    expect(_count('reason == HiddenReason.builtin'), 1);
  });

  test('the list page wording carries no count', () {
    expect(_count('支付、银行类应用一直不可见，不用加。'), 1);
  });
}

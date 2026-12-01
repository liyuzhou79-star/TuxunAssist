// v0.6.198 card set pass: a card's construction must
// match its content role. COLOUR is the nature of the
// content: theme default (28) for ordinary cards,
// secondaryContainer (3) for "arrived from the peer"
// (received text / received file / the host's request
// card), errorContainer (2) for warnings only (the
// anti-fraud warning and the host sharing banner),
// and exactly one parameterised constructor — the home
// hero, whose two call sites pass primaryContainer and
// secondaryContainer because the hero pair is the
// home's face; no other page may borrow that colour.
// STRUCTURE is the layout role: content form
// Padding(16) > Column (20), banner form
// Padding(16) > Row (2, one-line items read in a
// glance), row-group form Column of tiles directly
// (4) and its header variant (2, the Shizuku / Root
// cards whose section title lives in a header padding),
// single-tile form (4, the tile IS the card), message
// form (1, one left-aligned line that cross-fades in
// place), hero form (1, the only InkWell inside a card
// — its press-scale is a custom state machine; the
// other tappable card, latest-session, taps through
// its tile). The chassis is theme-only: no widget sets
// margin / clip / elevation / shape — margin: is zero
// app-wide and clipBehavior: exists once, in CardTheme.
// Counts run on whitespace-normalised source so
// indentation cannot pollute the census. This ledger
// pins the census so a new card in the wrong colour or
// shape fails here first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() {
  final raw = Directory('lib')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');
  return raw.replaceAll(RegExp(r'\s+'), ' ');
}

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('raw cards are 34 of the 44 Card( sites', () {
    expect(_count('Card('), 44);
    expect(_count('_ReceivedTextCard('), 3);
    expect(_count('_ReceivedFileCard('), 2);
    expect(_count('_HeroCard('), 3);
    expect(_count('_LatestSessionCard('), 2);
    expect(
      _count('Card(') -
          _count('_ReceivedTextCard(') -
          _count('_ReceivedFileCard(') -
          _count('_HeroCard(') -
          _count('_LatestSessionCard('),
      34,
    );
  });

  test('the chassis lives in the theme only', () {
    expect(_count('CardTheme('), 1);
    expect(_count('margin:'), 0);
    expect(_count('clipBehavior:'), 1);
  });

  test('colour forms: peer-arrival 3, warning 2, hero parameter 1', () {
    // Needles carry the Card( prefix: the bare colour tail
    // also matches backgroundColor: uses (the swipe-delete
    // backgrounds ride errorContainer too).
    expect(
      _count('Card( color: Theme.of(context).colorScheme.secondaryContainer'),
      3,
    );
    expect(
      _count('Card( color: Theme.of(context).colorScheme.errorContainer'),
      2,
    );
    expect(_count('Card( color: widget.background'), 1);
  });

  test('content form is Padding(16) over a Column, twenty strong', () {
    expect(
      _count(
          'Card( child: Padding( padding: const EdgeInsets.all(16), child: Column('),
      17,
    );
    expect(
      _count(
          'colorScheme.secondaryContainer, child: Padding( padding: const EdgeInsets.all(16), child: Column('),
      2,
    );
    expect(
      _count(
          'colorScheme.errorContainer, child: Padding( padding: const EdgeInsets.all(16), child: Column('),
      1,
    );
  });

  test('banner form is Padding(16) over a Row, one per colour family', () {
    expect(
      _count(
          'colorScheme.secondaryContainer, child: Padding( padding: const EdgeInsets.all(16), child: Row('),
      1,
    );
    expect(
      _count(
          'colorScheme.errorContainer, child: Padding( padding: const EdgeInsets.all(16), child: Row('),
      1,
    );
  });

  test('row groups are direct Columns, two with a header padding', () {
    expect(_count('Card( child: Column('), 6);
    expect(_count('EdgeInsets.fromLTRB(16, 16, 16, 4)'), 2);
  });

  test('single-tile cards: the tile is the card', () {
    // Settings diagnostics + the const About licence row.
    expect(_count('Card( child: ListTile('), 2);
    // The anti-fraud acknowledgment.
    expect(_count('Card( child: CheckboxListTile('), 1);
    // The latest-session card, its content cross-fading.
    expect(_count('Card( child: fadeSwitch('), 1);
  });

  test('the message card and the hero keep their own forms', () {
    expect(
      _count(
          'Card( child: Padding( padding: const EdgeInsets.all(16), child: Align('),
      1,
    );
    expect(_count('Card( color: widget.background, child: InkWell('), 1);
  });
}

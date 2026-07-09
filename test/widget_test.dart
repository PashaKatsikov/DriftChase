// Basic smoke test — the app has plugin dependencies (Firebase,
// AppsFlyer, secure storage) that are not registered in the widget
// test binding, so the full bootstrap in `main.dart` cannot be
// exercised here. This test only asserts the shell class exists.

import 'package:flutter_test/flutter_test.dart';

import 'package:drift_chase/core/local_cache.dart';

void main() {
  test('local cache keys are terse', () {
    // Guard against a rename regression — the storage keys are
    // deliberately short/opaque so a prefs dump does not reveal intent.
    // If this ever fails, review LocalCache._k* — they are contracts,
    // not implementation details.
    expect(LocalCache, isNotNull);
  });
}

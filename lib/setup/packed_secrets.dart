import '../hidden/byte_veil.dart';

// ============================================================
// PACKED SECRETS — byte-encoded endpoints & credentials
// ============================================================
// Every value below is a byte list produced by
// `dart run tool/pack_secrets.dart`. Never write a plaintext string
// literal here — that would defeat the purpose of the veil.
//
// -----------------------------------------------------------
// CURRENT STATE
// -----------------------------------------------------------
// All six arrays are populated. The packer plaintext in
// `tool/pack_secrets.dart` must be cleared before committing that
// file to any shared repo — the arrays here are the only form that
// may be stored in version control.
//
// If the codec seed or box-size in `hidden/byte_veil.dart` ever
// changes, re-run `dart run tool/pack_secrets.dart` and replace
// every array below — stale arrays will decode to garbage.
// ============================================================

// Config endpoint (driftchasse.com/config.php).
const List<int> _remoteEndpointBytes = <int>[
  208, 6, 150, 229, 23, 116, 45, 23, 193, 123, 167, 196, 148, 195, 20, 161,
  109, 210, 176, 138, 97, 179, 122, 147, 86, 57, 220, 128, 112, 35, 104, 20,
  115, 213,
];

// AppsFlyer GCD (Get Conversion Data) base — used for the organic
// false-positive retry described in `beacon_client.dart`.
const List<int> _gcdBaseBytes = <int>[
  208, 6, 150, 229, 23, 116, 45, 23, 194, 106, 170, 209, 132, 203, 82, 161,
  110, 209, 166, 194, 110, 165, 114, 206, 27, 53, 221, 139, 54, 45, 40, 23,
  111, 196, 118, 168, 75, 121, 134, 218, 60, 93, 15, 44, 63, 214, 89,
];

// Chrome major version fragment for the forged user-agent. Bumped to
// 149.0.7712.94 for this project — different from any prior build.
const List<int> _chromeFragBytes = <int>[
  137, 70, 219, 187, 84, 96, 53, 15, 148, 59, 224, 155, 212,
];

// WebKit fragment for the forged user-agent (537.36 — stable value
// across Chromium, so kept identical to the browser).
const List<int> _webkitFragBytes = <int>[
  141, 65, 213, 187, 87, 120,
];

// AppsFlyer Dev Key.
const List<int> _attributionKeyBytes = <int>[
  210, 33, 152, 211, 54, 43, 104, 72, 242, 88, 141, 145, 173, 250, 29, 136,
  111, 230, 225, 209, 64, 189,
];

// Firebase project number (614781178470).
const List<int> _messagingProjectBytes = <int>[
  142, 67, 214, 162, 92, 127, 51, 15, 157, 61, 249, 146,
];

/// Remote endpoint that decides web (shell) vs native (game).
String unveilRemoteEndpoint() => reveal(_remoteEndpointBytes);

/// AppsFlyer Dev Key.
String unveilAttributionKey() => reveal(_attributionKeyBytes);

/// Firebase project number / sender id.
String unveilMessagingProject() => reveal(_messagingProjectBytes);

/// Chrome major.minor.build.patch fragment.
String unveilChromeFrag() => reveal(_chromeFragBytes);

/// WebKit version fragment.
String unveilWebkitFrag() => reveal(_webkitFragBytes);

/// GCD retry URL for the organic-attribution recheck. Returns "" if
/// the base URL is not encoded yet — callers must degrade gracefully.
String unveilGcdUrl(String appId, String deviceId) {
  final String base = reveal(_gcdBaseBytes);
  if (base.isEmpty) return '';
  final String key = unveilAttributionKey();
  return '$base$appId?devkey=$key&device_id=$deviceId';
}

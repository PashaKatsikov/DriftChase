import 'packed_secrets.dart';
import 'page_urls.dart';

// ============================================================
// APP CONFIG — Drift Chase project-wide constants
// ============================================================
// Identity is plaintext; endpoints and credentials come through
// `packed_secrets.dart` so nothing sensitive lands in the binary
// as a string literal.
// ============================================================

class DriftEnv {
  DriftEnv._();

  // ── Identity ─────────────────────────────────────────────
  //
  // These three must stay aligned across:
  //   • android/app/build.gradle.kts → applicationId + namespace
  //   • android/app/src/main/kotlin/**/MainActivity.kt package
  //   • android/app/google-services.json → package_name (when it lands)
  //
  static const String packageId = 'com.cctvdrift.cctvdriftchase';
  static const String storeMarketId = 'com.cctvdrift.cctvdriftchase';
  static const String humanName = 'Drift Chase';

  // Unused on Android; kept for the sake of a symmetrical facade.
  static const String iosStoreNumericId = '';

  // ── Resolved (encoded) endpoints ─────────────────────────
  static String get remoteEndpoint => unveilRemoteEndpoint();
  static String get attributionKey => unveilAttributionKey();
  static String get messagingProject => unveilMessagingProject();

  // ── Public URLs ──────────────────────────────────────────
  static const String privacyLink = privacyPageUrl;
  static const String supportLink = supportPageUrl;
  static const String homeLink = siteHomeUrl;

  // ── Timings ──────────────────────────────────────────────
  // How long to hide the push-permission prompt after the user taps
  // Skip. 3 days per the customer contract — do not lower without
  // written approval from the project manager.
  static const int pushPromptCooldownSec = 3 * 24 * 60 * 60;

  // Delay before a second attribution query when the first callback
  // reports af_status: "Organic" for what may be a paid install.
  static const int organicRecheckSeconds = 5;
}

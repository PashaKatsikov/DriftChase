import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/boot_mode.dart';

// ============================================================
// LOCAL CACHE — persistence for the shell
// ============================================================
// Plain flags → SharedPreferences. URLs → encrypted secure storage
// (backed by Android Keystore). Keys are intentionally short and
// opaque so a prefs dump does not reveal the shell's intent.
// ============================================================

class LocalCache {
  LocalCache({FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  // Terse keys — a prefs dump should not read like a design doc.
  static const String _kMode = 'dc_mode_r1';
  static const String _kDest = 'dc_dest_r1';
  static const String _kExp = 'dc_exp_r1';
  static const String _kPromptGate = 'dc_pgate_r1';
  static const String _kPushOk = 'dc_pushok_r1';
  static const String _kPushOsNo = 'dc_pushos_r1';
  static const String _kPending = 'dc_pending_r1';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> prepare() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Boot mode ────────────────────────────────────────────
  BootMode currentMode() => BootMode.fromStorage(_prefs.getString(_kMode));

  Future<void> setMode(BootMode mode) =>
      _prefs.setString(_kMode, mode.toStorage());

  // ── Cached content destination (encrypted) ───────────────
  Future<String?> readDestination() => _secure.read(key: _kDest);

  Future<void> saveDestination(String url) =>
      _secure.write(key: _kDest, value: url);

  // ── Destination expiry ───────────────────────────────────
  int? readExpiry() => _prefs.getInt(_kExp);

  Future<void> saveExpiry(int unixSeconds) =>
      _prefs.setInt(_kExp, unixSeconds);

  bool isDestinationStale() {
    final int? exp = readExpiry();
    if (exp == null) return true;
    return _nowSeconds() >= exp;
  }

  // ── Push permission ──────────────────────────────────────
  bool pushGranted() => _prefs.getBool(_kPushOk) ?? false;

  Future<void> setPushGranted(bool value) =>
      _prefs.setBool(_kPushOk, value);

  /// Latches to `true` when the OS-level dialog is dismissed with
  /// "Don't allow" — the system will refuse further prompts, so the
  /// invite screen must stop reappearing.
  bool pushDeniedByOs() => _prefs.getBool(_kPushOsNo) ?? false;

  Future<void> markPushDeniedByOs() =>
      _prefs.setBool(_kPushOsNo, true);

  int? readPromptGate() => _prefs.getInt(_kPromptGate);

  Future<void> savePromptGate(int unixSeconds) =>
      _prefs.setInt(_kPromptGate, unixSeconds);

  /// Whether to show the push-permission prompt before the WebView.
  bool shouldShowPushPrompt() {
    if (pushGranted()) return false;
    if (pushDeniedByOs()) return false;
    final int? until = readPromptGate();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-shot push destination (encrypted) ────────────────
  Future<void> stashPending(String? url) async {
    if (url == null) {
      await _secure.delete(key: _kPending);
    } else {
      await _secure.write(key: _kPending, value: url);
    }
  }

  Future<String?> consumePending() async {
    final String? url = await _secure.read(key: _kPending);
    if (url != null) await _secure.delete(key: _kPending);
    return url;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}

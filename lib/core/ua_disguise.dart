import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../setup/packed_secrets.dart';

// ============================================================
// UA DISGUISE — shared http client with a realistic Chrome UA
// ============================================================
// The remote POST, the AppsFlyer GCD retry, and the WebView all
// share ONE user-agent string that mimics a real Chrome on a real
// Android device. Anything containing "Dart", "Flutter" or "wv" is
// a fingerprint tell that store scanners cluster on.
//
// Chrome / WebKit fragments come from `packed_secrets.dart`, so
// they are not present in the .so string table as plain text.
//
// GAME THEME CATEGORY: crash-style (no appid/appname suffix) —
// see `.cursor/rules/gray_user_agent.mdc`. Drift Chase does not
// have slot mechanics, and appending the suffix on a non-slot
// build corrupts the partner's attribution / cashier routing.
// If the partner later signals otherwise, wrap the assembled UA
// with `+ ' appid/... appname/...'` here — and re-pack the app.
// ============================================================

class MaskedHttpClient extends http.BaseClient {
  final http.Client _delegate = http.Client();
  String _ua = 'Mozilla/5.0';

  /// Full user-agent header. Guaranteed non-empty after [assemble].
  String get userAgent => _ua;

  /// Reads device info and assembles the UA. Call once from `main()`
  /// before any bridge fires an HTTP request.
  Future<void> assemble() async {
    final String chrome = _orFallback(unveilChromeFrag(), '149.0.0.0');
    final String webkit = _orFallback(unveilWebkitFrag(), '537.36');

    try {
      final DeviceInfoPlugin info = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await info.androidInfo;
        // `a.version.release` returns the marketing Android version
        // string ("15", "14"...). We deliberately NOT use `sdkInt`
        // because a UA with "Android 35" is an obvious tell.
        final String androidVersion = a.version.release;
        final String buildTag = a.display.isNotEmpty ? a.display : a.id;
        _ua = 'Mozilla/5.0 (Linux; Android $androidVersion; '
            '${a.brand} ${a.model} Build/$buildTag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await info.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      // Fallback keeps us on a plausible modern Chrome on Android.
      _ua = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UD1A.230803.041) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }
  }

  static String _orFallback(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Single shared client used everywhere network I/O happens.
final MaskedHttpClient driftHttp = MaskedHttpClient();

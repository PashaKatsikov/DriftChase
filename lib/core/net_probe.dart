import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// NET PROBE — connectivity gate with a real DNS resolution
// ============================================================
// `connectivity_plus` reports whether an adapter is up, but not
// whether the internet is actually reachable (captive portals,
// misconfigured VPNs, etc.). We add a fast DNS lookup on top and
// treat any adapter-up state (Wi-Fi / mobile / VPN / bluetooth /
// ethernet / other) as valid connectivity — false negatives on VPN
// were burning ~10% of returning users on the reference build.
// ============================================================

class NetProbe {
  NetProbe({Connectivity? plugin})
      : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;

  static const Set<ConnectivityResult> _liveAdapters = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  /// True when the device has an adapter up AND a fresh DNS query
  /// resolves quickly. Falls back to false on any exception —
  /// callers should treat that as "assume offline".
  Future<bool> isReachable() async {
    final List<ConnectivityResult> states =
        await _plugin.checkConnectivity();
    final bool live = states.any(_liveAdapters.contains);
    if (!live) return false;

    // Deliberately try TWO hosts. A single lookup can flap on VPN
    // when the tunnel is negotiating. If either resolves, we're up.
    if (await _lookup('one.one.one.one')) return true;
    if (await _lookup('dns.google')) return true;
    return false;
  }

  Future<bool> _lookup(String host) async {
    try {
      final List<InternetAddress> answer = await InternetAddress
          .lookup(host)
          .timeout(const Duration(seconds: 7));
      return answer.isNotEmpty && answer.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Raw adapter-state stream — subscribe from screens that need to
  /// react to connectivity drops mid-session (e.g. the WebView).
  Stream<List<ConnectivityResult>> get adapterStream =>
      _plugin.onConnectivityChanged;
}

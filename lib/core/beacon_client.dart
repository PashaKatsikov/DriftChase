import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../setup/app_config.dart';
import '../setup/packed_secrets.dart';
import 'ua_disguise.dart';

// ============================================================
// BEACON CLIENT — AppsFlyer attribution + deep links + GCD retry
// ============================================================
// Collects the install conversion payload, deep-link click event
// and app-open attribution. Folds all three (verbatim) plus a small
// device-side header into the JSON body that gets POSTed to the
// remote endpoint.
//
// Organic false-positive handling: the SDK occasionally reports
// `af_status: "Organic"` on the first callback for a genuinely
// paid install. When that happens we wait, then re-query the GCD
// HTTP endpoint and prefer whichever payload came back non-organic.
//
// When the AppsFlyer dev key has not been packed yet, the client
// short-circuits: the install-data future completes with an empty
// map immediately, so the boot pipeline does not stall for 30 s.
// ============================================================

class BeaconClient {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installPayload;
  Map<String, dynamic>? _deepLinkPayload;
  Map<String, dynamic>? _reopenPayload;

  final Completer<Map<String, dynamic>> _installComplete =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkComplete = Completer<void>();

  bool _wired = false;

  /// Initialises the SDK and wires all callbacks. Safe to call once.
  Future<void> spinUp() async {
    if (_wired) return;
    _wired = true;

    final String devKey = DriftEnv.attributionKey;
    if (devKey.isEmpty) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: DriftEnv.iosStoreNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic raw) async {
      final Map<String, dynamic> payload = _flatten(raw);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: DriftEnv.organicRecheckSeconds),
        );
        final Map<String, dynamic>? recheck = await _gcdRefresh();
        _installPayload = recheck ?? payload;
      } else {
        _installPayload = payload;
      }
      _completeInstall(_installPayload ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic raw) {
      _reopenPayload = _flatten(raw);
    });

    sdk.onDeepLinking((DeepLinkResult res) {
      final Map<String, dynamic>? click = res.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkPayload = Map<String, dynamic>.from(click);
      }
      _completeDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
    }
  }

  /// Waits for the install-attribution callback, capped at [seconds].
  Future<Map<String, dynamic>> awaitInstall({int seconds = 30}) {
    return _installComplete.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits for the deep-link callback, capped at 5 s.
  Future<void> awaitDeepLink() {
    return _deepLinkComplete.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> appsFlyerUid() async {
    final AppsflyerSdk? sdk = _sdk;
    if (sdk == null) return null;
    try {
      return await sdk.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the flat JSON body for the remote query. Order:
  ///   1. install-conversion → verbatim (may set every key it wants)
  ///   2. deep-link event    → putIfAbsent
  ///   3. re-open attribution→ putIfAbsent
  ///   4. device-side fields → overwrite
  ///
  /// Never rename / drop / null-fill any AppsFlyer key — the field
  /// list is version-dependent and the backend expects verbatim
  /// forwarding.
  Future<Map<String, dynamic>> composeBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installPayload != null) body.addAll(_installPayload!);
    _deepLinkPayload?.forEach(
        (String k, dynamic v) => body.putIfAbsent(k, () => v));
    _reopenPayload?.forEach(
        (String k, dynamic v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await appsFlyerUid() ?? '';
    body['bundle_id'] = DriftEnv.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = DriftEnv.storeMarketId;
    body['locale'] = locale;

    // Push fields are OMITTED (not sent as empty / null) when FCM has
    // no token yet — the backend distinguishes "no push subsystem"
    // from "empty token" and routes differently. See TZ §"Push".
    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String messagingProject = DriftEnv.messagingProject;
    if (messagingProject.isNotEmpty) {
      body['firebase_project_id'] = messagingProject;
    }

    if (kDebugMode) {
      debugPrint('[BeaconClient] body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _gcdRefresh() async {
    try {
      final String? deviceId = await appsFlyerUid();
      if (deviceId == null) return null;

      final String appId = Platform.isIOS
          ? DriftEnv.iosStoreNumericId
          : DriftEnv.packageId;
      final String url = unveilGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await driftHttp
          .get(
            Uri.parse(url),
            headers: <String, String>{
              'authorization': 'Bearer ${DriftEnv.attributionKey}',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _completeInstall(Map<String, dynamic> data) {
    if (!_installComplete.isCompleted) _installComplete.complete(data);
  }

  void _completeDeepLink() {
    if (!_deepLinkComplete.isCompleted) _deepLinkComplete.complete();
  }

  static Map<String, dynamic> _flatten(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final dynamic inner = raw['payload'] ?? raw['data'] ?? raw;
    if (inner is Map) {
      return inner.map((dynamic k, dynamic v) =>
          MapEntry<String, dynamic>(k.toString(), v));
    }
    return <String, dynamic>{};
  }
}

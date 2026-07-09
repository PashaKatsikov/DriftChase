import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/beacon_client.dart';
import 'core/local_cache.dart';
import 'core/net_probe.dart';
import 'core/push_pipeline.dart';
import 'core/remote_dispatcher.dart';
import 'core/ua_disguise.dart';
import 'root/root_app.dart';

// ============================================================
// main.dart — bootstrap for Drift Chase
// ============================================================
// Wiring order (must not change without reading the guide):
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + AppCheck   — wrapped in try/catch so a missing
//      google-services.json is not a hard-crash. The shell simply
//      degrades to the native drift game.
//   3. Orientation whitelist — all four during the boot / shell
//      screens. The game re-locks to portrait when it opens.
//   4. Transparent status bar with light icons — the loading art
//      is edge-to-edge.
//   5. driftHttp.assemble() — forges the shared user-agent BEFORE
//      any bridge does I/O.
//   6. LocalCache.prepare() — reads SharedPreferences into memory
//      so BootPilot's first frame can decide the route synchronously.
//   7. Bridges are constructed but NOT `spinUp()`-ed here — they
//      wake up inside BootPilot after the UI is on screen.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase + AppCheck are optional until google-services.json ships
  // — never gate startup on them.
  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  await driftHttp.assemble();

  final LocalCache cache = LocalCache();
  await cache.prepare();

  final NetProbe probe = NetProbe();
  final BeaconClient beacon = BeaconClient();
  final RemoteDispatcher remote = RemoteDispatcher(cache);
  final PushPipeline pushes = PushPipeline(cache);

  runApp(RootApp(
    cache: cache,
    probe: probe,
    beacon: beacon,
    remote: remote,
    pushes: pushes,
  ));
}

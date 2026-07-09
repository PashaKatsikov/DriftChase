import 'package:flutter/material.dart';

import '../core/beacon_client.dart';
import '../core/local_cache.dart';
import '../core/net_probe.dart';
import '../core/push_pipeline.dart';
import '../core/remote_dispatcher.dart';
import '../setup/app_config.dart';
import '../theme.dart';
import 'boot_pilot.dart';

/// Top-level MaterialApp. Owns the long-lived shell services and
/// hands them to the boot pilot that runs the routing decision on
/// its first frame.
class RootApp extends StatelessWidget {
  const RootApp({
    super.key,
    required this.cache,
    required this.probe,
    required this.beacon,
    required this.remote,
    required this.pushes,
  });

  final LocalCache cache;
  final NetProbe probe;
  final BeaconClient beacon;
  final RemoteDispatcher remote;
  final PushPipeline pushes;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: DriftEnv.humanName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: BootPilot(
        cache: cache,
        probe: probe,
        beacon: beacon,
        remote: remote,
        pushes: pushes,
      ),
    );
  }
}

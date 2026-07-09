import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../core/beacon_client.dart';
import '../core/local_cache.dart';
import '../core/net_probe.dart';
import '../core/push_pipeline.dart';
import '../core/remote_dispatcher.dart';
import '../gates/no_signal_gate.dart';
import '../gates/push_prompt_gate.dart';
import '../gates/content_frame.dart';
import '../game/game_assets.dart';
import '../models/boot_mode.dart';
import '../models/remote_verdict.dart';
import '../screens/menu_screen.dart';
import '../services/game_prefs.dart';
import '../theme.dart';

// ============================================================
// BOOT PILOT — loading screen + routing decision engine
// ============================================================
// This is the single startup screen. Renders the orientation-aware
// loading artwork with an animated progress bar and cycling
// "Loading…" caption, while resolving:
//
//   1. Persisted boot mode (arcade / content / pristine).
//   2. Connectivity (real DNS probe, not just adapter state).
//   3. AppsFlyer install attribution + deep link.
//   4. The remote endpoint's verdict.
//
// Then routes to exactly one of:
//   * ContentFrame(url) — content (WebView) flow, gray path
//   * MenuScreen         — native drift game, white path
//   * NoSignalGate       — first-launch offline, retry restarts
//
// [FIRST-LAUNCH UX INVARIANT — do not weaken]
// If a first-launch device is offline (installed via a tracking
// link with Wi-Fi off), we short-circuit into NoSignalGate BEFORE
// the AppsFlyer SDK even initialises. Retry rebuilds this widget
// from scratch, which re-runs the full pipeline. TZ §"OneLink +
// Offline install".
// ============================================================

class BootPilot extends StatefulWidget {
  const BootPilot({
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
  State<BootPilot> createState() => _BootPilotState();
}

class _BootPilotState extends State<BootPilot>
    with SingleTickerProviderStateMixin {
  double _progress = 0.04;
  bool _routed = false;
  late final AnimationController _dotCycle;

  @override
  void initState() {
    super.initState();
    // Loading + shell screens allow every orientation. The game
    // re-locks to portrait inside `_bootArcade`.
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);

    _dotCycle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.pushes.onTokenRotated = _pushTokenRepost;
    _drive();
  }

  @override
  void dispose() {
    widget.pushes.onTokenRotated = null;
    _dotCycle.dispose();
    super.dispose();
  }

  void _lift(double v) {
    if (mounted) setState(() => _progress = v);
  }

  Future<void> _drive() async {
    await widget.pushes.spinUp();
    _lift(0.20);

    switch (widget.cache.currentMode()) {
      case BootMode.arcade:
        await _bootArcade(initialLift: 0.45);
        break;
      case BootMode.content:
        await _resumeContent();
        break;
      case BootMode.pristine:
        await _firstBoot();
        break;
    }
  }

  Future<void> _firstBoot() async {
    if (!await widget.probe.isReachable()) {
      _showNoSignal();
      return;
    }
    _lift(0.40);

    await widget.beacon.spinUp();
    await Future.wait<void>(<Future<void>>[
      widget.beacon.awaitInstall(),
      widget.beacon.awaitDeepLink(),
    ]);
    _lift(0.72);

    final RemoteVerdict verdict = await _query();
    if (verdict.approved && verdict.hasDestination) {
      await widget.cache.setMode(BootMode.content);
      _lift(1.0);
      await _dwell();
      _toContent(verdict.destination!);
    } else {
      await widget.cache.setMode(BootMode.arcade);
      await _bootArcade(initialLift: 0.86);
    }
  }

  Future<void> _resumeContent() async {
    if (!await widget.probe.isReachable()) {
      _lift(1.0);
      _showNoSignal();
      return;
    }
    _lift(0.40);

    // A pending cold-tap push URL wins over both cache and network.
    final String? pending = await widget.cache.consumePending();
    if (pending != null) {
      _lift(1.0);
      await _dwell();
      _toContent(pending);
      return;
    }

    final String? cached = await widget.cache.readDestination();

    await widget.beacon.spinUp();
    await Future.wait<void>(<Future<void>>[
      widget.beacon.awaitInstall(seconds: 10),
      widget.beacon.awaitDeepLink(),
    ]);
    _lift(0.74);

    final RemoteVerdict verdict = await _query();
    _lift(1.0);
    await _dwell();

    if (verdict.approved && verdict.hasDestination) {
      _toContent(verdict.destination!);
    } else if (cached != null) {
      _toContent(cached);
    } else {
      _showNoSignal();
    }
  }

  Future<RemoteVerdict> _query() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.beacon.composeBody(
      locale: locale,
      pushToken: widget.pushes.token,
    );
    return widget.remote.query(body);
  }

  void _pushTokenRepost(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.beacon.composeBody(
      locale: locale,
      pushToken: token,
    );
    widget.remote.query(body);
  }

  Future<void> _dwell() =>
      Future<void>.delayed(const Duration(milliseconds: 320));

  // ── Routing targets ──

  Future<void> _bootArcade({required double initialLift}) async {
    _lift(initialLift);
    // Native game is portrait-only.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await GamePrefs.instance.init();
    await GameAssets.instance.load(AppAssets.preloadImages);
    _lift(1.0);
    await _dwell();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, a, b) => const MenuScreen(),
        transitionsBuilder: (_, anim, c, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _toContent(String url) {
    if (_routed || !mounted) return;
    _routed = true;
    if (widget.cache.shouldShowPushPrompt()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PushPromptGate(
            cache: widget.cache,
            pushes: widget.pushes,
            probe: widget.probe,
            destination: url,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ContentFrame(
            url: url,
            cache: widget.cache,
            pushes: widget.pushes,
            probe: widget.probe,
          ),
        ),
      );
    }
  }

  void _showNoSignal() {
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalGate(
          onRetryBuild: (_) => BootPilot(
            cache: widget.cache,
            probe: widget.probe,
            beacon: widget.beacon,
            remote: widget.remote,
            pushes: widget.pushes,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.horizontalLoading
        : AppAssets.verticalLoading;
    final Size size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0xB3060A14)],
              ),
            ),
          ),
          // Not wrapped in SafeArea — landscape cutouts on one side
          // would push the loader off the geometric horizontal center.
          Positioned(
            left: 0,
            right: 0,
            bottom: (landscape ? 26.0 : 56.0) +
                MediaQuery.of(context).padding.bottom,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _dotCycle,
                    builder: (BuildContext context, _) {
                      final int n = (_dotCycle.value * 4).floor() % 4;
                      return Text(
                        'Loading${'.' * n}',
                        style: AppText.label(18).copyWith(
                          shadows: const <Shadow>[
                            Shadow(
                              color: Colors.black,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _NeonProgress(
                    width: size.width * 0.7,
                    value: _progress,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeonProgress extends StatelessWidget {
  const _NeonProgress({required this.width, required this.value});

  final double width;
  final double value;

  @override
  Widget build(BuildContext context) {
    const double height = 16.0;
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(height),
        border: Border.all(color: AppColors.panelBorder, width: 1.2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          width: (width - 6) * value.clamp(0.0, 1.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height),
            gradient: const LinearGradient(
              colors: <Color>[AppColors.accent, AppColors.accentGlow],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.6),
                blurRadius: 10,
                spreadRadius: -1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

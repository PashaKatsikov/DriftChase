import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../core/local_cache.dart';
import '../core/net_probe.dart';
import '../core/push_pipeline.dart';
import '../setup/app_config.dart';
import '../theme.dart';
import 'chrome_button.dart';
import 'content_frame.dart';

/// Push-permission prompt shown once before the WebView takes over
/// on the first entry into content mode. Accept triggers the OS
/// dialog; Skip arms a 3-day cooldown (per TZ). Either choice
/// forwards to the WebView.
///
/// Layout: the two buttons live horizontally in a Row and are
/// centered relative to the WHOLE screen — SafeArea is NOT applied
/// here, so a side camera cutout on landscape phones does not push
/// the pair off the geometric center.
class PushPromptGate extends StatelessWidget {
  const PushPromptGate({
    super.key,
    required this.cache,
    required this.pushes,
    required this.probe,
    required this.destination,
  });

  final LocalCache cache;
  final PushPipeline pushes;
  final NetProbe probe;
  final String destination;

  Future<void> _accept(BuildContext context) async {
    final bool ok = await pushes.requestPermission();
    if (!ok) {
      await cache.savePromptGate(_cooldownEndsAt());
    }
    if (context.mounted) _proceed(context);
  }

  Future<void> _skip(BuildContext context) async {
    await cache.savePromptGate(_cooldownEndsAt());
    if (context.mounted) _proceed(context);
  }

  int _cooldownEndsAt() =>
      (DateTime.now().millisecondsSinceEpoch ~/ 1000) +
      DriftEnv.pushPromptCooldownSec;

  void _proceed(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ContentFrame(
          url: destination,
          cache: cache,
          pushes: pushes,
          probe: probe,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.horizontalNotifications
        : AppAssets.verticalNotifications;

    // Both buttons are identical in width — Accept and Skip must look
    // like equal-weight choices so neither is visually de-emphasised.
    final double btnWidth = landscape
        ? (size.width * 0.25).clamp(160.0, 280.0)
        : (size.width * 0.36).clamp(140.0, 230.0);
    final double bottomInset = size.height * (landscape ? 0.09 : 0.10);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg,
              fit: BoxFit.cover, width: size.width, height: size.height),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0xB3050914)],
              ),
            ),
          ),
          // NOTE: no SafeArea — see class docstring above.
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  ChromeButton(
                    label: 'Accept',
                    compact: landscape,
                    width: btnWidth,
                    onTap: () => _accept(context),
                  ),
                  const SizedBox(width: 18),
                  ChromeButton(
                    label: 'Skip',
                    compact: landscape,
                    primary: false,
                    width: btnWidth,
                    onTap: () => _skip(context),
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

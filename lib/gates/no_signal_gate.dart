import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../theme.dart';
import 'chrome_button.dart';

/// Shown when the device has no internet. Fills the screen with the
/// project's orientation-aware no-wifi artwork and centers a Retry
/// pill horizontally over the WHOLE screen (not over a SafeArea
/// column) so a camera notch on either long edge does not visually
/// nudge the button off-center in landscape.
class NoSignalGate extends StatefulWidget {
  const NoSignalGate({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<NoSignalGate> createState() => _NoSignalGateState();
}

class _NoSignalGateState extends State<NoSignalGate> {
  bool _busy = false;

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.horizontalNoWifi
        : AppAssets.verticalNoWifi;

    // Widths per pitfall §18: capped so the button never spans the
    // full landscape width and never covers the artwork's illustration.
    final double buttonWidth = landscape
        ? (size.width * 0.34).clamp(200.0, 360.0)
        : (size.width * 0.72).clamp(220.0, 380.0);
    final double bottomInset = size.height * (landscape ? 0.10 : 0.08);

    return Scaffold(
      backgroundColor: AppColors.background,
      // NOTE: intentionally NOT wrapped in SafeArea. On landscape
      // devices with a side camera cutout the SafeArea's asymmetric
      // insets shift the button off the geometric horizontal center.
      // We center relative to the whole screen instead.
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
                colors: <Color>[Colors.transparent, Color(0xCC050914)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset,
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 38,
                      height: 38,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(AppColors.accentGlow),
                      ),
                    )
                  : ChromeButton(
                      label: 'Reconnect',
                      width: buttonWidth,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

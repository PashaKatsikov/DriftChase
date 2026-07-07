import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../game/game_assets.dart';
import '../services/game_prefs.dart';
import '../theme.dart';
import 'menu_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  static const double _minSeconds = 2.4;

  late final Ticker _ticker;
  double _elapsed = 0;
  double _progress = 0;
  bool _assetsReady = false;
  bool _launched = false;

  @override
  void initState() {
    super.initState();
    // Loading screen is allowed in both orientations.
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _ticker = createTicker(_onTick)..start();
    _preload();
  }

  Future<void> _preload() async {
    await GamePrefs.instance.init();
    await GameAssets.instance.load(AppAssets.preloadImages);
    if (mounted) _assetsReady = true;
  }

  void _onTick(Duration elapsed) {
    _elapsed = elapsed.inMicroseconds / 1e6;
    final ready = _assetsReady && _elapsed >= _minSeconds;
    // Hold the bar below full until everything is ready, then snap to 100%.
    final target = ready ? 1.0 : (_elapsed / _minSeconds * 0.9).clamp(0.0, 0.9);
    _progress += (target - _progress) * 0.08;
    if (ready && _progress > 0.995 && !_launched) {
      _progress = 1.0;
      _launched = true;
      _goToMenu();
    }
    if (mounted) setState(() {});
  }

  void _goToMenu() {
    _ticker.stop();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondary) => const MenuScreen(),
        transitionsBuilder: (context, anim, secondary, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final asset = orientation == Orientation.portrait
              ? AppAssets.verticalLoading
              : AppAssets.horizontalLoading;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(asset, fit: BoxFit.cover),
              // Slight darken at the bottom so the bar stays readable.
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xB3060A14)],
                  ),
                ),
              ),
              // Intentionally not using SafeArea here: on landscape phones
              // its asymmetric side insets (e.g. camera cutouts) pushed the
              // loader off-center. We only care about the bottom inset, so
              // that is applied manually while keeping true horizontal
              // centering relative to the whole screen.
              Positioned(
                left: 0,
                right: 0,
                bottom: (orientation == Orientation.portrait ? 56 : 26) +
                    MediaQuery.of(context).padding.bottom,
                child: Center(child: _buildLoader(context)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoader(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final barWidth = width * 0.7;
    final dots = '.' * (1 + (_elapsed * 2).floor() % 3);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Loading$dots',
          textAlign: TextAlign.center,
          style: AppText.label(18, color: AppColors.textPrimary).copyWith(
            shadows: const [
              Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _ProgressBar(width: barWidth, value: _progress),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.width, required this.value});

  final double width;
  final double value;

  @override
  Widget build(BuildContext context) {
    const height = 16.0;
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
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: const LinearGradient(
                colors: [AppColors.accent, AppColors.accentGlow],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.6),
                  blurRadius: 10,
                  spreadRadius: -1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

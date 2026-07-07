import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../services/game_prefs.dart';
import '../theme.dart';
import '../widgets/neon_button.dart';
import 'game_controller.dart';
import 'game_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _game;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _isNewBest = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
    _game = GameController(onCrash: _onCrash);
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 0.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _game.update(dt);
  }

  Future<void> _onCrash() async {
    final newBest = await GamePrefs.instance.submitRun(
      score: _game.score,
      distance: _game.distance,
      streak: _game.maxStreak,
    );
    if (mounted) setState(() => _isNewBest = newBest);
  }

  void _handleTap(TapUpDetails details, Size size) {
    if (_game.status == GameStatus.ready) {
      _game.start();
      return;
    }
    if (_game.status != GameStatus.running) return;
    final left = details.localPosition.dx < size.width / 2;
    _game.steer(left);
  }

  void _retry() {
    setState(() => _isNewBest = false);
    _game.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          _game.setSize(size);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _handleTap(d, size),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: GamePainter(_game)),
                ),
                _buildHud(),
                _buildHint(),
                _buildReadyOverlay(),
                _buildGameOverOverlay(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHud() {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _game,
        builder: (context, _) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _iconButton(Icons.home_rounded, () {
                      Navigator.of(context).maybePop();
                    }),
                    const Spacer(),
                    Column(
                      children: [
                        Text('SCORE',
                            style: AppText.label(11,
                                color: AppColors.textMuted)),
                        Text('${_game.score}',
                            style: AppText.title(38)
                                .copyWith(color: AppColors.textPrimary)),
                      ],
                    ),
                    const Spacer(),
                    _iconButton(Icons.emoji_events_rounded, null,
                        badge: '${GamePrefs.instance.bestScore}'),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _statChip(Icons.straighten_rounded, '${_game.distance} m'),
                    const SizedBox(width: 10),
                    _statChip(Icons.local_fire_department_rounded,
                        'x${_game.streak}',
                        color: _game.streak > 0
                            ? AppColors.gold
                            : AppColors.textMuted),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _iconButton(IconData icon, VoidCallback? onTap, {String? badge}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.panel.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.panelBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textPrimary, size: 20),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Text(badge,
                  style: AppText.label(14, color: AppColors.gold)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String text,
      {Color color = AppColors.textPrimary}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.panelBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(text, style: AppText.label(15, color: color)),
        ],
      ),
    );
  }

  Widget _buildHint() {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        if (_game.status != GameStatus.running || _game.showHint <= 0.01) {
          return const SizedBox.shrink();
        }
        return Opacity(
          opacity: _game.showHint,
          child: Row(
            children: [
              Expanded(child: _hintSide(Icons.arrow_back_rounded, 'LEFT')),
              Expanded(child: _hintSide(Icons.arrow_forward_rounded, 'RIGHT')),
            ],
          ),
        );
      },
    );
  }

  Widget _hintSide(IconData icon, String label) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 54, color: Colors.white.withValues(alpha: 0.85)),
          Text(label,
              style: AppText.label(16,
                  color: Colors.white.withValues(alpha: 0.85))),
        ],
      ),
    );
  }

  Widget _buildReadyOverlay() {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        if (_game.status != GameStatus.ready) return const SizedBox.shrink();
        return Container(
          color: Colors.black.withValues(alpha: 0.55),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('GET READY', style: AppText.title(40)),
              const SizedBox(height: 14),
              Text(
                'Tap the LEFT or RIGHT side\nto switch lanes and dodge.',
                textAlign: TextAlign.center,
                style: AppText.label(17, color: AppColors.textMuted),
              ),
              const SizedBox(height: 30),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.accent, width: 2),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text('TAP TO START',
                    style: AppText.label(18, color: AppColors.accentGlow)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGameOverOverlay() {
    return AnimatedBuilder(
      animation: _game,
      builder: (context, _) {
        if (_game.status != GameStatus.crashed) {
          return const SizedBox.shrink();
        }
        return Container(
          color: Colors.black.withValues(alpha: 0.72),
          alignment: Alignment.center,
          child: SingleChildScrollView(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 28),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.panelBorder, width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('CRASHED',
                      style: AppText.title(34, color: AppColors.danger)),
                  if (_isNewBest) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.gold),
                      ),
                      child: Text('NEW BEST!',
                          style: AppText.label(14, color: AppColors.gold)),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text('${_game.score}',
                      style: AppText.title(56, color: AppColors.textPrimary)),
                  Text('SCORE',
                      style:
                          AppText.label(12, color: AppColors.textMuted)),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _resultStat('BEST', '${GamePrefs.instance.bestScore}'),
                      _resultStat('DISTANCE', '${_game.distance} m'),
                      _resultStat('BEST STREAK', 'x${_game.maxStreak}'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  NeonButton(
                    label: 'RETRY',
                    icon: Icons.refresh_rounded,
                    onTap: _retry,
                  ),
                  const SizedBox(height: 12),
                  NeonButton(
                    label: 'MENU',
                    icon: Icons.home_rounded,
                    filled: false,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _resultStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: AppText.title(22)),
        const SizedBox(height: 2),
        Text(label, style: AppText.label(11, color: AppColors.textMuted)),
      ],
    );
  }
}

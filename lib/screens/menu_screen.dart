import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import '../game/game_screen.dart';
import '../services/game_prefs.dart';
import '../theme.dart';
import '../widgets/neon_button.dart';
import 'web_view_screen.dart';

const String kPrivacyUrl = 'https://driftchasse.com/privacy-policy.html';
const String kSupportUrl = 'https://driftchasse.com/support.html';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  @override
  void initState() {
    super.initState();
    _lockPortrait();
  }

  Future<void> _lockPortrait() async {
    await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  }

  Future<void> _openGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const GameScreen()),
    );
    if (mounted) {
      _lockPortrait();
      setState(() {}); // refresh best score after a run
    }
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebViewScreen(title: title, url: url)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = GamePrefs.instance.bestScore;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.bg3, fit: BoxFit.cover),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xE60A0F1E),
                  Color(0x990A0F1E),
                  Color(0xF2070B16),
                ],
                stops: [0.0, 0.4, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Image.asset(
                    AppAssets.gameName,
                    width: MediaQuery.of(context).size.width * 0.74,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 8),
                  _bestChip(best),
                  const Spacer(flex: 3),
                  NeonButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    onTap: _openGame,
                    width: 280,
                  ),
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: NeonButton(
                          label: 'PRIVACY',
                          icon: Icons.privacy_tip_rounded,
                          filled: false,
                          onTap: () =>
                              _openWeb('Privacy Policy', kPrivacyUrl),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: NeonButton(
                          label: 'SUPPORT',
                          icon: Icons.support_agent_rounded,
                          filled: false,
                          onTap: () => _openWeb('Support', kSupportUrl),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Time your drifts. Chase the night.',
                    style: AppText.label(13, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bestChip(int best) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.panelBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_rounded,
              color: AppColors.gold, size: 18),
          const SizedBox(width: 8),
          Text('BEST  $best', style: AppText.label(15, color: AppColors.gold)),
        ],
      ),
    );
  }
}

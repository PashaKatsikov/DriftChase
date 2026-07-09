import 'package:flutter/material.dart';

import '../theme.dart';

/// Chrome-styled action button used across the shell (gray) screens.
///
/// Visually different from the game's `NeonButton`:
///   * sharper, chamfered rectangle instead of a rounded pill
///   * bright chrome / cobalt gradient with a hard highlight strip
///   * animated pulse on the border to signal it's the primary action
class ChromeButton extends StatefulWidget {
  const ChromeButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.primary = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;
  final bool primary;

  @override
  State<ChromeButton> createState() => _ChromeButtonState();
}

class _ChromeButtonState extends State<ChromeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _down = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient = widget.primary
        ? <Color>[
            const Color(0xFFFFE566),  // bright yellow top
            const Color(0xFFFFBF00),  // amber mid
            const Color(0xFFB87800),  // deep gold bottom
          ]
        : <Color>[
            const Color(0xFF1A2340),
            const Color(0xFF0F1730),
            const Color(0xFF0A0F1E),
          ];
    final Color glow = widget.primary
        ? const Color(0xFFFFBF00)
        : Colors.black.withValues(alpha: 0.55);

    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (BuildContext context, Widget? child) {
            final double alpha = widget.primary
                ? 0.35 + 0.4 * _pulse.value
                : 0.55;
            return Container(
              width: widget.width,
              padding: EdgeInsets.symmetric(
                horizontal: 26,
                vertical: widget.compact ? 12 : 16,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: gradient,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: widget.primary
                      ? const Color(0xFFFFE566).withValues(alpha: alpha)
                      : AppColors.panelBorder,
                  width: 1.8,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: glow.withValues(alpha: widget.primary ? 0.45 : 0.25),
                    blurRadius: 22,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: child,
            );
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.label.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.primary
                      ? const Color(0xFF1A0F00)
                      : Colors.white,
                  fontSize: widget.compact ? 15 : 17,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                  height: 1.0,
                  shadows: widget.primary
                      ? null
                      : const <Shadow>[
                          Shadow(
                            color: Color(0xCC000000),
                            offset: Offset(0, 2),
                            blurRadius: 4,
                          ),
                        ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../theme.dart';
import 'game_assets.dart';
import 'game_controller.dart';

class GamePainter extends CustomPainter {
  GamePainter(this.game) : super(repaint: game);

  final GameController game;
  final GameAssets assets = GameAssets.instance;

  @override
  void paint(Canvas canvas, Size size) {
    game.setSize(size);
    canvas.clipRect(Offset.zero & size);

    _paintBackground(canvas, size);
    _paintRoad(canvas, size);
    _paintRails(canvas, size);
    _paintSkids(canvas);
    _paintGates(canvas, size);
    _paintObstacles(canvas);
    _paintCar(canvas);
    _paintVignette(canvas, size);
  }

  // --- Background --------------------------------------------------------
  void _paintBackground(Canvas canvas, Size size) {
    final prev = assets.maybe(game.prevBgAsset);
    final cur = assets.maybe(game.bgAsset);
    if (prev != null) {
      _drawScrollingBg(canvas, size, prev, game.bgScroll, 1.0);
    }
    if (cur != null) {
      _drawScrollingBg(canvas, size, cur, game.bgScroll, game.bgFade);
    }
    // Mood overlay to deepen the night look and help the road stand out.
    final overlay = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xCC060A14), Color(0x66060A14), Color(0xCC050810)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, overlay);
  }

  void _drawScrollingBg(
      Canvas canvas, Size size, ui.Image img, double offset, double opacity) {
    if (opacity <= 0) return;
    final scale = size.width / img.width;
    final tileH = img.height * scale;
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));

    final n0 = (offset / tileH).floor();
    final src =
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    for (int i = -1; (n0 + i) * tileH - offset < size.height; i++) {
      final idx = n0 + i;
      final top = idx * tileH - offset;
      if (idx.isEven) {
        canvas.drawImageRect(
            img, src, Rect.fromLTWH(0, top, size.width, tileH), paint);
      } else {
        canvas.save();
        canvas.translate(0, top + tileH);
        canvas.scale(1, -1);
        canvas.drawImageRect(
            img, src, Rect.fromLTWH(0, 0, size.width, tileH), paint);
        canvas.restore();
      }
    }
  }

  // --- Road --------------------------------------------------------------
  void _paintRoad(Canvas canvas, Size size) {
    final roadRect = Rect.fromLTRB(game.roadLeft, 0, game.roadRight, size.height);

    // Soft shadow beneath the road edges.
    canvas.drawRect(
      roadRect.inflate(6),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    final asphalt = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFF15171D), Color(0xFF23262F), Color(0xFF15171D)],
        stops: [0.0, 0.5, 1.0],
      ).createShader(roadRect);
    canvas.drawRect(roadRect, asphalt);

    // Lane dashes.
    final period = size.height * 0.09;
    final dashLen = period * 0.55;
    final phase = game.scroll % period;
    final dashPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    for (int i = 1; i < GameController.laneCount; i++) {
      final x = game.roadLeft + game.laneWidth * i;
      for (double y = -period + phase; y < size.height; y += period) {
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(x, y + dashLen / 2),
              width: 6,
              height: dashLen),
          const Radius.circular(3),
        );
        canvas.drawRRect(r, dashPaint);
      }
    }

    // Edge lines.
    final edge = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.7)
      ..strokeWidth = 4;
    canvas.drawLine(Offset(game.roadLeft + 3, 0),
        Offset(game.roadLeft + 3, size.height), edge);
    canvas.drawLine(Offset(game.roadRight - 3, 0),
        Offset(game.roadRight - 3, size.height), edge);
  }

  void _paintRails(Canvas canvas, Size size) {
    final img = assets.maybe(AppAssets.barrier);
    if (img == null) return;
    final railW = game.laneWidth * 0.32;
    // The barrier texture has bold diagonal caution stripes. Tiling it at its
    // natural (tall & narrow) aspect ratio makes that diagonal pattern repeat
    // very often on screen, which reads as a "barber pole" illusion: the
    // rails appear to whip past far faster than the road markings and
    // obstacles even though every element scrolls by the exact same pixel
    // distance each frame (`game.scroll`). Stretching each tile to a
    // screen-relative minimum height keeps the scroll speed identical while
    // reducing how often the stripes repeat, so the rails visually match the
    // pace of everything else.
    final tileH = math.max(
      railW * (img.height / img.width),
      size.height * 0.32,
    );
    final src =
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.low;
    // Same phase pattern as the lane dashes: as `game.scroll` grows, `phase`
    // grows too, so the starting tile drifts downward (increasing `top`),
    // matching the direction every other scrolling element moves in.
    final phase = game.scroll % tileH;
    for (double top = -tileH + phase; top < size.height; top += tileH) {
      for (final cx in [game.roadLeft, game.roadRight]) {
        canvas.drawImageRect(
          img,
          src,
          Rect.fromLTWH(cx - railW / 2, top, railW, tileH),
          paint,
        );
      }
    }
  }

  // --- Skid marks --------------------------------------------------------
  void _paintSkids(Canvas canvas) {
    for (final s in game.skids) {
      final life = (1 - s.age / 1.7).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = Colors.black.withValues(alpha: 0.30 * life);
      canvas.drawCircle(
          Offset(s.x, s.y), game.carWidth * 0.085, paint);
    }
  }

  // --- Gates -------------------------------------------------------------
  void _paintGates(Canvas canvas, Size size) {
    final img = assets.maybe(AppAssets.finish);
    if (img == null) return;
    final w = game.roadWidth * 1.08;
    final h = w * (img.height / img.width);
    for (final g in game.gates) {
      _drawImage(canvas, img, size.width / 2, g.y, w, h);
    }
  }

  // --- Obstacles ---------------------------------------------------------
  void _paintObstacles(Canvas canvas) {
    for (final o in game.obstacles) {
      final img = assets.maybe(o.spec.asset);
      if (img == null) continue;
      final cx = game.laneCenter(o.lane);
      // Ground shadow.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, o.y + o.height * 0.30),
          width: o.width * 0.82,
          height: o.height * 0.20,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      _drawImage(canvas, img, cx, o.y, o.width, o.height);
    }
  }

  // --- Player car --------------------------------------------------------
  void _paintCar(Canvas canvas) {
    final img = assets.maybe(AppAssets.car);
    if (img == null) return;
    final w = game.carWidth;
    final h = game.carHeight;
    final cx = game.carX;
    final cy = game.carY;

    // Shadow follows the tilt slightly.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + h * 0.34),
        width: w * 0.9,
        height: h * 0.22,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Headlight glow.
    final glow = Paint()
      ..color = AppColors.accentGlow.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(game.tilt * 0.7);
    canvas.drawCircle(Offset(-w * 0.22, -h * 0.52), w * 0.28, glow);
    canvas.drawCircle(Offset(w * 0.22, -h * 0.52), w * 0.28, glow);
    canvas.restore();

    _drawImage(canvas, img, cx, cy, w, h, rot: game.tilt * 0.7);
  }

  // --- Vignette ----------------------------------------------------------
  void _paintVignette(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.9,
        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
        stops: const [0.65, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  // --- Helpers -----------------------------------------------------------
  void _drawImage(Canvas canvas, ui.Image img, double cx, double cy, double w,
      double h,
      {double rot = 0, double opacity = 1}) {
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(cx, cy);
    if (rot != 0) canvas.rotate(rot);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../app_assets.dart';
import 'game_assets.dart';

enum GameStatus { ready, running, crashed }

/// Static description of a spawnable obstacle sprite.
class ObstacleSpec {
  final String asset;
  final double widthFrac; // fraction of a lane width
  final double weight; // relative spawn chance
  const ObstacleSpec(this.asset, this.widthFrac, this.weight);
}

const List<ObstacleSpec> _obstacleSpecs = [
  ObstacleSpec(AppAssets.obstacleCone, 0.52, 1.4),
  ObstacleSpec(AppAssets.obstacleBarrel, 0.52, 1.2),
  ObstacleSpec(AppAssets.obstacleBlockOrange, 0.82, 1.0),
  ObstacleSpec(AppAssets.obstacleBlockRed, 0.82, 1.0),
  ObstacleSpec(AppAssets.obstacleBarrierLow, 0.9, 1.1),
  ObstacleSpec(AppAssets.police, 0.64, 0.7),
];

class Obstacle {
  final ObstacleSpec spec;
  final int lane;
  final double width;
  final double height;
  double y; // vertical center in pixels
  bool passed = false;

  Obstacle({
    required this.spec,
    required this.lane,
    required this.width,
    required this.height,
    required this.y,
  });
}

class SkidMark {
  double x;
  double y;
  double age = 0;
  SkidMark(this.x, this.y);
}

class FinishGate {
  double y;
  bool passed = false;
  FinishGate(this.y);
}

/// Owns all mutable gameplay state and advances the simulation each frame.
class GameController extends ChangeNotifier {
  GameController({this.onCrash});

  final VoidCallback? onCrash;
  final math.Random _rng = math.Random();

  // Layout ----------------------------------------------------------------
  static const int laneCount = 3;
  static const double _roadWidthFrac = 0.9;

  Size _size = Size.zero;
  Size get size => _size;

  double get roadWidth => _size.width * _roadWidthFrac;
  double get roadLeft => (_size.width - roadWidth) / 2;
  double get roadRight => roadLeft + roadWidth;
  double get laneWidth => roadWidth / laneCount;
  double laneCenter(int lane) => roadLeft + laneWidth * (lane + 0.5);
  double get carY => _size.height * 0.80;

  double get carWidth => laneWidth * 0.58;
  double get carHeight {
    final img = GameAssets.instance.maybe(AppAssets.car);
    final aspect = img == null ? 2.0 : img.height / img.width;
    return carWidth * aspect;
  }

  // State -----------------------------------------------------------------
  GameStatus status = GameStatus.ready;

  double carX = 0;
  int targetLane = 1;
  double _tilt = 0;
  double get tilt => _tilt;

  double scroll = 0; // total pixels scrolled (for road markings / bg)
  double get bgScroll => scroll * 0.35;

  double _distanceMeters = 0;
  double _scorePoints = 0;
  int streak = 0;
  int maxStreak = 0;
  int level = 0;

  int get distance => _distanceMeters.floor();
  int get score => _scorePoints.floor();

  final List<Obstacle> obstacles = [];
  final List<SkidMark> skids = [];
  final List<FinishGate> gates = [];

  double _spawnTimer = 1.2;
  double _nextFinishAt = 320;

  // Background crossfade
  int bgIndex = 0;
  int prevBgIndex = 0;
  double bgFade = 1.0;

  static const List<String> _bgAssets = [
    AppAssets.bg1,
    AppAssets.bg2,
    AppAssets.bg3,
  ];
  String get bgAsset => _bgAssets[bgIndex % _bgAssets.length];
  String get prevBgAsset => _bgAssets[prevBgIndex % _bgAssets.length];

  double _skidEmit = 0;
  double showHint = 1.0; // opacity of the tap hint at start

  // -----------------------------------------------------------------------
  void setSize(Size size) {
    if (size == _size || size.isEmpty) return;
    final firstTime = _size.isEmpty;
    _size = size;
    if (firstTime) {
      carX = laneCenter(targetLane);
    }
  }

  void reset() {
    status = GameStatus.ready;
    targetLane = 1;
    carX = _size.isEmpty ? 0 : laneCenter(targetLane);
    _tilt = 0;
    scroll = 0;
    _distanceMeters = 0;
    _scorePoints = 0;
    streak = 0;
    maxStreak = 0;
    level = 0;
    obstacles.clear();
    skids.clear();
    gates.clear();
    _spawnTimer = 1.2;
    _nextFinishAt = 320;
    bgIndex = 0;
    prevBgIndex = 0;
    bgFade = 1.0;
    showHint = 1.0;
    notifyListeners();
  }

  void start() {
    if (_size.isEmpty) return;
    reset();
    status = GameStatus.running;
    notifyListeners();
  }

  void steer(bool left) {
    if (status != GameStatus.running) return;
    final next = left ? targetLane - 1 : targetLane + 1;
    targetLane = next.clamp(0, laneCount - 1);
  }

  double get _speed {
    final h = _size.height;
    final ramp = math.min(0.45, _distanceMeters / 620 * 0.45);
    final lvlBoost = math.min(0.12, level * 0.02);
    return h * (0.5 + ramp + lvlBoost);
  }

  void update(double rawDt) {
    if (status != GameStatus.running || _size.isEmpty) return;
    final dt = rawDt.clamp(0.0, 0.05);
    final speed = _speed;

    scroll += speed * dt;
    final metersDelta = (speed * dt) / _size.height * 8.0;
    _distanceMeters += metersDelta;
    _scorePoints += metersDelta;

    if (showHint > 0) {
      showHint = (showHint - dt * 0.5).clamp(0.0, 1.0);
    }

    // Car horizontal easing (drift).
    final target = laneCenter(targetLane);
    final follow = (dt * 11).clamp(0.0, 1.0);
    carX += (target - carX) * follow;
    _tilt = ((target - carX) / laneWidth).clamp(-1.0, 1.0) * 0.30;

    // Skid marks while drifting.
    final drifting = (target - carX).abs() > laneWidth * 0.05;
    _skidEmit -= dt;
    if (drifting && _skidEmit <= 0) {
      _skidEmit = 0.018;
      final rear = carY + carHeight * 0.30;
      skids.add(SkidMark(carX - carWidth * 0.30, rear));
      skids.add(SkidMark(carX + carWidth * 0.30, rear));
    }
    for (final s in skids) {
      s.y += speed * dt;
      s.age += dt;
    }
    skids.removeWhere((s) => s.age > 1.7 || s.y > _size.height + 40);

    // Background crossfade.
    if (bgFade < 1.0) {
      bgFade = (bgFade + dt * 1.2).clamp(0.0, 1.0);
    }

    _updateSpawns(dt, speed);
    _updateObstacles(dt, speed);
    _updateGates(dt, speed);

    notifyListeners();
  }

  void _updateSpawns(double dt, double speed) {
    _spawnTimer -= dt;
    if (_spawnTimer > 0) return;

    final spacingFrac = math.max(0.44, 0.64 - level * 0.02);
    _spawnTimer += spacingFrac * _size.height / speed;
    _spawnRow();
  }

  void _spawnRow() {
    // Never block every lane: leave at least one gap.
    final early = _distanceMeters < 90;
    int blocked = 1;
    if (!early && _rng.nextDouble() < 0.42) blocked = 2;

    final lanes = List<int>.generate(laneCount, (i) => i)..shuffle(_rng);
    final chosen = lanes.take(blocked).toList();

    for (final lane in chosen) {
      final spec = _pickSpec();
      final img = GameAssets.instance.image(spec.asset);
      final w = laneWidth * spec.widthFrac;
      final h = w * (img.height / img.width);
      obstacles.add(Obstacle(
        spec: spec,
        lane: lane,
        width: w,
        height: h,
        y: -h,
      ));
    }
  }

  ObstacleSpec _pickSpec() {
    final total = _obstacleSpecs.fold<double>(0, (s, e) => s + e.weight);
    var r = _rng.nextDouble() * total;
    for (final spec in _obstacleSpecs) {
      r -= spec.weight;
      if (r <= 0) return spec;
    }
    return _obstacleSpecs.first;
  }

  void _updateObstacles(double dt, double speed) {
    final carRect = Rect.fromCenter(
      center: Offset(carX, carY),
      width: carWidth * 0.72,
      height: carHeight * 0.80,
    );

    for (final o in obstacles) {
      o.y += speed * dt;

      final hit = Rect.fromCenter(
        center: Offset(laneCenter(o.lane), o.y),
        width: o.width * 0.74,
        height: o.height * 0.66,
      );
      if (hit.overlaps(carRect)) {
        _crash();
        return;
      }
      if (!o.passed && o.y > carY) {
        o.passed = true;
        streak += 1;
        maxStreak = math.max(maxStreak, streak);
        _scorePoints += 10 + streak;
        if (streak % 10 == 0) _scorePoints += 50; // perfect-series bonus
      }
    }
    obstacles.removeWhere((o) => o.y - o.height > _size.height);
  }

  void _updateGates(double dt, double speed) {
    if (_distanceMeters >= _nextFinishAt) {
      _nextFinishAt += 320;
      gates.add(FinishGate(-_size.height * 0.12));
    }
    for (final g in gates) {
      g.y += speed * dt;
      if (!g.passed && g.y > carY) {
        g.passed = true;
        level += 1;
        _scorePoints += 100;
        prevBgIndex = bgIndex;
        bgIndex = (bgIndex + 1) % _bgAssets.length;
        bgFade = 0.0;
      }
    }
    gates.removeWhere((g) => g.y > _size.height + 120);
  }

  void _crash() {
    if (status == GameStatus.crashed) return;
    status = GameStatus.crashed;
    streak = 0;
    notifyListeners();
    onCrash?.call();
  }
}

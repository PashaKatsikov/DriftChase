import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistence for the player's best results.
class GamePrefs {
  GamePrefs._();
  static final GamePrefs instance = GamePrefs._();

  static const _kBestScore = 'best_score';
  static const _kBestDistance = 'best_distance';
  static const _kBestStreak = 'best_streak';
  static const _kRuns = 'total_runs';

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  int get bestScore => _prefs?.getInt(_kBestScore) ?? 0;
  int get bestDistance => _prefs?.getInt(_kBestDistance) ?? 0;
  int get bestStreak => _prefs?.getInt(_kBestStreak) ?? 0;
  int get totalRuns => _prefs?.getInt(_kRuns) ?? 0;

  /// Returns true when a new personal best score was achieved.
  Future<bool> submitRun({
    required int score,
    required int distance,
    required int streak,
  }) async {
    await init();
    final prefs = _prefs!;
    await prefs.setInt(_kRuns, totalRuns + 1);

    var newBest = false;
    if (score > bestScore) {
      await prefs.setInt(_kBestScore, score);
      newBest = true;
    }
    if (distance > bestDistance) {
      await prefs.setInt(_kBestDistance, distance);
    }
    if (streak > bestStreak) {
      await prefs.setInt(_kBestStreak, streak);
    }
    return newBest;
  }
}

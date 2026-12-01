/// Utility class for formatting similarity search scores across document results.
class ScoreNormalizer {
  ScoreNormalizer._();

  /// Converts a raw similarity [score] (0.0 .. 1.0) into a percentage value (0.0 .. 100.0).
  ///
  /// Multiplies [score] by 100 and clamps between 0.0 and 100.0.
  /// Does NOT artificially force the top document to 100%.
  static double? toPercentage(double? score) {
    if (score == null) return null;
    if (score.isNaN || score.isInfinite) return null;
    final val = score * 100;
    return val.clamp(0.0, 100.0);
  }

  /// Normalizes a raw similarity [score] into an integer percentage (0..100).
  static int? normalizeToPercentage(
    double? score, [
    Iterable<double?>? allScores,
  ]) {
    if (score == null) return null;
    final pct = toPercentage(score);
    return pct?.round().clamp(0, 100);
  }

  /// Calculates the proportional share percentage of [score] among the sum of all scores.
  /// `percentage = (score / sum(allScores)) * 100`
  static int? normalizeToSharePercentage(
    double? score,
    Iterable<double?> allScores,
  ) {
    if (score == null) return null;

    final validScores = allScores
        .whereType<double>()
        .where((s) => s > 0 && !s.isNaN && !s.isInfinite)
        .toList();

    if (validScores.isEmpty) return normalizeToPercentage(score);

    final totalScore = validScores.reduce((a, b) => a + b);
    if (totalScore <= 0) return normalizeToPercentage(score);

    final shareRatio = score / totalScore;
    return (shareRatio * 100).round().clamp(0, 100);
  }

  /// Formats the score into a clean, accurate user-facing status tag (e.g. "80.7% match", "94% match").
  ///
  /// If the percentage has a decimal fraction (e.g. 80.748% -> 80.7%), it formats with 1 decimal place.
  /// If the percentage is an exact integer (e.g. 94.0%), it formats cleanly as "94% match".
  static String formatMatchTag(
    double? score, [
    Iterable<double?>? allScores,
  ]) {
    if (score == null) return 'Match';
    final pct = toPercentage(score);
    if (pct == null) return 'Match';

    // Round to 1 decimal place
    final rounded1Dec = (pct * 10).round() / 10;
    if (rounded1Dec % 1 == 0) {
      return '${rounded1Dec.toInt()}% match';
    } else {
      return '${rounded1Dec.toStringAsFixed(1)}% match';
    }
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/search/utils/score_normalizer.dart';

void main() {
  group('ScoreNormalizer Tests', () {
    test('returns null when score is null', () {
      expect(ScoreNormalizer.normalizeToPercentage(null), isNull);
      expect(ScoreNormalizer.formatMatchTag(null), equals('Match'));
    });

    test('accurately converts score to percentage without forcing top document to 100%', () {
      expect(ScoreNormalizer.normalizeToPercentage(0.85), equals(85));
      expect(ScoreNormalizer.formatMatchTag(0.85), equals('85% match'));

      expect(ScoreNormalizer.normalizeToPercentage(0.807486296), equals(81));
      expect(
        ScoreNormalizer.formatMatchTag(0.807486296),
        equals('80.7% match'),
      );

      expect(ScoreNormalizer.normalizeToPercentage(0.790495753), equals(79));
      expect(
        ScoreNormalizer.formatMatchTag(0.790495753),
        equals('79% match'),
      );
    });

    test('differentiates distinct scores and formats with proper precision', () {
      final scores = [0.891263306, 0.838949621, 0.805174708];

      expect(ScoreNormalizer.formatMatchTag(scores[0]), equals('89.1% match'));
      expect(ScoreNormalizer.formatMatchTag(scores[1]), equals('83.9% match'));
      expect(ScoreNormalizer.formatMatchTag(scores[2]), equals('80.5% match'));
    });

    test('formats clean exact percentages without unnecessary decimal zero', () {
      expect(ScoreNormalizer.formatMatchTag(0.94), equals('94% match'));
      expect(ScoreNormalizer.formatMatchTag(0.89), equals('89% match'));
      expect(ScoreNormalizer.formatMatchTag(0.70), equals('70% match'));
      expect(ScoreNormalizer.formatMatchTag(1.0), equals('100% match'));
    });

    test('clamps percentage between 0 and 100', () {
      expect(ScoreNormalizer.normalizeToPercentage(0.001), equals(0));
      expect(ScoreNormalizer.normalizeToPercentage(1.5), equals(100));
    });

    test('calculates share percentage across all scores correctly', () {
      final scores = [0.5, 0.3, 0.2];
      expect(ScoreNormalizer.normalizeToSharePercentage(scores[0], scores), equals(50));
      expect(ScoreNormalizer.normalizeToSharePercentage(scores[1], scores), equals(30));
      expect(ScoreNormalizer.normalizeToSharePercentage(scores[2], scores), equals(20));
    });
  });
}

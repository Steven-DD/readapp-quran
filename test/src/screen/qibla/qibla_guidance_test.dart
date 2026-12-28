import "package:al_furkan/src/screen/qibla/qibla_guidance.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("calculateQiblaAngle", () {
    test("returns -1 at Kaaba coordinates", () {
      expect(calculateQiblaAngle(kaabaLatDegrees, kaabaLonDegrees), -1.0);
    });

    test("matches standard geodetic bearings for major Chinese cities", () {
      // Beijing: ~278.89°
      expect(calculateQiblaAngle(39.9042, 116.4074), closeTo(278.89, 0.2));
      // Xi'an: ~277.49°
      expect(calculateQiblaAngle(34.3416, 108.9398), closeTo(277.49, 0.2));
      // Urumqi: ~256.18°
      expect(calculateQiblaAngle(43.8256, 87.6168), closeTo(256.18, 0.2));
    });
  });

  group("estimateMagneticDeclination", () {
    test("stays within realistic WMM2025 ranges", () {
      final d = DateTime.utc(2026, 6, 1);
      expect(estimateMagneticDeclination(39.9042, 116.4074, date: d), inInclusiveRange(-10.0, -5.0));
      expect(estimateMagneticDeclination(34.3416, 108.9398, date: d), inInclusiveRange(-7.0, -2.0));
      expect(estimateMagneticDeclination(43.8256, 87.6168, date: d), inInclusiveRange(0.0, 5.0));
      expect(estimateMagneticDeclination(21.4225, 39.8262, date: d), inInclusiveRange(2.0, 6.0));
    });
  });

  group("resolveQiblaGuidance", () {
    test("handles 359 -> 1 degree wrap-around via shortest signed turn", () {
      final g = resolveQiblaGuidance(headingDegrees: 359, qiblaDegrees: 1);
      expect(g.signedDifference, closeTo(2.0, 0.01));
      expect(g.absoluteDifference, closeTo(2.0, 0.01));
      expect(g.isAligned, isTrue);
      expect(g.turn, QiblaTurn.right);
    });

    test("computes left turn when bearing is slightly counter-clockwise", () {
      final g = resolveQiblaGuidance(headingDegrees: 290, qiblaDegrees: 278);
      expect(g.signedDifference, closeTo(-12.0, 0.01));
      expect(g.turn, QiblaTurn.left);
    });
  });
}

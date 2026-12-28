import "dart:math" as math;
import "package:adhan_dart/adhan_dart.dart";

const double kaabaLatDegrees = 21.422487;
const double kaabaLonDegrees = 39.826206;

/// Estimates geomagnetic declination (degrees, positive east) using a 4th-degree
/// spherical harmonic World Magnetic Model (WMM2025, epoch 2025.0).
/// Accurate to roughly ±0.5°–1.0° at mid-latitudes with zero native dependencies.
double estimateMagneticDeclination(
  double latitudeDeg,
  double longitudeDeg, {
  DateTime? date,
}) {
  final d = date ?? DateTime.now().toUtc();
  final year = d.year + (d.month - 1) / 12.0 + (d.day - 1) / 365.25;
  final dt = (year - 2025.0).clamp(-5.0, 10.0);

  // WMM2025 Gauss coefficients (n <= 4, in nT) and secular variation (nT/yr).
  const g0 = <List<double>>[
    [0.0],
    [-29351.8, -1410.8],
    [-2556.6, 2951.1, 1649.3],
    [1361.0, -2404.1, 1243.8, 453.6],
    [895.0, 799.5, 55.7, -281.1, 12.1],
  ];
  const h0 = <List<double>>[
    [0.0],
    [0.0, 4545.4],
    [0.0, -3133.6, -815.1],
    [0.0, -56.6, 237.5, -549.5],
    [0.0, 278.6, -133.9, 212.0, -375.6],
  ];
  const dg = <List<double>>[
    [0.0],
    [12.0, 9.7],
    [-11.6, -5.2, -8.0],
    [-1.3, -4.2, 0.4, -15.6],
    [-1.6, -2.4, -6.0, 5.6, -7.0],
  ];
  const dh = <List<double>>[
    [0.0],
    [0.0, -21.5],
    [0.0, -27.7, -12.1],
    [0.0, 4.0, -0.3, -4.1],
    [0.0, -0.6, 2.2, 3.0, -4.4],
  ];

  const int nMax = 4;
  final double phi = latitudeDeg * math.pi / 180.0;
  final double lam = longitudeDeg * math.pi / 180.0;
  final double sinPhi = math.sin(phi);
  final double cosPhi = math.cos(phi).abs() < 1e-6 ? 1e-6 : math.cos(phi);

  // Schmidt semi-normalized associated Legendre functions P[n][m] and dP/dtheta (colatitude).
  final p = List.generate(nMax + 1, (_) => List<double>.filled(nMax + 1, 0.0));
  final dp = List.generate(nMax + 1, (_) => List<double>.filled(nMax + 1, 0.0));
  p[0][0] = 1.0;

  for (int n = 1; n <= nMax; n++) {
    for (int m = 0; m <= n; m++) {
      if (n == m) {
        p[n][m] = cosPhi * p[n - 1][m - 1];
        dp[n][m] = sinPhi * p[n - 1][m - 1] + cosPhi * dp[n - 1][m - 1];
      } else if (n == 1 && m == 0) {
        p[n][m] = sinPhi * p[n - 1][m];
        dp[n][m] = -cosPhi * p[n - 1][m] + sinPhi * dp[n - 1][m];
      } else {
        final double k =
            ((n - 1) * (n - 1) - m * m) / ((2 * n - 1) * (2 * n - 3));
        p[n][m] = sinPhi * p[n - 1][m] - k * p[n - 2][m];
        dp[n][m] = -cosPhi * p[n - 1][m] + sinPhi * dp[n - 1][m] - k * dp[n - 2][m];
      }
    }
  }

  // Apply Schmidt normalization.
  final snorm =
      List.generate(nMax + 1, (_) => List<double>.filled(nMax + 1, 0.0));
  snorm[0][0] = 1.0;
  for (int n = 1; n <= nMax; n++) {
    snorm[n][0] = snorm[n - 1][0] * (2 * n - 1) / n;
    for (int m = 1; m <= n; m++) {
      final double num = (n - m + 1) * (m == 1 ? 2.0 : 1.0);
      final double den = (n + m).toDouble();
      snorm[n][m] = snorm[n][m - 1] * math.sqrt(num / den);
    }
  }

  double bx = 0.0; // north (X)
  double by = 0.0; // east (Y)

  for (int n = 1; n <= nMax; n++) {
    for (int m = 0; m <= n; m++) {
      final double gnm = g0[n][m] + dt * dg[n][m];
      final double hnm = h0[n][m] + dt * dh[n][m];
      final double cm = math.cos(m * lam);
      final double sm = math.sin(m * lam);
      final double s = snorm[n][m];
      bx += (gnm * cm + hnm * sm) * s * dp[n][m];
      by += m * (gnm * sm - hnm * cm) * s * p[n][m] / cosPhi;
    }
  }

  return math.atan2(by, bx) * 180.0 / math.pi;
}

enum QiblaAlignment { aligned, close, adjusting }

enum QiblaTurn { left, right, none }

class QiblaGuidance {
  final double heading;
  final double bearing;
  final double signedDifference;
  final double absoluteDifference;
  final QiblaAlignment alignment;
  final QiblaTurn turn;
  final double progress;

  const QiblaGuidance({
    required this.heading,
    required this.bearing,
    required this.signedDifference,
    required this.absoluteDifference,
    required this.alignment,
    required this.turn,
    required this.progress,
  });

  bool get isAligned => alignment == QiblaAlignment.aligned;
  bool get isClose => alignment != QiblaAlignment.adjusting;
}

double normalizeDegrees(double value) {
  return (value % 360 + 360) % 360;
}

double shortestSignedAngleDifference(double fromDegrees, double toDegrees) {
  final normalized = normalizeDegrees(toDegrees - fromDegrees);
  return normalized > 180 ? normalized - 360 : normalized;
}

double smoothHeading({
  required double nextDegrees,
  double? previousDegrees,
  double factor = 0.18,
  double jitterThreshold = 0.6,
}) {
  final normalizedNext = normalizeDegrees(nextDegrees);
  if (previousDegrees == null) return normalizedNext;

  final delta = shortestSignedAngleDifference(previousDegrees, normalizedNext);
  if (delta.abs() <= jitterThreshold) return previousDegrees;

  return normalizeDegrees(previousDegrees + (delta * factor));
}

double calculateQiblaAngle(double userLat, double userLon) {
  if (userLat == kaabaLatDegrees && userLon == kaabaLonDegrees) {
    return -1.0;
  }

  final bearing = Qibla.qibla(Coordinates(userLat, userLon));
  return normalizeDegrees(bearing);
}

QiblaGuidance resolveQiblaGuidance({
  required double headingDegrees,
  required double qiblaDegrees,
}) {
  final heading = normalizeDegrees(headingDegrees);
  final bearing = normalizeDegrees(qiblaDegrees);
  final signedDifference = shortestSignedAngleDifference(heading, bearing);
  final absoluteDifference = signedDifference.abs();

  final QiblaAlignment alignment;
  if (absoluteDifference <= 4) {
    alignment = QiblaAlignment.aligned;
  } else if (absoluteDifference <= 12) {
    alignment = QiblaAlignment.close;
  } else {
    alignment = QiblaAlignment.adjusting;
  }

  final turn = absoluteDifference <= 1
      ? QiblaTurn.none
      : signedDifference > 0
      ? QiblaTurn.right
      : QiblaTurn.left;

  final progress = (1 - (absoluteDifference / 90)).clamp(0.0, 1.0);

  return QiblaGuidance(
    heading: heading,
    bearing: bearing,
    signedDifference: signedDifference,
    absoluteDifference: absoluteDifference,
    alignment: alignment,
    turn: turn,
    progress: progress,
  );
}

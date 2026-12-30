import 'package:al_furkan/src/theme/app_motion.dart';
import 'package:al_furkan/src/widget/components/rolling_number_text.dart';
import 'package:al_furkan/src/widget/components/solar_arc_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppMotion accessibility tokens', () {
    testWidgets('returns normal duration when disableAnimations is false',
        (tester) async {
      late Duration resolved;
      late bool reduced;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.reduceMotion(context);
              resolved = AppMotion.duration(context, AppMotion.spatialDefault);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, isFalse);
      expect(resolved, equals(AppMotion.spatialDefault));
    });

    testWidgets('returns Duration.zero when disableAnimations is true',
        (tester) async {
      late Duration resolved;
      late bool reduced;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.reduceMotion(context);
              resolved = AppMotion.duration(context, AppMotion.spatialDefault);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, isTrue);
      expect(resolved, equals(Duration.zero));
    });
  });

  group('SolarArcWidget & RollingNumberText', () {
    testWidgets('SolarArcWidget renders ring270 and horizon180 cleanly',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: SolarArcWidget(
                    progress: 0.65,
                    trackColor: Colors.black12,
                    activeColor: Color(0xFF244636),
                    style: SolarArcStyle.ring270,
                    animate: true,
                    centerChild: Text('15:48'),
                  ),
                ),
                SizedBox(
                  width: 260,
                  height: 140,
                  child: SolarArcWidget(
                    progress: 0.5,
                    trackColor: Colors.black12,
                    activeColor: Color(0xFFE9C17B),
                    style: SolarArcStyle.horizon180,
                    showNodes: true,
                    animate: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('15:48'), findsOneWidget);
    });

    testWidgets('RollingNumberText transitions digits with and without motion',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RollingNumberText(
              text: '18 / 33',
              style: TextStyle(fontSize: 20),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RollingNumberText(
              text: '19 / 33',
              style: TextStyle(fontSize: 20),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('19 / 33'), findsOneWidget);

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: RollingNumberText(
                text: '20 / 33',
                style: TextStyle(fontSize: 20),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('20 / 33'), findsOneWidget);
    });
  });
}

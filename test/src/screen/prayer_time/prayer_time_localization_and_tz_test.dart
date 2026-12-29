import "package:adhan_dart/adhan_dart.dart";
import "package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_extensions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final originalZhEnabled = UiL10n.zhEnabled;

  tearDown(() {
    UiL10n.zhEnabled = originalZhEnabled;
  });

  group("Prayer time calculation settings localization", () {
    test("all CalculationMethodEnum values have Chinese translations", () {
      for (final method in CalculationMethodEnum.values) {
        final key = method.fullName;
        expect(
          UiL10n.zh.containsKey(key),
          isTrue,
          reason: "Missing UiL10n.zh entry for CalculationMethodEnum.${method.name}: '$key'",
        );
        final localized = UiL10n.zh[key]!;
        expect(localized.trim(), isNotEmpty);
        expect(localized, isNot(equals(key)));
      }
    });

    test("madhab labels and notification lead-time template are localized", () {
      expect(UiL10n.zh["المذهب الشافعي"], equals("沙斐仪学派"));
      expect(UiL10n.zh["المذهب الحنفي"], equals("哈乃斐学派"));
      expect(UiL10n.zh["قبل {mins} د"], equals("提前 {mins} 分钟"));

      UiL10n.zhEnabled = true;
      expect(
        UiL10n.fmtStatic("قبل {mins} د", {"mins": 10}),
        equals("提前 10 分钟"),
      );
    });
  });

  group("PrayerTimes UTC to local timezone conversion", () {
    test("raw adhan_dart times are UTC and extension getters return local", () {
      final prayerTimes = PrayerTimes(
        date: DateTime(2026, 3, 15),
        coordinates: const Coordinates(34.265, 108.954),
        calculationParameters: CalculationMethodParameters.muslimWorldLeague(),
        precision: true,
      );

      expect(prayerTimes.fajr.isUtc, isTrue);
      expect(prayerTimes.sunrise.isUtc, isTrue);
      expect(prayerTimes.dhuhr.isUtc, isTrue);
      expect(prayerTimes.asr.isUtc, isTrue);
      expect(prayerTimes.maghrib.isUtc, isTrue);
      expect(prayerTimes.isha.isUtc, isTrue);

      final pairs = <String, (DateTime, DateTime)>{
        "fajr": (prayerTimes.fajrLocal, prayerTimes.fajr),
        "sunrise": (prayerTimes.sunriseLocal, prayerTimes.sunrise),
        "dhuhr": (prayerTimes.dhuhrLocal, prayerTimes.dhuhr),
        "asr": (prayerTimes.asrLocal, prayerTimes.asr),
        "maghrib": (prayerTimes.maghribLocal, prayerTimes.maghrib),
        "isha": (prayerTimes.ishaLocal, prayerTimes.isha),
      };

      for (final entry in pairs.entries) {
        final (localVal, rawUtc) = entry.value;
        expect(localVal.isUtc, isFalse, reason: "${entry.key}Local should be local");
        expect(
          localVal.isAtSameMomentAs(rawUtc.toLocal()),
          isTrue,
          reason: "${entry.key}Local should match raw UTC instant",
        );
      }

      final suhoorEnd = prayerTimes.fajrLocal.subtract(const Duration(minutes: 1));
      expect(suhoorEnd.isUtc, isFalse);
      expect(
        suhoorEnd.isAtSameMomentAs(
          prayerTimes.fajr.subtract(const Duration(minutes: 1)).toLocal(),
        ),
        isTrue,
      );

      expect(prayerTimes.tahajjud.isUtc, isFalse);
      expect(
        prayerTimes.tahajjud.isAtSameMomentAs(
          SunnahTimes(prayerTimes).lastThirdOfTheNight.toLocal(),
        ),
        isTrue,
      );
    });
  });
}

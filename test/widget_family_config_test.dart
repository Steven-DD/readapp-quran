import "dart:io";

import "package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart";
import "package:al_furkan/src/utils/hijri_date.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce_flutter/hive_flutter.dart";

void main() {
  late Directory tempDir;
  late Box userBox;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp("readapp_widget_cfg_test_");
    Hive.init(tempDir.path);
    userBox = await Hive.openBox("user_widget_cfg_test");
  });

  tearDownAll(() async {
    await userBox.close();
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() async {
    await userBox.clear();
  });

  group("WidgetFamilyConfig independent persistence", () {
    test("falls back to legacy global widget_* keys when family keys absent", () async {
      await userBox.put("widget_theme", WidgetDesignTokens.obsidianGoldThemeId);
      await userBox.put("widget_visual_style", WidgetVisualStyle.materialYou.id);
      await userBox.put("widget_translucent", true);
      await userBox.put("widget_phase_glow", false);
      await userBox.put("widget_study_mode", "both");
      await userBox.put("widget_font_family", "AmiriQuran-Regular");
      await userBox.put("widget_font_size", 1.3);

      final loaded = WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.ayah);
      expect(loaded.themeId, WidgetDesignTokens.obsidianGoldThemeId);
      expect(loaded.styleId, WidgetVisualStyle.materialYou.id);
      expect(loaded.translucent, isTrue);
      expect(loaded.phaseGlow, isFalse);
      expect(loaded.studyMode, "both");
      expect(loaded.fontFamily, "AmiriQuran-Regular");
      expect(loaded.fontSizeMultiplier, closeTo(1.3, 0.001));
    });

    test("stores prayer, ayah, and zekr configurations independently", () async {
      const prayer = WidgetFamilyConfig(
        themeId: WidgetDesignTokens.warmPaperThemeId,
        styleId: "ios_editorial",
        translucent: false,
        phaseGlow: true,
      );
      const ayah = WidgetFamilyConfig(
        themeId: WidgetDesignTokens.obsidianGoldThemeId,
        styleId: "classic_mushaf",
        translucent: true,
        phaseGlow: false,
        studyMode: "tafsir",
        fontFamily: "AmiriQuran-Regular",
        fontSizeMultiplier: 1.4,
      );
      const zekr = WidgetFamilyConfig(
        themeId: WidgetDesignTokens.autoSystemThemeId,
        styleId: "material_you",
        translucent: true,
        phaseGlow: true,
        fontSizeMultiplier: 0.9,
      );

      await prayer.saveToBox(userBox, WidgetFamily.prayer);
      await ayah.saveToBox(userBox, WidgetFamily.ayah);
      await zekr.saveToBox(userBox, WidgetFamily.zekr);

      final loadedPrayer =
          WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.prayer);
      final loadedAyah =
          WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.ayah);
      final loadedZekr =
          WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.zekr);

      expect(loadedPrayer.themeId, WidgetDesignTokens.warmPaperThemeId);
      expect(loadedPrayer.styleId, "ios_editorial");
      expect(loadedPrayer.translucent, isFalse);

      expect(loadedAyah.themeId, WidgetDesignTokens.obsidianGoldThemeId);
      expect(loadedAyah.styleId, "classic_mushaf");
      expect(loadedAyah.studyMode, "tafsir");
      expect(loadedAyah.fontFamily, "AmiriQuran-Regular");
      expect(loadedAyah.fontSizeMultiplier, closeTo(1.4, 0.001));

      expect(loadedZekr.themeId, WidgetDesignTokens.autoSystemThemeId);
      expect(loadedZekr.styleId, "material_you");
      expect(loadedZekr.fontSizeMultiplier, closeTo(0.9, 0.001));

      // Mutating prayer must not affect ayah or zekr
      await loadedPrayer
          .copyWith(themeId: "emerald_breeze", translucent: true)
          .saveToBox(userBox, WidgetFamily.prayer);
      expect(
        WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.ayah).themeId,
        WidgetDesignTokens.obsidianGoldThemeId,
      );
      expect(
        WidgetFamilyConfig.loadFromBox(userBox, WidgetFamily.zekr).themeId,
        WidgetDesignTokens.autoSystemThemeId,
      );
    });
  });

  group("hijriDate localization", () {
    testWidgets("formats Chinese Hijri date when zhEnabled is true", (tester) async {
      final prev = UiL10n.zhEnabled;
      UiL10n.zhEnabled = true;
      addTearDown(() => UiL10n.zhEnabled = prev);

      late String result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = hijriDate(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(result, matches(RegExp(r"^伊历 \d+ 年 \d+ 月 \d+ 日$")));
    });
  });
}

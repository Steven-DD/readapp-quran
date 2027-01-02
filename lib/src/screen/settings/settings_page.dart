import "package:al_furkan/src/core/hifz/hifz_cubit.dart";
import "package:al_furkan/src/core/night_mode/night_reading_cubit.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flex_color_picker/flex_color_picker.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:gap/gap.dart";
import "package:hive_ce_flutter/hive_flutter.dart";

/// Unified「经书与外观设置」screen merging app appearance, reading aids,
/// and all Mushaf typography/layout/paper preferences in Stitch editorial style.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const List<Color> _highlightColors = <Color>[
    Color(0xFFFFC857),
    Color(0xFF25A18E),
    Color(0xFF3D5AFE),
    Color(0xFFAA5CEB),
    Color(0xFFFF7A59),
    Color(0xFFEF476F),
    Color(0xFF00B4D8),
    Color(0xFF5C7C47),
  ];

  static const List<(QuranTheme, Color, Color)> _paperPresets =
      <(QuranTheme, Color, Color)>[
    (QuranTheme.paperWhite, Colors.white, Color(0xFF151515)),
    (QuranTheme.cream, Color(0xFFFFF8E7), Color(0xFF2F2417)),
    (QuranTheme.sepia, Color(0xFFF4ECD8), Color(0xFF3E2723)),
    (QuranTheme.sand, Color(0xFFF3E7D3), Color(0xFF2E241B)),
    (QuranTheme.charcoal, Color(0xFF212529), Colors.white),
    (QuranTheme.oled, Colors.black, Colors.white),
    (QuranTheme.nightBlue, Color(0xFF0F172A), Colors.white),
    (QuranTheme.graphite, Color(0xFF121417), Colors.white),
    (QuranTheme.midnightPurple, Color(0xFF140B2D), Colors.white),
  ];

  bool _autoScrollEnabled = true;

  @override
  void initState() {
    super.initState();
    if (Hive.isBoxOpen("user")) {
      _autoScrollEnabled = Hive.box("user").get(
            "wahy_auto_scroll_enabled",
            defaultValue: true,
          ) ==
          true;
    }
  }

  String _paperLabel(QuranTheme theme, bool zh) {
    switch (theme) {
      case QuranTheme.paperWhite:
        return zh ? "纸白" : "ورقي أبيض";
      case QuranTheme.cream:
        return zh ? "米黄" : "كريمي";
      case QuranTheme.sepia:
        return zh ? "暖棕" : "سيبيا";
      case QuranTheme.sand:
        return zh ? "沙色" : "رملي";
      case QuranTheme.charcoal:
        return zh ? "炭黑" : "فحمي";
      case QuranTheme.oled:
        return zh ? "纯黑 OLED" : "OLED";
      case QuranTheme.nightBlue:
        return zh ? "深夜蓝" : "أزرق ليلي";
      case QuranTheme.graphite:
        return zh ? "石墨灰" : "جرافيت";
      case QuranTheme.midnightPurple:
        return zh ? "暗紫" : "ليلي بنفسجي";
      case QuranTheme.custom:
        return zh ? "自定义" : "مخصص";
    }
  }

  bool _isDarkPaper(QuranTheme theme) {
    switch (theme) {
      case QuranTheme.oled:
      case QuranTheme.charcoal:
      case QuranTheme.nightBlue:
      case QuranTheme.graphite:
      case QuranTheme.midnightPurple:
      case QuranTheme.custom:
        return true;
      case QuranTheme.sepia:
      case QuranTheme.cream:
      case QuranTheme.paperWhite:
      case QuranTheme.sand:
        return false;
    }
  }

  String _layoutLabel(MushafLayoutMode mode, bool zh) {
    switch (mode) {
      case MushafLayoutMode.singlePage:
        return zh ? "单页" : "صفحة واحدة";
      case MushafLayoutMode.doublePage:
        return zh ? "双页" : "صفحتان";
      case MushafLayoutMode.continuousScroll:
        return zh ? "连续滚动" : "سكرول متواصل";
    }
  }

  IconData _layoutIcon(MushafLayoutMode mode) {
    switch (mode) {
      case MushafLayoutMode.singlePage:
        return Icons.crop_portrait_rounded;
      case MushafLayoutMode.doublePage:
        return Icons.menu_book_rounded;
      case MushafLayoutMode.continuousScroll:
        return Icons.view_day_outlined;
    }
  }

  String _fontLabel(QuranFontFamily font, bool zh) {
    switch (font) {
      case QuranFontFamily.qpcHafs:
        return "QPC Hafs";
      case QuranFontFamily.kfgqpcUthmanicHafs:
        return zh ? "KFGQPC 奥斯曼体" : "KFGQPC عثماني";
      case QuranFontFamily.uthmanTahaNaskh:
        return zh ? "奥斯曼·塔哈体" : "عثمان طه نسخ";
      case QuranFontFamily.alQuranNeo:
        return "Al Quran Neo";
      case QuranFontFamily.indopakNastaleeq:
        return zh ? "印巴波斯体" : "إندوباك نستعليق";
      case QuranFontFamily.meQuranVolt:
        return "Me Quran Volt";
    }
  }

  Future<void> _confirmReset(BuildContext context, bool zh) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          zh ? "恢复默认设置" : "إعادة الضبط الافتراضي",
          style: TextStyle(
            fontFamily: "NotoSans",
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
        content: Text(
          zh
              ? "确定将纸色、字号、字体、排版及高亮颜色恢复为默认值吗？"
              : "هل تريد إعادة إعدادات المصحف إلى القيم الافتراضية؟",
          style: TextStyle(
            fontFamily: "NotoSans",
            height: 1.5,
            color: textSub,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              zh ? "取消" : "إلغاء",
              style: TextStyle(fontFamily: "NotoSans", color: textSub),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              zh ? "恢复默认" : "إعادة الضبط",
              style: const TextStyle(
                fontFamily: "NotoSans",
                color: Color(0xFFDC2626),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<QuranSettingsCubit>().resetToDefaults();
    }
  }

  Future<void> _openColorPickerSheet({
    required BuildContext context,
    required String title,
    required Color initialColor,
    required ValueChanged<Color> onConfirm,
    required bool zh,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    Color selected = initialColor;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      barrierColor: Colors.black54,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: BoxDecoration(
            color: card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSub.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const Gap(14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          onConfirm(selected);
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          zh ? "确定" : "تطبيق",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(8),
                  ColorPicker(
                    color: selected,
                    onColorChanged: (c) => setSheetState(() => selected = c),
                    enableOpacity: false,
                    borderRadius: 14,
                    padding: EdgeInsets.zero,
                    showColorCode: true,
                    pickersEnabled: const {
                      ColorPickerType.both: false,
                      ColorPickerType.primary: true,
                      ColorPickerType.accent: true,
                      ColorPickerType.bw: false,
                      ColorPickerType.custom: false,
                      ColorPickerType.wheel: true,
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _editorialCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _sectionLabel(String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: textSub,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final zh = UiL10n.zhEnabled;

    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, themeState) {
        return BlocBuilder<QuranSettingsCubit, QuranSettingsState>(
          builder: (context, qState) {
            final paperOptions = _paperPresets
                .where((entry) => _isDarkPaper(entry.$1) == isDark)
                .toList();

            return Scaffold(
              backgroundColor: bg,
              appBar: AppBar(
                backgroundColor: bg,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                centerTitle: true,
                leading: IconButton(
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: textMain,
                    size: 20,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: Text(
                  zh ? "经书与外观设置" : "المظهر والمصحف",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: textMain,
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: zh ? "恢复默认" : "إعادة الضبط",
                    onPressed: () => _confirmReset(context, zh),
                    icon: Icon(
                      Icons.restart_alt_rounded,
                      color: textSub,
                      size: 22,
                    ),
                  ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  children: [
                    // Live Ayah Preview Card
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: qState.backgroundColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border, width: 0.8),
                      ),
                      child: Column(
                        children: [
                          Text(
                            zh ? "开端章 · 第 6 节" : "سورة الفاتحة • آية ٦",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: qState.textColor.withValues(alpha: 0.55),
                            ),
                          ),
                          const Gap(12),
                          Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: "ٱهْدِنَا "),
                                TextSpan(
                                  text: "ٱلصِّرَٰطَ",
                                  style: TextStyle(
                                    backgroundColor: qState.highlightColor
                                        .withValues(alpha: 0.30),
                                  ),
                                ),
                                const TextSpan(text: " ٱلْمُسْتَقِيمَ"),
                              ],
                            ),
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: qState.fontFamily.flutterFontFamily,
                              fontFamilyFallback: const [
                                "KFGQPC-Uthmanic-HAFS-Regular",
                                "Amiri-Regular",
                              ],
                              fontSize: qState.fontSize.clamp(18.0, 42.0),
                              color: qState.textColor,
                              height: 1.85,
                            ),
                          ),
                        ],
                      ),
                    ),

                    _sectionLabel(zh ? "外观主题与纸色" : "المظهر والخلفية"),
                    _editorialCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // App Theme Mode segmented bar
                          Container(
                            height: 44,
                            padding: const EdgeInsets.all(3.5),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                _themeSegment(
                                  icon: Icons.light_mode_outlined,
                                  label: zh ? "浅色" : "فاتح",
                                  selected:
                                      themeState.themeMode == ThemeMode.light,
                                  isDark: isDark,
                                  primary: primary,
                                  textSub: textSub,
                                  onTap: () => context
                                      .read<ThemeCubit>()
                                      .setTheme(ThemeMode.light),
                                ),
                                _themeSegment(
                                  icon: Icons.dark_mode_outlined,
                                  label: zh ? "深色" : "داكن",
                                  selected:
                                      themeState.themeMode == ThemeMode.dark,
                                  isDark: isDark,
                                  primary: primary,
                                  textSub: textSub,
                                  onTap: () => context
                                      .read<ThemeCubit>()
                                      .setTheme(ThemeMode.dark),
                                ),
                                _themeSegment(
                                  icon: Icons.brightness_auto_outlined,
                                  label: zh ? "跟随系统" : "تلقائي",
                                  selected:
                                      themeState.themeMode == ThemeMode.system,
                                  isDark: isDark,
                                  primary: primary,
                                  textSub: textSub,
                                  onTap: () => context
                                      .read<ThemeCubit>()
                                      .setTheme(ThemeMode.system),
                                ),
                              ],
                            ),
                          ),
                          const Gap(14),
                          Text(
                            zh ? "经书纸色" : "لون خلفية المصحف",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const Gap(10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                for (final entry in paperOptions)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: _paperSwatch(
                                      label: _paperLabel(entry.$1, zh),
                                      bgColor: entry.$2,
                                      fgColor: entry.$3,
                                      selected: qState.theme == entry.$1,
                                      primary: primary,
                                      border: border,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        context
                                            .read<QuranSettingsCubit>()
                                            .updateTheme(entry.$1);
                                      },
                                    ),
                                  ),
                                for (int i = 0;
                                    i < qState.customBackgroundColors.length;
                                    i++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Builder(
                                      builder: (context) {
                                        final c =
                                            qState.customBackgroundColors[i];
                                        final fg = c.computeLuminance() > 0.5
                                            ? Colors.black87
                                            : Colors.white;
                                        final selected =
                                            qState.theme == QuranTheme.custom &&
                                                qState.customBackgroundColor
                                                        .toARGB32() ==
                                                    c.toARGB32();
                                        return _paperSwatch(
                                          label: zh
                                              ? "自定义 ${i + 1}"
                                              : "مخصص ${i + 1}",
                                          bgColor: c,
                                          fgColor: fg,
                                          selected: selected,
                                          primary: primary,
                                          border: border,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            context
                                                .read<QuranSettingsCubit>()
                                                .applyCustomBackground(c, fg);
                                          },
                                          onDelete: () => context
                                              .read<QuranSettingsCubit>()
                                              .removeCustomBackgroundColor(i),
                                        );
                                      },
                                    ),
                                  ),
                                _addPaperSwatch(
                                  label: zh ? "自定义" : "إضافة",
                                  primary: primary,
                                  border: border,
                                  textSub: textSub,
                                  onTap: () => _openColorPickerSheet(
                                    context: context,
                                    title: zh ? "选择自定义纸色" : "اختر لون الخلفية",
                                    initialColor: isDark
                                        ? const Color(0xFF1A1A1A)
                                        : const Color(0xFFFFF8E7),
                                    zh: zh,
                                    onConfirm: (color) {
                                      final cubit =
                                          context.read<QuranSettingsCubit>();
                                      final fg = color.computeLuminance() > 0.5
                                          ? Colors.black87
                                          : Colors.white;
                                      cubit.addCustomBackgroundColor(color);
                                      cubit.applyCustomBackground(color, fg);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    _sectionLabel(zh ? "字号与高亮" : "الحجم والتظليل"),
                    _editorialCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                zh ? "经文字号" : "حجم الخط",
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: textMain,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: primary.withValues(
                                    alpha: isDark ? 0.18 : 0.10,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  "${qState.fontSize.round()} pt",
                                  style: TextStyle(
                                    fontFamily: "NotoSans",
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Gap(6),
                          Row(
                            children: [
                              _stepperIcon(
                                icon: Icons.remove_rounded,
                                border: border,
                                color: textMain,
                                onTap: () => context
                                    .read<QuranSettingsCubit>()
                                    .updateFontSize(
                                      (qState.fontSize - 1).clamp(18.0, 52.0),
                                    ),
                              ),
                              Expanded(
                                child: Slider(
                                  value: qState.fontSize.clamp(18.0, 52.0),
                                  min: 18,
                                  max: 52,
                                  divisions: 34,
                                  activeColor: primary,
                                  onChanged: (v) => context
                                      .read<QuranSettingsCubit>()
                                      .updateFontSize(v),
                                ),
                              ),
                              _stepperIcon(
                                icon: Icons.add_rounded,
                                border: border,
                                color: textMain,
                                onTap: () => context
                                    .read<QuranSettingsCubit>()
                                    .updateFontSize(
                                      (qState.fontSize + 1).clamp(18.0, 52.0),
                                    ),
                              ),
                            ],
                          ),
                          Divider(height: 20, thickness: 0.7, color: border),
                          Text(
                            zh ? "诵读高亮颜色" : "لون التظليل",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const Gap(12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final c in _highlightColors)
                                _highlightDot(
                                  color: c,
                                  selected: qState.highlightColor.toARGB32() ==
                                      c.toARGB32(),
                                  ringColor: primary,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    context
                                        .read<QuranSettingsCubit>()
                                        .updateHighlightColor(c);
                                  },
                                ),
                              InkWell(
                                onTap: () => _openColorPickerSheet(
                                  context: context,
                                  title: zh ? "选择高亮颜色" : "اختر لون التظليل",
                                  initialColor: qState.highlightColor,
                                  zh: zh,
                                  onConfirm: (c) => context
                                      .read<QuranSettingsCubit>()
                                      .updateHighlightColor(c),
                                ),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: SweepGradient(
                                      colors: [
                                        Colors.red,
                                        Colors.yellow,
                                        Colors.green,
                                        Colors.cyan,
                                        Colors.blue,
                                        Colors.purple,
                                        Colors.red,
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.colorize_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    _sectionLabel(zh ? "排版与字体" : "التخطيط والخط"),
                    _editorialCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            zh ? "翻页方式" : "طريقة العرض",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const Gap(10),
                          Row(
                            children: [
                              for (int i = 0;
                                  i < MushafLayoutMode.values.length;
                                  i++) ...[
                                if (i > 0) const Gap(8),
                                Expanded(
                                  child: _layoutOption(
                                    icon:
                                        _layoutIcon(MushafLayoutMode.values[i]),
                                    label: _layoutLabel(
                                      MushafLayoutMode.values[i],
                                      zh,
                                    ),
                                    selected: qState.layoutMode ==
                                        MushafLayoutMode.values[i],
                                    isDark: isDark,
                                    primary: primary,
                                    border: border,
                                    textSub: textSub,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      context
                                          .read<QuranSettingsCubit>()
                                          .updateLayoutMode(
                                            MushafLayoutMode.values[i],
                                          );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Divider(height: 22, thickness: 0.7, color: border),
                          Text(
                            zh ? "经文字体（逐节模式）" : "خط القرآن",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          const Gap(10),
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.05,
                            children: [
                              for (final font in QuranFontFamily.values)
                                _fontTile(
                                  font: font,
                                  label: _fontLabel(font, zh),
                                  selected: qState.fontFamily == font,
                                  isDark: isDark,
                                  primary: primary,
                                  border: border,
                                  textMain: textMain,
                                  textSub: textSub,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    context
                                        .read<QuranSettingsCubit>()
                                        .updateFontFamily(font);
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    _sectionLabel(zh ? "经书显示元素" : "عناصر الصفحة"),
                    _editorialCard(
                      child: Column(
                        children: [
                          _switchRow(
                            icon: Icons.tag_rounded,
                            title: zh ? "显示节号" : "أرقام الآيات",
                            subtitle: zh ? "在经文末尾显示节号标记" : "إظهار أرقام الآيات",
                            value: qState.showVerseNumbers,
                            primary: primary,
                            textMain: textMain,
                            textSub: textSub,
                            onChanged: (v) => context
                                .read<QuranSettingsCubit>()
                                .toggleVerseNumbers(v),
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.7,
                            indent: 52,
                            endIndent: 16,
                            color: border,
                          ),
                          _switchRow(
                            icon: Icons.title_rounded,
                            title: zh ? "显示章节标题装饰" : "زخرفة السورة",
                            subtitle: zh ? "在章首显示传统装饰框标题" : "إظهار عنوان السورة",
                            value: qState.showSurahHeader,
                            primary: primary,
                            textMain: textMain,
                            textSub: textSub,
                            onChanged: (v) => context
                                .read<QuranSettingsCubit>()
                                .toggleSurahHeader(v),
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.7,
                            indent: 52,
                            endIndent: 16,
                            color: border,
                          ),
                          _switchRow(
                            icon: Icons.view_headline_rounded,
                            title: zh ? "显示页眉卷页信息" : "معلومات الصفحة",
                            subtitle:
                                zh ? "展示章名、卷次与当前页码" : "السورة والجزء والصفحة",
                            value: qState.showPageInfo,
                            primary: primary,
                            textMain: textMain,
                            textSub: textSub,
                            onChanged: (v) => context
                                .read<QuranSettingsCubit>()
                                .togglePageInfo(v),
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.7,
                            indent: 52,
                            endIndent: 16,
                            color: border,
                          ),
                          _switchRow(
                            icon: Icons.short_text_rounded,
                            title: zh ? "显示太斯米" : "البسملة",
                            subtitle: zh ? "在各章开头显示奉主之名" : "إظهار البسملة",
                            value: qState.showBasmala,
                            primary: primary,
                            textMain: textMain,
                            textSub: textSub,
                            onChanged: (v) => context
                                .read<QuranSettingsCubit>()
                                .toggleBasmala(v),
                          ),
                        ],
                      ),
                    ),

                    _sectionLabel(zh ? "阅读辅助与护眼" : "أوضاع القراءة"),
                    _editorialCard(
                      child: Column(
                        children: [
                          _switchRow(
                            icon: Icons.auto_mode_rounded,
                            title: zh ? "诵读自动滚动" : "التمرير التلقائي",
                            subtitle: zh
                                ? "播放诵读时自动跟随当前经文"
                                : "متابعة الآية الحالية أثناء التلاوة",
                            value: _autoScrollEnabled,
                            primary: primary,
                            textMain: textMain,
                            textSub: textSub,
                            onChanged: (v) {
                              setState(() => _autoScrollEnabled = v);
                              if (Hive.isBoxOpen("user")) {
                                Hive.box("user")
                                    .put("wahy_auto_scroll_enabled", v);
                              }
                            },
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.7,
                            indent: 52,
                            endIndent: 16,
                            color: border,
                          ),
                          BlocBuilder<NightReadingCubit, NightReadingState>(
                            builder: (context, nightState) {
                              return Column(
                                children: [
                                  _switchRow(
                                    icon: Icons.bedtime_outlined,
                                    title: zh ? "夜间护眼滤镜" : "القراءة الليلية",
                                    subtitle: zh
                                        ? "叠加暖琥珀色调，夜间更柔和"
                                        : "ألوان دافئة لحماية العين",
                                    value: nightState.isActive,
                                    primary: primary,
                                    textMain: textMain,
                                    textSub: textSub,
                                    onChanged: (_) => context
                                        .read<NightReadingCubit>()
                                        .toggle(),
                                  ),
                                  if (nightState.isActive)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        14,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.04)
                                              : Colors.black
                                                  .withValues(alpha: 0.03),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          children: [
                                            _inlineSlider(
                                              label: zh ? "暖色调" : "الدفء",
                                              valueText:
                                                  "${(nightState.warmth * 100).round()}%",
                                              value: nightState.warmth,
                                              primary: primary,
                                              textMain: textMain,
                                              textSub: textSub,
                                              onChanged: (v) => context
                                                  .read<NightReadingCubit>()
                                                  .setWarmth(v),
                                            ),
                                            _inlineSlider(
                                              label: zh ? "暗度调节" : "تقليل الإضاءة",
                                              valueText:
                                                  "${(nightState.dimLevel * 100).round()}%",
                                              value: nightState.dimLevel,
                                              primary: primary,
                                              textMain: textMain,
                                              textSub: textSub,
                                              onChanged: (v) => context
                                                  .read<NightReadingCubit>()
                                                  .setDimLevel(v),
                                            ),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    zh
                                                        ? "日落自动开启"
                                                        : "تفعيل تلقائي عند الغروب",
                                                    style: TextStyle(
                                                      fontFamily: "NotoSans",
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: textMain,
                                                    ),
                                                  ),
                                                ),
                                                Switch.adaptive(
                                                  value:
                                                      nightState.autoAtSunset,
                                                  activeThumbColor: primary,
                                                  onChanged: (v) => context
                                                      .read<NightReadingCubit>()
                                                      .setAutoAtSunset(v),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.7,
                            indent: 52,
                            endIndent: 16,
                            color: border,
                          ),
                          BlocBuilder<HifzCubit, HifzState>(
                            builder: (context, hifzState) {
                              return Column(
                                children: [
                                  _switchRow(
                                    icon: Icons.visibility_off_outlined,
                                    title: zh ? "背诵遮罩模式" : "وضع الحفظ",
                                    subtitle: zh
                                        ? "模糊或隐藏经文辅助背诵自测"
                                        : "إخفاء تدريجي للآيات واختبار الحفظ",
                                    value: hifzState.isActive,
                                    primary: primary,
                                    textMain: textMain,
                                    textSub: textSub,
                                    onChanged: (_) =>
                                        context.read<HifzCubit>().toggleHifz(),
                                  ),
                                  if (hifzState.isActive)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        14,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.04)
                                              : Colors.black
                                                  .withValues(alpha: 0.03),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              zh ? "遮罩程度" : "مستوى الإخفاء",
                                              style: TextStyle(
                                                fontFamily: "NotoSans",
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: textSub,
                                              ),
                                            ),
                                            const Gap(8),
                                            Row(
                                              children: [
                                                for (final level
                                                    in HifzHideLevel.values)
                                                  Expanded(
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 3,
                                                      ),
                                                      child: _hifzChip(
                                                        label: switch (level) {
                                                          HifzHideLevel
                                                                .visible =>
                                                            zh ? "显示" : "مرئي",
                                                          HifzHideLevel
                                                                .blurred =>
                                                            zh ? "模糊" : "ضبابي",
                                                          HifzHideLevel
                                                                .hidden =>
                                                            zh ? "隐藏" : "مخفي",
                                                        },
                                                        selected: hifzState
                                                                .hideLevel ==
                                                            level,
                                                        primary: primary,
                                                        border: border,
                                                        textSub: textSub,
                                                        onTap: () => context
                                                            .read<HifzCubit>()
                                                            .setHideLevel(
                                                              level,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const Gap(6),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    zh
                                                        ? "点击经文显示（测试模式）"
                                                        : "اضغط على الآية لإظهارها",
                                                    style: TextStyle(
                                                      fontFamily: "NotoSans",
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: textMain,
                                                    ),
                                                  ),
                                                ),
                                                Switch.adaptive(
                                                  value: hifzState.isTestMode,
                                                  activeThumbColor: primary,
                                                  onChanged: (_) => context
                                                      .read<HifzCubit>()
                                                      .toggleTestMode(),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _themeSegment({
    required IconData icon,
    required String label,
    required bool selected,
    required bool isDark,
    required Color primary,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    final bg = selected
        ? (isDark ? AppColors.darkCard : AppColors.lightCard)
        : Colors.transparent;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: selected
                ? Border.all(
                    color: primary.withValues(alpha: 0.25),
                    width: 0.8,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? primary : textSub),
              const Gap(5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? primary : textSub,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paperSwatch({
    required String label,
    required Color bgColor,
    required Color fgColor,
    required bool selected,
    required Color primary,
    required Color border,
    required VoidCallback onTap,
    VoidCallback? onDelete,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 82,
        height: 68,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primary : border,
            width: selected ? 2 : 0.9,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (onDelete != null)
                  GestureDetector(
                    onTap: onDelete,
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: fgColor.withValues(alpha: 0.6),
                    ),
                  )
                else
                  const SizedBox(width: 14),
                if (selected)
                  Icon(Icons.check_circle_rounded, size: 15, color: primary)
                else
                  const SizedBox(width: 15),
              ],
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addPaperSwatch({
    required String label,
    required Color primary,
    required Color border,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 82,
        height: 68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 0.9),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_rounded, size: 20, color: primary),
            const Gap(2),
            Text(
              label,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperIcon({
    required IconData icon,
    required Color border,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: border, width: 0.8),
        ),
        child: Icon(icon, size: 17, color: color),
      ),
    );
  }

  Widget _highlightDot({
    required Color color,
    required bool selected,
    required Color ringColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? ringColor : Colors.transparent,
            width: selected ? 2.5 : 0,
          ),
        ),
        child: selected
            ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
            : null,
      ),
    );
  }

  Widget _layoutOption({
    required IconData icon,
    required String label,
    required bool selected,
    required bool isDark,
    required Color primary,
    required Color border,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: isDark ? 0.18 : 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primary : border,
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: selected ? primary : textSub),
            const Gap(6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? primary : textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fontTile({
    required QuranFontFamily font,
    required String label,
    required bool selected,
    required bool isDark,
    required Color primary,
    required Color border,
    required Color textMain,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: isDark ? 0.18 : 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primary : border,
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "بِسْمِ اللَّهِ",
              maxLines: 1,
              style: TextStyle(
                fontFamily: font.flutterFontFamily,
                fontFamilyFallback: const [
                  "KFGQPC-Uthmanic-HAFS-Regular",
                  "Amiri-Regular",
                ],
                fontSize: 17,
                height: 1.4,
                color: selected ? primary : textMain,
              ),
            ),
            const Gap(2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? primary : textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Color primary,
    required Color textMain,
    required Color textSub,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Icon(icon, size: 20, color: primary),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12,
                    color: textSub,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _inlineSlider({
    required String label,
    required String valueText,
    required double value,
    required Color primary,
    required Color textMain,
    required Color textSub,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: textMain,
              ),
            ),
            const Spacer(),
            Text(
              valueText,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSub,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(0.0, 1.0),
          activeColor: primary,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _hifzChip({
    required String label,
    required bool selected,
    required Color primary,
    required Color border,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? primary : border,
            width: selected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : textSub,
          ),
        ),
      ),
    );
  }
}

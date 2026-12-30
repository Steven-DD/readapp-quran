import 'package:al_furkan/src/core/constants/app_fonts.dart';
import 'package:al_furkan/src/core/services/ayah_of_the_day_service.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_ayah_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_prayer_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/responsive_zekr_widget_design.dart';
import 'package:al_furkan/src/screen/settings/widgets/widget_design_tokens.dart';
import 'package:al_furkan/src/theme/app_motion.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:qcf_quran/qcf_quran.dart';

enum _StudioWidgetKind {
  prayer(WidgetFamily.prayer),
  ayah(WidgetFamily.ayah),
  zekr(WidgetFamily.zekr);

  const _StudioWidgetKind(this.family);
  final WidgetFamily family;
}

class HomeWidgetStudioScreen extends StatefulWidget {
  const HomeWidgetStudioScreen({super.key});

  @override
  State<HomeWidgetStudioScreen> createState() => _HomeWidgetStudioScreenState();
}

class _HomeWidgetStudioScreenState extends State<HomeWidgetStudioScreen> {
  static const int _sampleSurah = 55;
  static const int _sampleVerse = 13;
  static const String _fallbackTranslationZh = "你们究竟否认你们的主的哪一件恩典呢？";
  static const String _fallbackTafsirZh =
      "安拉多次反问人类与精灵：他在天地间赐予你们的种种明显与隐微的恩典，你们到底要否认哪一件呢？";

  late final Box _userBox;
  bool _isLoading = true;
  bool _showLegacyThemes = false;

  _StudioWidgetKind _kind = _StudioWidgetKind.prayer;
  WidgetSizeBucket _selectedBucket = WidgetSizeBucket.s4x2;

  Map<WidgetFamily, WidgetFamilyConfig> _configs = {
    for (final f in WidgetFamily.values) f: const WidgetFamilyConfig(),
  };

  WidgetFamilyConfig get _activeConfig =>
      _configs[_kind.family] ?? const WidgetFamilyConfig();

  String get _themeId => _activeConfig.themeId;
  String get _styleId => _activeConfig.styleId;
  String get _studyMode => _activeConfig.studyMode;
  String get _fontFamily => _activeConfig.fontFamily;
  double get _fontSizeMultiplier => _activeConfig.fontSizeMultiplier;
  bool get _translucent => _activeConfig.translucent;
  bool get _phaseGlow => _activeConfig.phaseGlow;

  void _updateActiveConfig(
    WidgetFamilyConfig Function(WidgetFamilyConfig current) transform,
  ) {
    final family = _kind.family;
    _configs = {
      ..._configs,
      family: transform(_activeConfig),
    };
  }

  // Preview data
  String _previewAyahText = "";
  String _previewSurahName = "";
  String _previewZekrText = "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ";
  String _previewZekrTrans = "赞颂安拉超绝万物，并赞美他";
  String? _previewTranslation;
  String? _previewTranslationSource;
  String? _previewTafsir;
  String? _previewTafsirSource;
  String _previewHijri = "";

  @override
  void initState() {
    super.initState();
    _userBox = Hive.box("user");
    _loadSettings();
  }

  List<WidgetSizeBucket> get _bucketsForKind {
    switch (_kind) {
      case _StudioWidgetKind.prayer:
        return const [
          WidgetSizeBucket.s1x1,
          WidgetSizeBucket.s2x2,
          WidgetSizeBucket.s4x2,
          WidgetSizeBucket.s4x4,
        ];
      case _StudioWidgetKind.ayah:
        return const [
          WidgetSizeBucket.s2x1,
          WidgetSizeBucket.s2x2,
          WidgetSizeBucket.s4x2,
          WidgetSizeBucket.s4x4,
        ];
      case _StudioWidgetKind.zekr:
        return const [
          WidgetSizeBucket.s1x1,
          WidgetSizeBucket.s2x1,
          WidgetSizeBucket.s2x2,
        ];
    }
  }

  Future<void> _loadSettings() async {
    _configs = {
      for (final family in WidgetFamily.values)
        family: WidgetFamilyConfig.loadFromBox(_userBox, family),
    };

    _previewHijri = AyahOfTheDayService.formatHijriDateStatic();
    await _loadStudyPreview();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadStudyPreview() async {
    _previewAyahText = AyahOfTheDayService.formatAyahTextForWidget(
      getVerse(_sampleSurah, _sampleVerse, verseEndSymbol: false),
    );
    _previewSurahName =
        AyahOfTheDayService.buildWidgetSurahName(_sampleSurah, _sampleVerse);
    _previewZekrText = "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ";
    _previewZekrTrans =
        UiL10n.zhEnabled ? "赞颂安拉超绝万物，并赞美他" : "";

    final snippet =
        await AyahOfTheDayService.loadAyahStudyData(_sampleSurah, _sampleVerse);
    _previewTranslation = snippet.translation ??
        (UiL10n.zhEnabled ? _fallbackTranslationZh : null);
    _previewTranslationSource =
        snippet.translationSource ?? UiL10n.tStatic("ترجمة ما جيان");
    _previewTafsir =
        snippet.tafsir ?? (UiL10n.zhEnabled ? _fallbackTafsirZh : null);
    _previewTafsirSource =
        snippet.tafsirSource ?? UiL10n.tStatic("تفسير مختصر");
  }

  Future<void> _saveSettingsAndRefresh({bool showToast = false}) async {
    await _activeConfig.saveToBox(_userBox, _kind.family);

    await AyahOfTheDayService.updateWidget(forceRefresh: true);
    if (showToast && mounted) {
      final familyLabel = _kindLabel(_kind);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UiL10n.zhEnabled
                ? "已独立更新「$familyLabel」桌面小组件"
                : UiL10n.t(context, "تم تحديث جميع ويدجيت الشاشة الرئيسية"),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _syncStyleToAllFamilies() async {
    final src = _activeConfig;
    setState(() {
      _configs = {
        for (final family in WidgetFamily.values)
          family: (_configs[family] ?? const WidgetFamilyConfig()).copyWith(
            themeId: src.themeId,
            styleId: src.styleId,
            translucent: src.translucent,
            phaseGlow: src.phaseGlow,
          ),
      };
    });
    for (final family in WidgetFamily.values) {
      await _configs[family]!.saveToBox(_userBox, family);
    }
    await AyahOfTheDayService.updateWidget(forceRefresh: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UiL10n.zhEnabled
                ? "已将当前样式同步到全部 3 类小组件"
                : UiL10n.t(context, "تم تحديث جميع ويدجيت الشاشة الرئيسية"),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _kindLabel(_StudioWidgetKind kind) {
    switch (kind) {
      case _StudioWidgetKind.prayer:
        return UiL10n.zhEnabled ? "礼拜时间" : "مواقيت الصلاة";
      case _StudioWidgetKind.ayah:
        return UiL10n.zhEnabled ? "每日经文" : "الآية اليومية";
      case _StudioWidgetKind.zekr:
        return UiL10n.zhEnabled ? "每日赞词" : "الذكر اليومي";
    }
  }

  void _selectKind(_StudioWidgetKind kind) {
    if (_kind == kind) return;
    HapticFeedback.selectionClick();
    setState(() {
      _kind = kind;
      if (!_bucketsForKind.contains(_selectedBucket)) {
        _selectedBucket = kind == _StudioWidgetKind.zekr
            ? WidgetSizeBucket.s2x2
            : WidgetSizeBucket.s4x2;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Stitch DESIGN.md warm paper / deep obsidian palette
    final bgColor = isDark ? const Color(0xFF15130E) : const Color(0xFFFFF9EF);
    final surfaceColor =
        isDark ? const Color(0xFF221F19) : const Color(0xFFF9F3E9);
    final textPrimary =
        isDark ? const Color(0xFFF1ECE4) : const Color(0xFF1D1B16);
    final textSecondary =
        isDark ? const Color(0xFFA59E92) : const Color(0xFF414944);
    final accent = isDark ? const Color(0xFFA9CFB9) : const Color(0xFF244636);
    final hairline = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFF244636).withValues(alpha: 0.12);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: bgColor,
        body: const Center(child: CupertinoActivityIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          UiL10n.zhEnabled ? "小组件工坊" : UiL10n.t(context, "تخصيص الويدجيت"),
          style: TextStyle(
            fontFamily: "NotoSans",
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: UiL10n.t(context, "تحديث الويدجيت"),
            icon: Icon(Icons.refresh_rounded, color: accent),
            onPressed: () {
              HapticFeedback.lightImpact();
              _saveSettingsAndRefresh(showToast: true);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          physics: const BouncingScrollPhysics(),
          children: [
            _buildPreviewStage(
              isDark: isDark,
              textSecondary: textSecondary,
              hairline: hairline,
            ),
            const SizedBox(height: 20),
            _buildSectionLabel(
              UiL10n.zhEnabled ? "内容样式" : "نوع الويدجيت",
              textSecondary,
            ),
            _buildKindSelector(
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              hairline: hairline,
              isDark: isDark,
            ),
            const SizedBox(height: 20),
            _buildSectionLabel(
              UiL10n.zhEnabled ? "尺寸断点" : "الحجم",
              textSecondary,
            ),
            _buildSizeBreakpointChips(
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              hairline: hairline,
              isDark: isDark,
            ),
            const SizedBox(height: 22),
            _buildSectionLabel(
              UiL10n.zhEnabled ? "材质与色调" : UiL10n.t(context, "المظهر الجمالي"),
              textSecondary,
            ),
            _buildMaterialSelector(
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              hairline: hairline,
              isDark: isDark,
            ),
            const SizedBox(height: 12),
            _buildSwitchRow(
              icon: Icons.blur_on_rounded,
              title: UiL10n.zhEnabled ? "半透明通透" : "شفافية ناعمة",
              subtitle: UiL10n.zhEnabled
                  ? "轻微透出桌面壁纸，保持高可读对比度"
                  : null,
              value: _translucent,
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              hairline: hairline,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig((c) => c.copyWith(translucent: v)),
                );
                _saveSettingsAndRefresh();
              },
            ),
            const SizedBox(height: 10),
            _buildSwitchRow(
              icon: Icons.wb_twilight_rounded,
              title: UiL10n.zhEnabled ? "随礼拜时段微变光晕" : "إضاءة حسب وقت الصلاة",
              subtitle: UiL10n.zhEnabled
                  ? "根据晨 / 晌 / 晡 / 昏 / 宵呈现克制氛围光"
                  : null,
              value: _phaseGlow,
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              hairline: hairline,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig((c) => c.copyWith(phaseGlow: v)),
                );
                _saveSettingsAndRefresh();
              },
            ),
            if (_kind == _StudioWidgetKind.ayah) ...[
              const SizedBox(height: 22),
              _buildSectionLabel(
                UiL10n.zhEnabled ? "研读模式（4×4）" : UiL10n.t(context, "محتوى التفسير والترجمة"),
                textSecondary,
              ),
              _buildStudyModeCard(
                surfaceColor: surfaceColor,
                accent: accent,
                textPrimary: textPrimary,
                hairline: hairline,
              ),
            ],
            if (_kind != _StudioWidgetKind.prayer) ...[
              const SizedBox(height: 22),
              _buildSectionLabel(
                UiL10n.zhEnabled ? "字体与字号" : UiL10n.t(context, "حجم الخط"),
                textSecondary,
              ),
              _buildFontSizeCard(
                surfaceColor: surfaceColor,
                accent: accent,
                textSecondary: textSecondary,
                hairline: hairline,
                isDark: isDark,
              ),
              const SizedBox(height: 12),
              _buildFontCard(
                surfaceColor: surfaceColor,
                accent: accent,
                textPrimary: textPrimary,
                hairline: hairline,
              ),
            ],
            const SizedBox(height: 22),
            _buildSectionLabel(
              UiL10n.zhEnabled ? "视觉框架" : UiL10n.t(context, "نمط التصميم"),
              textSecondary,
            ),
            _buildStyleSelector(
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              hairline: hairline,
              isDark: isDark,
            ),
            const SizedBox(height: 16),
            _buildCollapsibleLegacyThemes(
              surfaceColor: surfaceColor,
              accent: accent,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              hairline: hairline,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: isDark ? const Color(0xFF15130E) : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _saveSettingsAndRefresh(showToast: true);
                },
                icon: const Icon(Icons.widgets_rounded, size: 20),
                label: Text(
                  UiL10n.zhEnabled ? "更新到桌面小组件" : UiL10n.t(context, "تحديث الويدجيت"),
                  style: const TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _syncStyleToAllFamilies();
                },
                child: Text(
                  UiL10n.zhEnabled ? "将当前样式同步到全部小组件" : "تطبيق النمط على الجميع",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              UiL10n.zhEnabled
                  ? "在桌面长按小组件并拖动边框，即可在 1×1 / 2×2 / 4×2 / 4×4 之间自由切换排版；Android 第三方组件采用半透明底色实现通透效果。"
                  : UiL10n.t(
                      context,
                      "يمكنك إضافة كل ويدجيت بشكل مستقل من قائمة الإضافات في الشاشة الرئيسية.",
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12,
                height: 1.55,
                color: textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewStage({
    required bool isDark,
    required Color textSecondary,
    required Color hairline,
  }) {
    final resolvedPreset = WidgetDesignTokens.resolveTheme(
      _themeId,
      systemDark: isDark,
    );
    final stageBgColors = resolvedPreset.isDark
        ? const [Color(0xFF282620), Color(0xFF171A19), Color(0xFF1D2421)]
        : const [Color(0xFFE7DFD0), Color(0xFFD6DDD6), Color(0xFFEBE4D7)];

    final Size logical = _selectedBucket.canvasSize;
    final double previewMaxHeight = switch (_selectedBucket) {
      WidgetSizeBucket.s1x1 => 148,
      WidgetSizeBucket.s2x1 => 104,
      WidgetSizeBucket.s2x2 => 176,
      WidgetSizeBucket.s4x2 => 164,
      WidgetSizeBucket.s4x4 => 250,
    };
    final double aspect = logical.width / logical.height;
    final double previewWidth = (previewMaxHeight * aspect).clamp(120.0, 320.0);
    final double previewHeight = previewWidth / aspect;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: stageBgColors,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: hairline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                UiL10n.zhEnabled
                    ? "${_kindLabel(_kind)} · 独立样式"
                    : "معاينة مباشرة",
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: resolvedPreset.isDark
                      ? Colors.white70
                      : const Color(0xFF414944),
                ),
              ),
              const Spacer(),
              Text(
                _selectedBucket.label,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: resolvedPreset.accentColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: AppMotion.duration(context, AppMotion.spatialDefault),
            curve: AppMotion.curve(context, AppMotion.spatialCurve),
            child: SizedBox(
              width: previewWidth,
              height: previewHeight,
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.effectsDefault),
                switchInCurve: AppMotion.effectsCurve,
                child: FittedBox(
                  key: ValueKey(
                    "${_kind.name}-${_selectedBucket.name}-$_themeId-$_styleId-$_studyMode-$_translucent-$_phaseGlow-$_fontFamily-$_fontSizeMultiplier-$isDark",
                  ),
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: logical.width,
                    height: logical.height,
                    child: _buildPreviewWidget(isDark: isDark),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewWidget({required bool isDark}) {
    final mockTimes = UiL10n.zhEnabled
        ? {
            UiL10n.tStatic("الفجر"): "05:18",
            UiL10n.tStatic("الشروق"): "06:42",
            UiL10n.tStatic("الظهر"): "12:34",
            UiL10n.tStatic("العصر"): "15:48",
            UiL10n.tStatic("المغرب"): "18:26",
            UiL10n.tStatic("العشاء"): "19:49",
          }
        : {
            UiL10n.tStatic("الفجر"): "٠٥:١٨ ص",
            UiL10n.tStatic("الشروق"): "٠٦:٤٢ ص",
            UiL10n.tStatic("الظهر"): "١٢:٣٤ م",
            UiL10n.tStatic("العصر"): "٠٣:٤٨ م",
            UiL10n.tStatic("المغرب"): "٠٦:٢٦ م",
            UiL10n.tStatic("العشاء"): "٠٧:٤٩ م",
          };

    switch (_kind) {
      case _StudioWidgetKind.prayer:
        return ResponsivePrayerWidgetDesign(
          bucket: _selectedBucket,
          themeId: _themeId,
          styleId: _styleId,
          systemDark: isDark,
          fullBleed: false,
          translucent: _translucent,
          phaseGlow: _phaseGlow,
          animateArc: true,
          prayerTimes: mockTimes,
          nextPrayerName: UiL10n.tStatic("العصر"),
          nextPrayerTime: UiL10n.zhEnabled ? "15:48" : "٠٣:٤٨ م",
          nextPrayerKey: "asr",
          currentPrayerName: UiL10n.tStatic("الظهر"),
          currentPrayerKey: "dhuhr",
          currentPrayerTime: UiL10n.zhEnabled ? "12:34" : "١٢:٣٤ م",
          progress: 0.62,
          remainingMinutes: 83,
          hijriDate: _previewHijri,
          locationLabel: UiL10n.zhEnabled ? "西安" : null,
          qiblaDegrees: 278,
          iftarTime: UiL10n.zhEnabled ? "18:26" : "٠٦:٢٦ م",
          passedPrayerKeys: const {"fajr", "sunrise", "dhuhr"},
        );
      case _StudioWidgetKind.ayah:
        return ResponsiveAyahWidgetDesign(
          bucket: _selectedBucket,
          themeId: _themeId,
          styleId: _styleId,
          systemDark: isDark,
          fullBleed: false,
          translucent: _translucent,
          phaseGlow: _phaseGlow,
          currentPrayerKey: "asr",
          ayahText: _previewAyahText,
          surahName: _previewSurahName,
          translationText: _previewTranslation,
          translationSource: _previewTranslationSource,
          tafsirText: _previewTafsir,
          tafsirSource: _previewTafsirSource,
          studyMode: _studyMode,
          contentType: "quran",
          fontFamily: _fontFamily,
          fontSizeMultiplier: _fontSizeMultiplier,
          hijriDate: _previewHijri,
        );
      case _StudioWidgetKind.zekr:
        return ResponsiveZekrWidgetDesign(
          bucket: _selectedBucket,
          themeId: _themeId,
          styleId: _styleId,
          systemDark: isDark,
          fullBleed: false,
          translucent: _translucent,
          phaseGlow: _phaseGlow,
          currentPrayerKey: "asr",
          zekrText: _previewZekrText,
          translationText: _previewZekrTrans,
          reference: UiL10n.zhEnabled ? "晨昏赞词" : UiL10n.tStatic("ذكر مستحب"),
          countLabel: UiL10n.zhEnabled ? "33 遍" : "٣٣",
          fontFamily: _fontFamily,
          fontSizeMultiplier: _fontSizeMultiplier,
        );
    }
  }

  Widget _buildSectionLabel(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 2, right: 2),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildKindSelector({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color hairline,
    required bool isDark,
  }) {
    final items = <(_StudioWidgetKind, String)>[
      (_StudioWidgetKind.prayer, UiL10n.zhEnabled ? "礼拜时间" : "مواقيت الصلاة"),
      (_StudioWidgetKind.ayah, UiL10n.zhEnabled ? "每日经文" : "الآية اليومية"),
      (_StudioWidgetKind.zekr, UiL10n.zhEnabled ? "每日赞词" : "الذكر اليومي"),
    ];
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: GestureDetector(
                onTap: () => _selectKind(item.$1),
                child: AnimatedContainer(
                  duration: AppMotion.duration(context, AppMotion.effectsFast),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _kind == item.$1 ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _kind == item.$1
                          ? (isDark ? const Color(0xFF15130E) : Colors.white)
                          : textPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSizeBreakpointChips({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color hairline,
    required bool isDark,
  }) {
    return Row(
      children: [
        for (int i = 0; i < _bucketsForKind.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedBucket = _bucketsForKind[i]);
              },
              child: AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.effectsFast),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedBucket == _bucketsForKind[i]
                      ? accent
                      : surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _selectedBucket == _bucketsForKind[i]
                        ? accent
                        : hairline,
                  ),
                ),
                child: Text(
                  _bucketsForKind[i].label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: _selectedBucket == _bucketsForKind[i]
                        ? (isDark ? const Color(0xFF15130E) : Colors.white)
                        : textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMaterialSelector({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairline,
    required bool isDark,
  }) {
    final options = <(String, String, IconData, Color)>[
      (
        WidgetDesignTokens.warmPaperThemeId,
        UiL10n.zhEnabled ? "浅色宣纸" : "ورق دافئ",
        Icons.light_mode_outlined,
        const Color(0xFFFFF9EF),
      ),
      (
        WidgetDesignTokens.obsidianGoldThemeId,
        UiL10n.zhEnabled ? "深色曜石" : "أوبسيديان",
        Icons.dark_mode_outlined,
        const Color(0xFF15130E),
      ),
      (
        WidgetDesignTokens.autoSystemThemeId,
        UiL10n.zhEnabled ? "跟随系统" : "تلقائي",
        Icons.contrast_rounded,
        isDark ? const Color(0xFF2B2822) : const Color(0xFFE7E0D5),
      ),
    ];

    return Row(
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig(
                    (c) => c.copyWith(themeId: options[i].$1),
                  ),
                );
                _saveSettingsAndRefresh();
              },
              child: AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.effectsFast),
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _themeId == options[i].$1 ? accent : hairline,
                    width: _themeId == options[i].$1 ? 1.8 : 1.0,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: options[i].$4,
                        shape: BoxShape.circle,
                        border: Border.all(color: hairline),
                      ),
                      child: Icon(
                        options[i].$3,
                        size: 16,
                        color: options[i].$1 ==
                                WidgetDesignTokens.obsidianGoldThemeId
                            ? const Color(0xFFE9C17B)
                            : const Color(0xFF244636),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      options[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 12.5,
                        fontWeight: _themeId == options[i].$1
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: _themeId == options[i].$1
                            ? accent
                            : textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairline,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildStudyModeCard({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color hairline,
  }) {
    final modes = <(String, IconData, String)>[
      ("translation", Icons.translate_rounded, UiL10n.t(context, "الترجمة فقط")),
      ("tafsir", Icons.menu_book_rounded, UiL10n.t(context, "التفسير المختصر فقط")),
      ("both", Icons.view_agenda_rounded, UiL10n.t(context, "الترجمة + التفسير المختصر")),
    ];
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < modes.length; i++) ...[
            _buildOptionRow(
              icon: modes[i].$2,
              title: modes[i].$3,
              selected: _studyMode == modes[i].$1,
              accent: accent,
              textPrimary: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig(
                    (c) => c.copyWith(studyMode: modes[i].$1),
                  ),
                );
                _saveSettingsAndRefresh();
              },
            ),
            if (i < modes.length - 1)
              Divider(height: 1, indent: 48, endIndent: 16, color: hairline),
          ],
        ],
      ),
    );
  }

  Widget _buildFontSizeCard({
    required Color surfaceColor,
    required Color accent,
    required Color textSecondary,
    required Color hairline,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: [
          Text(
            "A-",
            style: TextStyle(fontFamily: "NotoSans", color: textSecondary),
          ),
          Expanded(
            child: Slider(
              value: _fontSizeMultiplier.clamp(0.6, 1.8),
              min: 0.6,
              max: 1.8,
              activeColor: accent,
              inactiveColor: hairline,
              onChanged: (val) => setState(
                () => _updateActiveConfig(
                  (c) => c.copyWith(fontSizeMultiplier: val),
                ),
              ),
              onChangeEnd: (_) {
                HapticFeedback.lightImpact();
                _saveSettingsAndRefresh();
              },
            ),
          ),
          Text(
            "A+",
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 17,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFontCard({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color hairline,
  }) {
    final fonts = <String, String>{
      "": UiL10n.t(context, "تلقائي (حسب المحتوى)"),
      AppFonts.uthmanicHafs: UiL10n.t(context, "عثماني حفص المطور"),
      AppFonts.qpcHafs: UiL10n.t(context, "مجمع الملك فهد"),
      "AmiriQuran-Regular": UiL10n.t(context, "الخط الأميري"),
      AppFonts.alQuranNeo: UiL10n.t(context, "خط أحمد حسني"),
    };

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final entry in fonts.entries) ...[
            _buildOptionRow(
              icon: Icons.font_download_outlined,
              title: entry.value,
              selected: _fontFamily == entry.key,
              accent: accent,
              textPrimary: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig(
                    (c) => c.copyWith(fontFamily: entry.key),
                  ),
                );
                _saveSettingsAndRefresh();
              },
            ),
            if (entry.key != fonts.entries.last.key)
              Divider(height: 1, indent: 48, endIndent: 16, color: hairline),
          ],
        ],
      ),
    );
  }

  Widget _buildStyleSelector({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color hairline,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      child: Row(
        children: WidgetVisualStyle.values.map((style) {
          final isSelected = _styleId == style.id;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(
                  () => _updateActiveConfig((c) => c.copyWith(styleId: style.id)),
                );
                _saveSettingsAndRefresh();
              },
              child: AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.effectsFast),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    style.localizedLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? (isDark ? const Color(0xFF15130E) : Colors.white)
                          : textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCollapsibleLegacyThemes({
    required Color surfaceColor,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairline,
  }) {
    final legacy = WidgetDesignTokens.legacyThemes;
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _showLegacyThemes = !_showLegacyThemes);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.palette_outlined, size: 20, color: accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      UiL10n.zhEnabled ? "更多主题配色（12 款经典）" : "ألوان إضافية",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    _showLegacyThemes
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: textSecondary,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: AppMotion.duration(context, AppMotion.spatialFast),
            crossFadeState: _showLegacyThemes
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.5,
                ),
                itemCount: legacy.length,
                itemBuilder: (_, index) {
                  final theme = legacy[index];
                  final selected = _themeId == theme.id;
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(
                        () => _updateActiveConfig(
                          (c) => c.copyWith(themeId: theme.id),
                        ),
                      );
                      _saveSettingsAndRefresh();
                    },
                    child: AnimatedContainer(
                      duration: AppMotion.duration(context, AppMotion.effectsFast),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [theme.backgroundColor, theme.gradientEnd],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? accent : theme.borderColor,
                          width: selected ? 2.2 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: theme.accentColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              theme.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionRow({
    required IconData icon,
    required String title,
    required bool selected,
    required Color accent,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: selected ? accent : textPrimary.withValues(alpha: 0.45)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: textPrimary,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: accent, size: 20),
          ],
        ),
      ),
    );
  }
}

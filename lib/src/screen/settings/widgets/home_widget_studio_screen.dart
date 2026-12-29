import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/constants/app_fonts.dart';
import '../../../core/services/ayah_of_the_day_service.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'ayah_study_widget_design.dart';
import 'next_prayer_widget_design.dart';
import 'prayer_widget_design.dart';
import 'premium_widget_design.dart';

class HomeWidgetStudioScreen extends StatefulWidget {
  const HomeWidgetStudioScreen({super.key});

  @override
  State<HomeWidgetStudioScreen> createState() => _HomeWidgetStudioScreenState();
}

class _HomeWidgetStudioScreenState extends State<HomeWidgetStudioScreen>
    with TickerProviderStateMixin {
  static const int _sampleSurah = 55;
  static const int _sampleVerse = 13;
  static const String _fallbackTranslationZh = "你们究竟否认你们的主的哪一件恩典呢？";
  static const String _fallbackTafsirZh =
      "安拉多次反问人类与精灵：他在天地间赐予你们的种种明显与隐微的恩典，你们到底要否认哪一件呢？";

  late final Box _userBox;
  bool _isLoading = true;

  String _contentType = "quran";
  String _themeId = "midnight_ocean";
  String _styleId = WidgetVisualStyle.iosEditorial.id;
  String _studyMode = "translation";
  String _fontFamily = "";
  double _fontSizeMultiplier = 1.0;

  // Preview data
  String _previewSurahName = "";
  String _previewAyahText = "";
  String _previewStudyAyahText = "";
  String _previewStudySurahName = "";
  String? _previewTranslation;
  String? _previewTranslationSource;
  String? _previewTafsir;
  String? _previewTafsirSource;
  String _previewHijri = "";

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _userBox = Hive.box("user");
    _loadSettings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    _contentType =
        _userBox.get("widget_content_type", defaultValue: "quran") as String;
    _themeId =
        _userBox.get("widget_theme", defaultValue: "midnight_ocean") as String;
    _styleId = _userBox.get(
      "widget_visual_style",
      defaultValue: WidgetVisualStyle.iosEditorial.id,
    ) as String;
    _studyMode = _userBox.get(
      "widget_study_mode",
      defaultValue: "translation",
    ) as String;
    _fontFamily =
        _userBox.get("widget_font_family", defaultValue: "") as String;
    _fontSizeMultiplier =
        (_userBox.get("widget_font_size", defaultValue: 1.0) as num).toDouble();

    _previewHijri = AyahOfTheDayService.formatHijriDateStatic();
    await _generatePreviewData();
    await _loadStudyPreview();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _generatePreviewData() async {
    if (_contentType == "azkar") {
      _previewAyahText = "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ العَظِيمِ";
      _previewSurahName = UiL10n.tStatic("ذكر مستحب");
    } else {
      _previewAyahText = AyahOfTheDayService.formatAyahTextForWidget(
        getVerse(_sampleSurah, _sampleVerse, verseEndSymbol: false),
      );
      _previewSurahName =
          AyahOfTheDayService.buildWidgetSurahName(_sampleSurah, _sampleVerse);
    }
  }

  Future<void> _loadStudyPreview() async {
    _previewStudyAyahText = AyahOfTheDayService.formatAyahTextForWidget(
      getVerse(_sampleSurah, _sampleVerse, verseEndSymbol: false),
    );
    _previewStudySurahName =
        AyahOfTheDayService.buildWidgetSurahName(_sampleSurah, _sampleVerse);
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
    await _userBox.put("widget_content_type", _contentType);
    await _userBox.put("widget_theme", _themeId);
    await _userBox.put("widget_visual_style", _styleId);
    await _userBox.put("widget_study_mode", _studyMode);
    await _userBox.put("widget_font_family", _fontFamily);
    await _userBox.put("widget_font_size", _fontSizeMultiplier);

    await AyahOfTheDayService.updateWidget(forceRefresh: true);
    if (showToast && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            UiL10n.t(context, "تم تحديث جميع ويدجيت الشاشة الرئيسية"),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CupertinoActivityIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF6F7F6);
    final cardColor = isDark ? const Color(0xFF1C1C1C) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark ? Colors.white : Colors.black87,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          UiL10n.t(context, "تخصيص الويدجيت"),
          style: TextStyle(
            fontFamily: "NotoSans",
            color: isDark ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: UiL10n.t(context, "تحديث الويدجيت"),
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF2D7A5F)),
            onPressed: () {
              HapticFeedback.lightImpact();
              _saveSettingsAndRefresh(showToast: true);
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          labelColor: const Color(0xFF2D7A5F),
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(
            fontFamily: "NotoSans",
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          indicatorColor: const Color(0xFF2D7A5F),
          indicatorWeight: 3,
          tabs: [
            Tab(text: UiL10n.t(context, "الآية اليومية")),
            Tab(text: UiL10n.t(context, "آية وتفسير")),
            Tab(text: UiL10n.t(context, "مواقيت الصلاة")),
            Tab(text: UiL10n.t(context, "الصلاة القادمة")),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildAyahTab(cardColor, isDark),
            _buildStudyTab(cardColor, isDark),
            _buildPrayerTab(cardColor, isDark),
            _buildNextPrayerTab(cardColor, isDark),
          ],
        ),
      ),
    );
  }

  // --- 1. DAILY AYAH / ZEKR TAB ---
  Widget _buildAyahTab(Color cardColor, bool isDark) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildAyahLivePreview(),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "المحتوى الأساسي"), isDark),
        _buildContentCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "نمط التصميم"), isDark),
        _buildStyleSelector(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "حجم الخط"), isDark),
        _buildFontSizeCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "الخط العربي"), isDark),
        _buildFontCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "المظهر الجمالي"), isDark),
        _buildThemesGrid(),
        const SizedBox(height: 20),
        _buildHintFooter(cardColor, isDark),
        const SizedBox(height: 36),
      ],
    );
  }

  // --- 2. DAILY AYAH + TRANSLATION / TAFSIR TAB ---
  Widget _buildStudyTab(Color cardColor, bool isDark) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildStudyLivePreview(),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "محتوى التفسير والترجمة"), isDark),
        _buildStudyModeCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "نمط التصميم"), isDark),
        _buildStyleSelector(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "حجم الخط"), isDark),
        _buildFontSizeCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "الخط العربي"), isDark),
        _buildFontCard(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "المظهر الجمالي"), isDark),
        _buildThemesGrid(),
        const SizedBox(height: 20),
        _buildHintFooter(cardColor, isDark),
        const SizedBox(height: 36),
      ],
    );
  }

  // --- 3. FULL PRAYER SCHEDULE TAB ---
  Widget _buildPrayerTab(Color cardColor, bool isDark) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildPrayerLivePreview(),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "نمط التصميم"), isDark),
        _buildStyleSelector(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "المظهر الجمالي"), isDark),
        _buildThemesGrid(),
        const SizedBox(height: 20),
        _buildHintFooter(cardColor, isDark),
        const SizedBox(height: 36),
      ],
    );
  }

  // --- 4. COMPACT NEXT PRAYER TAB ---
  Widget _buildNextPrayerTab(Color cardColor, bool isDark) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildNextPrayerLivePreview(),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "نمط التصميم"), isDark),
        _buildStyleSelector(cardColor, isDark),
        const SizedBox(height: 24),
        _buildSectionTitle(UiL10n.t(context, "المظهر الجمالي"), isDark),
        _buildThemesGrid(),
        const SizedBox(height: 20),
        _buildHintFooter(cardColor, isDark),
        const SizedBox(height: 36),
      ],
    );
  }

  Widget _buildAyahLivePreview() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: FittedBox(
        key: ValueKey(
          "ayah-$_contentType-$_themeId-$_styleId-$_fontFamily-$_fontSizeMultiplier",
        ),
        fit: BoxFit.contain,
        child: SizedBox(
          width: PremiumWidgetDesign.canvasSize.width,
          height: PremiumWidgetDesign.canvasSize.height,
          child: PremiumWidgetDesign(
            ayahText: _previewAyahText,
            surahName: _previewSurahName,
            fontFamily: _fontFamily,
            themeId: _themeId,
            styleId: _styleId,
            contentType: _contentType,
            fontSizeMultiplier: _fontSizeMultiplier,
            hijriDate: _previewHijri,
          ),
        ),
      ),
    );
  }

  Widget _buildStudyLivePreview() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: FittedBox(
        key: ValueKey(
          "study-$_studyMode-$_themeId-$_styleId-$_fontFamily-$_fontSizeMultiplier",
        ),
        fit: BoxFit.contain,
        child: SizedBox(
          width: AyahStudyWidgetDesign.canvasSize.width,
          height: AyahStudyWidgetDesign.canvasSize.height,
          child: AyahStudyWidgetDesign(
            ayahText: _previewStudyAyahText,
            surahName: _previewStudySurahName,
            translationText: _previewTranslation,
            translationSource: _previewTranslationSource,
            tafsirText: _previewTafsir,
            tafsirSource: _previewTafsirSource,
            studyMode: _studyMode,
            fontFamily: _fontFamily,
            themeId: _themeId,
            styleId: _styleId,
            fontSizeMultiplier: _fontSizeMultiplier,
          ),
        ),
      ),
    );
  }

  Map<String, String> _mockPrayerTimes() {
    return UiL10n.zhEnabled
        ? {
            UiL10n.tStatic("الفجر"): "04:30",
            UiL10n.tStatic("الشروق"): "06:05",
            UiL10n.tStatic("الظهر"): "12:00",
            UiL10n.tStatic("العصر"): "15:30",
            UiL10n.tStatic("المغرب"): "18:15",
            UiL10n.tStatic("العشاء"): "19:40",
          }
        : {
            UiL10n.tStatic("الفجر"): "٠٤:٣٠ ص",
            UiL10n.tStatic("الشروق"): "٠٦:٠٥ ص",
            UiL10n.tStatic("الظهر"): "١٢:٠٠ م",
            UiL10n.tStatic("العصر"): "٠٣:٣٠ م",
            UiL10n.tStatic("المغرب"): "٠٦:١٥ م",
            UiL10n.tStatic("العشاء"): "٠٧:٤٠ م",
          };
  }

  Widget _buildPrayerLivePreview() {
    final mockTimes = _mockPrayerTimes();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: FittedBox(
        key: ValueKey("prayer-$_themeId-$_styleId"),
        fit: BoxFit.contain,
        child: SizedBox(
          width: PrayerWidgetDesign.canvasSize.width,
          height: PrayerWidgetDesign.canvasSize.height,
          child: PrayerWidgetDesign(
            themeId: _themeId,
            styleId: _styleId,
            prayerDisplayMode: "all",
            prayerTimes: mockTimes,
            nextPrayerName: UiL10n.tStatic("العصر"),
            nextPrayerTime: UiL10n.zhEnabled ? "15:30" : "٠٣:٣٠ م",
            nextPrayerKey: "asr",
            remainingMinutes: 85,
            hijriDate: _previewHijri,
            passedPrayerKeys: const {"fajr", "sunrise", "dhuhr"},
          ),
        ),
      ),
    );
  }

  Widget _buildNextPrayerLivePreview() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 230),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: FittedBox(
            key: ValueKey("next-prayer-$_themeId-$_styleId"),
            fit: BoxFit.contain,
            child: SizedBox(
              width: NextPrayerWidgetDesign.canvasSize.width,
              height: NextPrayerWidgetDesign.canvasSize.height,
              child: NextPrayerWidgetDesign(
                themeId: _themeId,
                styleId: _styleId,
                nextPrayerName: UiL10n.tStatic("العصر"),
                nextPrayerTime: UiL10n.zhEnabled ? "15:30" : "٠٣:٣٠ م",
                nextPrayerKey: "asr",
                currentPrayerName: UiL10n.tStatic("الظهر"),
                currentPrayerTime: UiL10n.zhEnabled ? "12:00" : "١٢:٠٠ م",
                progress: 0.62,
                remainingMinutes: 85,
                hijriDate: _previewHijri,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStyleSelector(Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: _cardDecoration(cardColor, isDark),
      child: Row(
        children: WidgetVisualStyle.values.map((style) {
          final isSelected = _styleId == style.id;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _styleId = style.id);
                _saveSettingsAndRefresh();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2D7A5F)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    style.localizedLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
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

  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
    );
  }

  Widget _buildContentCard(Color cardColor, bool isDark) {
    return Container(
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        children: [
          _buildOptionTile(
            icon: Icons.menu_book_rounded,
            title: UiL10n.t(context, "آية من القرآن الكريم"),
            isSelected: _contentType == "quran",
            onTap: () async {
              HapticFeedback.selectionClick();
              setState(() => _contentType = "quran");
              await _generatePreviewData();
              if (mounted) setState(() {});
              _saveSettingsAndRefresh();
            },
          ),
          _divider(isDark),
          _buildOptionTile(
            icon: Icons.auto_awesome_rounded,
            title: UiL10n.t(context, "ذكر مستحب / ورد يومي"),
            isSelected: _contentType == "azkar",
            onTap: () async {
              HapticFeedback.selectionClick();
              setState(() => _contentType = "azkar");
              await _generatePreviewData();
              if (mounted) setState(() {});
              _saveSettingsAndRefresh();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStudyModeCard(Color cardColor, bool isDark) {
    final modes = <(String, IconData, String)>[
      ("translation", Icons.translate_rounded, UiL10n.t(context, "الترجمة فقط")),
      ("tafsir", Icons.menu_book_rounded, UiL10n.t(context, "التفسير المختصر فقط")),
      ("both", Icons.view_agenda_rounded, UiL10n.t(context, "الترجمة + التفسير المختصر")),
    ];
    return Container(
      decoration: _cardDecoration(cardColor, isDark),
      child: Column(
        children: [
          for (int i = 0; i < modes.length; i++) ...[
            _buildOptionTile(
              icon: modes[i].$2,
              title: modes[i].$3,
              isSelected: _studyMode == modes[i].$1,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _studyMode = modes[i].$1);
                _saveSettingsAndRefresh();
              },
            ),
            if (i < modes.length - 1) _divider(isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildFontSizeCard(Color cardColor, bool isDark) {
    return Container(
      decoration: _cardDecoration(cardColor, isDark),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Text(
            "A-",
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 15,
              color: Colors.grey,
            ),
          ),
          Expanded(
            child: Slider(
              value: _fontSizeMultiplier.clamp(0.6, 1.8),
              min: 0.6,
              max: 1.8,
              activeColor: const Color(0xFF2D7A5F),
              inactiveColor: isDark ? Colors.white24 : Colors.black12,
              onChanged: (val) => setState(() => _fontSizeMultiplier = val),
              onChangeEnd: (_) {
                HapticFeedback.lightImpact();
                _saveSettingsAndRefresh();
              },
            ),
          ),
          const Text(
            "A+",
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 19,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemesGrid() {
    final themes = PremiumWidgetDesign.availableThemes;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.35,
      ),
      itemCount: themes.length,
      itemBuilder: (context, index) {
        final theme = themes[index];
        final isSelected = _themeId == theme.id;

        return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _themeId = theme.id);
            _saveSettingsAndRefresh();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.fastOutSlowIn,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [theme.backgroundColor, theme.gradientEnd],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF2D7A5F)
                    : theme.borderColor,
                width: isSelected ? 2.5 : 1.0,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF2D7A5F).withValues(alpha: 0.25),
                        blurRadius: 10,
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: theme.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      theme.name,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFontCard(Color cardColor, bool isDark) {
    final Map<String, String> fonts = {
      "": UiL10n.t(context, "تلقائي (حسب المحتوى)"),
      AppFonts.uthmanicHafs: UiL10n.t(context, "عثماني حفص المطور"),
      AppFonts.qpcHafs: UiL10n.t(context, "مجمع الملك فهد"),
      "AmiriQuran-Regular": UiL10n.t(context, "الخط الأميري"),
      AppFonts.alQuranNeo: UiL10n.t(context, "خط أحمد حسني"),
    };

    return Container(
      decoration: _cardDecoration(cardColor, isDark),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: fonts.entries.map((entry) {
          final isLast = entry.key == fonts.entries.last.key;
          return Column(
            children: [
              _buildOptionTile(
                icon: Icons.font_download_rounded,
                title: entry.value,
                isSelected: _fontFamily == entry.key,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _fontFamily = entry.key);
                  _saveSettingsAndRefresh();
                },
              ),
              if (!isLast) _divider(isDark),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHintFooter(Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(cardColor, isDark),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.widgets_outlined,
            size: 18,
            color: Color(0xFF2D7A5F),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              UiL10n.t(
                context,
                "يمكنك إضافة كل ويدجيت بشكل مستقل من قائمة الإضافات في الشاشة الرئيسية (الآية اليومية، آية وتفسير، مواقيت الصلاة، الصلاة القادمة، والذكر المصغر).",
              ),
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 12,
                height: 1.5,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? const Color(0xFF2D7A5F) : Colors.grey,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 15,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  child: Text(title),
                ),
              ),
              AnimatedScale(
                duration: const Duration(milliseconds: 200),
                scale: isSelected ? 1.0 : 0.8,
                child: isSelected
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF2D7A5F),
                        size: 22,
                      )
                    : Icon(
                        Icons.circle_outlined,
                        color: isDark ? Colors.white24 : Colors.black12,
                        size: 22,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration(Color cardColor, bool isDark) {
    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
      ),
    );
  }

  Widget _divider(bool isDark) {
    return Divider(
      height: 1,
      indent: 52,
      endIndent: 16,
      color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.05),
    );
  }
}

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/audio/services/idrisium_audio_tracker.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/quran_resources/meta/meta_data_surah.dart";
import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/resources/quran_resources/quran_ayah_count.dart";
import "package:al_furkan/src/screen/quran_resources/quran_resources_view.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_state.dart";
import "package:al_furkan/src/screen/surah_list_view/model/surah_info_model.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/utils/quran_resources/quran_irab_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_mutashabihat_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_script_function.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:al_furkan/src/utils/quran_resources/word_info_models.dart";
import "package:al_furkan/src/utils/quran_resources/word_info_repository.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:al_furkan/src/widget/quran_script/model/script_info.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_html/flutter_html.dart";
import "package:gap/gap.dart";
import "package:hive_ce/hive.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;
import "package:share_plus/share_plus.dart";

class TafsirView extends StatefulWidget {
  final String ayahKey;
  final int initialTab;
  @visibleForTesting
  final Future<({List<Map<String, dynamic>>? entries, bool hasStrictMeta})>
      Function(String ayahKey)? mutashabihatLoader;

  static const String _standardUthmaniFont = "KFGQPC-Uthmanic-HAFS-Regular";
  static const List<String> _arabicFontFallback = [
    "Amiri-Regular",
    "AlQuranNeov5x1",
  ];

  const TafsirView({
    super.key,
    required this.ayahKey,
    this.initialTab = 0,
    @visibleForTesting this.mutashabihatLoader,
  });

  /// Sanitizes Arabic ayah display text from `qcf.getVerse` or script boxes:
  /// strips HTML, literal `\n`, newlines, bidi/zero-width marks, `\u00A0`,
  /// rub el hizb `۞`, and trailing isolated Arabic-Indic verse numbers.
  static String sanitizeAyahText(String raw) {
    return raw
        .replaceAll(RegExp(r"<[^>]*>"), " ")
        .replaceAll("&nbsp;", " ")
        .replaceAll("&amp;", "&")
        .replaceAll("&quot;", '"')
        .replaceAll("&#39;", "'")
        .replaceAll(r"\n", " ")
        .replaceAll(RegExp(r"[\r\n\u200B-\u200F\uFEFF]"), " ")
        .replaceAll("\u00A0", " ")
        .replaceAll("\u06DE", "")
        .replaceAll(RegExp(r"[\s\u0660-\u0669]+$"), "")
        .replaceAll(RegExp(r"\s+"), " ")
        .trim();
  }

  /// Normalizes tafsir HTML/text before display so stray `<p>` tags or
  /// non-Arabic curly braces from cached/remote sources render cleanly.
  static String normalizeTafsirText(String raw) {
    var s = raw
        .replaceAll(
          RegExp(r"</p>\s*<p[^>]*>", caseSensitive: false),
          "<br/>",
        )
        .replaceAll(RegExp(r"</?p[^>]*>", caseSensitive: false), "")
        .replaceAll("\u2022", "·")
        .replaceAll("【", "（")
        .replaceAll("】", "）");

    final hasZh = RegExp(r"[\u4E00-\u9FFF]").hasMatch(s);
    if (hasZh) {
      final hasAr = RegExp(r"[\u0600-\u06FF]");
      s = s.replaceAllMapped(RegExp(r"\{([^}]+)\}"), (m) {
        final inner = m.group(1)!;
        return hasAr.hasMatch(inner) ? m.group(0)! : "“$inner”";
      });
      s = s.replaceAllMapped(RegExp(r"｛([^｝]+)｝"), (m) {
        final inner = m.group(1)!;
        return hasAr.hasMatch(inner) ? "{$inner}" : "“$inner”";
      });
    }
    return s.trim();
  }

  /// Formats a `"surah:ayah"` key as `"章节名 · 第 X 节"` (Chinese) or
  /// `"سورة Name · آية X"` (Arabic). Returns [ayahKey] unchanged if invalid.
  static String formatAyahRef(String ayahKey) {
    final trimmed = ayahKey.trim();
    final match = RegExp(r"^(\d+):(\d+)$").firstMatch(trimmed);
    if (match == null) return ayahKey;
    final surah = int.tryParse(match.group(1)!);
    final ayah = int.tryParse(match.group(2)!);
    if (surah == null || ayah == null || surah < 1 || surah > 114) {
      return ayahKey;
    }

    if (UiL10n.zhEnabled) {
      if (surahNameLocalization.isEmpty) {
        return "第 $surah 章 · 第 $ayah 节";
      }
      final rawName = getSurahNameLocalized(surah).trim();
      final chapterName = rawName.endsWith("章") ? rawName : "$rawName章";
      return "$chapterName · 第 $ayah 节";
    }

    final rawAr = getSurahNameArabic(surah).trim();
    final prefix = rawAr.startsWith("سورة ") ? rawAr : "سورة $rawAr";
    return "$prefix · آية $ayah";
  }

  /// Extracts unique valid `"surah:ayah"` items referenced in `muts`,
  /// preserving whether each item belongs to the strict classic subset
  /// (`mutashabihat_ul_quran`). Excludes [currentAyahKey] itself.
  static List<MutashabihatRelatedItem> extractRelatedMutashabihatItems(
    List<Map<String, dynamic>> entries, {
    required String currentAyahKey,
  }) {
    final keyPattern = RegExp(r"^\d+:\d+$");
    final indexByKey = <String, int>{};
    final result = <MutashabihatRelatedItem>[];

    for (final entry in entries) {
      final muts = entry["muts"];
      if (muts is! List) continue;
      for (final m in muts) {
        if (m is! Map) continue;
        final rawKey = m["ayah_key"]?.toString().trim() ?? "";
        if (!keyPattern.hasMatch(rawKey)) continue;
        if (rawKey == currentAyahKey) continue;
        final parts = rawKey.split(":");
        final s = int.tryParse(parts[0]);
        final a = int.tryParse(parts[1]);
        if (s == null || a == null || s < 1 || s > 114) continue;
        if (a < 1 || a > quranAyahCount[s - 1]) continue;
        final isStrict = m["strict"] == true;
        final existingIdx = indexByKey[rawKey];
        if (existingIdx != null) {
          if (isStrict && !result[existingIdx].isStrict) {
            result[existingIdx] = MutashabihatRelatedItem(
              ayahKey: rawKey,
              isStrict: true,
            );
          }
        } else {
          indexByKey[rawKey] = result.length;
          result.add(MutashabihatRelatedItem(
            ayahKey: rawKey,
            isStrict: isStrict,
          ));
        }
      }
    }
    return result;
  }

  /// Extracts unique valid `"surah:ayah"` keys referenced in `muts`,
  /// excluding [currentAyahKey] itself and preserving original order.
  static List<String> extractRelatedMutashabihatKeys(
    List<Map<String, dynamic>> entries, {
    required String currentAyahKey,
  }) {
    return extractRelatedMutashabihatItems(
      entries,
      currentAyahKey: currentAyahKey,
    ).map((e) => e.ayahKey).toList();
  }

  @override
  State<TafsirView> createState() => _TafsirViewState();
}

class _TafsirViewState extends State<TafsirView>
    with SingleTickerProviderStateMixin {
  static const List<String> _tabKeys = [
    "التفسير",
    "الإعراب",
    "الصرف",
    "القراءات",
    "المتشابهات",
  ];

  late SurahInfoModel surahInfoModel;
  late AppLocalizations appLocalizations;

  List<TafsirBookModel> tafsirBookList = [];
  late TabController _tabController;
  final WordInfoRepository _wordInfoRepo = WordInfoRepository();

  Future<_TafsirSectionsData>? _sectionsFuture;
  _TafsirSectionsData? _cachedSectionsData;
  late int _selectedTab;
  bool _isLoadingBooks = true;
  bool _mutashabihatStrictOnly = false;

  @override
  void initState() {
    super.initState();
    surahInfoModel = SurahInfoModel.fromMap(
      metaDataSurah[widget.ayahKey.split(":").first]!,
    );
    _selectedTab = widget.initialTab.clamp(0, _tabKeys.length - 1);
    if (Hive.isBoxOpen("user")) {
      _mutashabihatStrictOnly = Hive.box("user").get(
            "mutashabihat_filter_strict_only",
            defaultValue: false,
          ) ==
          true;
    }
    _tabController = TabController(
      length: _tabKeys.length,
      vsync: this,
      initialIndex: _selectedTab,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      final v = _tabController.index;
      if (v != _selectedTab) {
        setState(() {
          _selectedTab = v;
          _isLoadingBooks = true;
        });
        _updateHighlightMode();
        _initBooks();
      }
    });

    _initBooks();
    if (surahNameLocalization.isEmpty) {
      loadMetaSurah().then((_) {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateHighlightMode();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Tabs 0 (tafsir) and 4 (mutashabihat) are ayah-level.
  /// Tabs 1 (irab), 2 (sarf), and 3 (qiraat) are word-level.
  bool get _isAyahLevelTab => _selectedTab == 0 || _selectedTab == 4;

  void _updateHighlightMode() {
    try {
      final cubit = context.read<AudioAyahHighlightCubit>();
      final currentState = cubit.state;
      if (currentState.activeAyahKey == null) return;

      if (_isAyahLevelTab) {
        cubit.updateHighlight(currentState.activeAyahKey, null);
      } else {
        final wordKey =
            currentState.activeWordKey ?? "${currentState.activeAyahKey}:1";
        cubit.updateHighlight(currentState.activeAyahKey, wordKey);
      }
    } catch (_) {
      // AudioAyahHighlightCubit might not be available in all contexts.
    }
  }

  Future<void> _initBooks() async {
    List<TafsirBookModel>? selected;
    if (_selectedTab == 0) {
      selected = await QuranTafsirFunction.getTafsirSelections();
    }

    final books = selected ?? [];
    final namingTitle = UiL10n.tStatic("تسمية السورة");
    final objectivesTitle = UiL10n.tStatic("من مقاصد السورة");

    if (!mounted) return;
    setState(() {
      tafsirBookList = books;
      _isLoadingBooks = false;
      _sectionsFuture = _loadSections(
        surahIntroAyahKey: "${widget.ayahKey.split(":").first}:1",
        namingTitle: namingTitle,
        objectivesTitle: objectivesTitle,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    appLocalizations = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = context.watch<ThemeCubit>().state;
    final primary = themeState.primary;
    final bgColor = isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF6F7F6);
    final cardColor = isDark ? const Color(0xFF1C1C1C) : Colors.white;
    final titleColor = isDark ? Colors.white : Colors.black87;
    final mutedColor = isDark ? Colors.white54 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: titleColor),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          UiL10n.t(context, "التفاصيل"),
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: titleColor,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          indicatorColor: primary,
          indicatorWeight: 3,
          labelColor: primary,
          unselectedLabelColor: mutedColor,
          dividerColor:
              isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
          labelStyle: const TextStyle(
            fontFamily: "NotoSans",
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: "NotoSans",
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          tabs: _tabKeys
              .map((key) => Tab(text: UiL10n.t(context, key)))
              .toList(),
        ),
      ),
      body: _isLoadingBooks
          ? Center(
              child: CircularProgressIndicator(color: primary),
            )
          : _sectionsBody(cardColor: cardColor, bgColor: bgColor),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardColor,
          border: Border(
            top: BorderSide(
              color: isDark
                  ? Colors.white12
                  : Colors.black.withValues(alpha: 0.06),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _getPreviousAyahKey(widget.ayahKey) == null
                        ? null
                        : () {
                            final prev = _getPreviousAyahKey(widget.ayahKey);
                            if (prev == null) return;
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TafsirView(
                                  ayahKey: prev,
                                  initialTab: _selectedTab,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(
                      UiL10n.t(context, "السابق"),
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Gap(12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _getNextAyahKey(widget.ayahKey) == null
                        ? null
                        : () {
                            final next = _getNextAyahKey(widget.ayahKey);
                            if (next == null) return;
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TafsirView(
                                  ayahKey: next,
                                  initialTab: _selectedTab,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      UiL10n.t(context, "التالي"),
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionsBody({required Color cardColor, required Color bgColor}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = context.read<ThemeCubit>().state;
    final primary = themeState.primary;

    return FutureBuilder<_TafsirSectionsData>(
      future: _sectionsFuture,
      builder: (context, snapshot) {
        if (_sectionsFuture == null) {
          return const SizedBox.shrink();
        }

        final data = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : _cachedSectionsData;

        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          _cachedSectionsData = snapshot.data;
        }

        if (snapshot.connectionState != ConnectionState.done && data == null) {
          return Center(child: CircularProgressIndicator(color: primary));
        }

        if (data == null) {
          return Center(
            child: Text(appLocalizations.tafsirNotAvailable(widget.ayahKey)),
          );
        }

        final surahNum = int.parse(widget.ayahKey.split(":").first);
        final ayahNum = int.parse(widget.ayahKey.split(":").last);
        final ayahRef = UiL10n.fmt(
          context,
          "سورة {surah} - آية {verse}",
          {
            "surah": getSurahName(context, surahInfoModel.id),
            "verse": ayahNum.toString(),
          },
        );

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
            // Ayah Hero Card
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white12
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        ayahRef,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ),
                  ),
                  const Gap(12),
                  BlocBuilder<QuranViewCubit, QuranViewState>(
                    builder: (context, state) {
                      final qSettings = context.watch<QuranSettingsCubit>().state;
                      final bool isIndopak =
                          state.quranScriptType == QuranScriptType.indopak;
                      String rawText;
                      String fontFamily;
                      if (isIndopak) {
                        final words = QuranScriptFunction.getWordListOfAyah(
                          QuranScriptType.indopak,
                          surahNum.toString(),
                          ayahNum.toString(),
                        );
                        if (words.isNotEmpty) {
                          rawText = words.join(" ");
                          fontFamily = "IndopakNastaleeq";
                        } else {
                          rawText = qcf.getVerse(
                            surahNum,
                            ayahNum,
                            verseEndSymbol: false,
                          );
                          fontFamily = TafsirView._standardUthmaniFont;
                        }
                      } else {
                        rawText = qcf.getVerse(
                          surahNum,
                          ayahNum,
                          verseEndSymbol: false,
                        );
                        fontFamily = TafsirView._standardUthmaniFont;
                      }
                      final text = TafsirView.sanitizeAyahText(rawText);
                      final double ayahFontSize =
                          qSettings.fontSize.clamp(24.0, 48.0);

                      return Text(
                        text,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: fontFamily,
                          fontFamilyFallback: TafsirView._arabicFontFallback,
                          fontSize: ayahFontSize,
                          color: isDark ? Colors.white : Colors.black87,
                          height: 1.9,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            if (data.surahNamingHtml != null &&
                data.surahNamingHtml!.trim().isNotEmpty) ...[
              const Gap(12),
              _sectionCard(
                cardColor: cardColor,
                title: UiL10n.t(context, "تسمية السورة"),
                html: data.surahNamingHtml!,
                shareTitle: UiL10n.t(context, "تسمية السورة"),
              ),
            ],

            if (data.surahObjectivesHtml != null &&
                data.surahObjectivesHtml!.trim().isNotEmpty) ...[
              const Gap(12),
              _sectionCard(
                cardColor: cardColor,
                title: UiL10n.t(context, "مقاصد السورة"),
                html: data.surahObjectivesHtml!,
                shareTitle: UiL10n.t(context, "مقاصد السورة"),
              ),
            ],

            const Gap(12),
            if (_selectedTab == 0)
              _sectionCard(
                cardColor: cardColor,
                title: tafsirBookList.isNotEmpty
                    ? tafsirBookList.first.name
                    : UiL10n.t(context, "التفسير"),
                html: _removeBasmala(data.ayahTafsirHtml ?? ""),
                shareTitle: UiL10n.t(context, "التفسير"),
              ),

            if (_selectedTab == 1) ...[
              if (data.eerabWords != null && data.eerabWords!.words.isNotEmpty)
                for (final w in data.eerabWords!.words)
                  _wordInfoCard(
                    cardColor: cardColor,
                    word: w.word,
                    content: w.content,
                    title: UiL10n.t(context, "الإعراب"),
                    hasKhilaf: w.hasKhilaf,
                  ),
              if (data.eerabWords == null || data.eerabWords!.words.isEmpty)
                if (data.ayahTafsirHtml != null &&
                    data.ayahTafsirHtml!.isNotEmpty)
                  _sectionCard(
                    cardColor: cardColor,
                    title: UiL10n.t(context, "إعراب القرآن (الدعاس)"),
                    html: data.ayahTafsirHtml!,
                    shareTitle: UiL10n.t(context, "الإعراب"),
                  ),
              if ((data.eerabWords == null || data.eerabWords!.words.isEmpty) &&
                  (data.ayahTafsirHtml == null || data.ayahTafsirHtml!.isEmpty))
                Builder(
                  builder: (context) {
                    final downloaded =
                        _wordInfoRepo.isKindDownloaded(WordInfoKind.eerab);
                    return _emptyResourceCard(
                      cardColor: cardColor,
                      showDownloadButton: !downloaded,
                      message: downloaded
                          ? (UiL10n.zhEnabled
                              ? "已下载的资料中无此节的语法解析记录。"
                              : "لا توجد بيانات إعراب مسجّلة لهذه الآية في الموارد المحملة.")
                          : UiL10n.t(
                              context,
                              "لا توجد بيانات إعراب لهذه الآية. حمّل الإعراب من الموارد.",
                            ),
                    );
                  },
                ),
            ],

            if (_selectedTab == 2) ...[
              if (data.tasreefWords != null &&
                  data.tasreefWords!.words.isNotEmpty)
                for (final w in data.tasreefWords!.words)
                  _wordInfoCard(
                    cardColor: cardColor,
                    word: w.word,
                    content: w.content,
                    title: UiL10n.t(context, "الصرف"),
                    hasKhilaf: w.hasKhilaf,
                  ),
              if (data.tasreefWords == null || data.tasreefWords!.words.isEmpty)
                Builder(
                  builder: (context) {
                    final downloaded =
                        _wordInfoRepo.isKindDownloaded(WordInfoKind.tasreef);
                    return _emptyResourceCard(
                      cardColor: cardColor,
                      showDownloadButton: !downloaded,
                      message: downloaded
                          ? (UiL10n.zhEnabled
                              ? "已下载的资料中无此节的词法形态记录。"
                              : "لا توجد بيانات صرف مسجّلة لهذه الآية في الموارد المحملة.")
                          : UiL10n.t(
                              context,
                              "لا توجد بيانات صرف لهذه الآية. حمّل الصرف من الموارد.",
                            ),
                    );
                  },
                ),
            ],

            if (_selectedTab == 3) ...[
              if (data.qiraatWords != null &&
                  data.qiraatWords!.words.isNotEmpty)
                for (final w in data.qiraatWords!.words)
                  _wordInfoCard(
                    cardColor: cardColor,
                    word: w.word,
                    content: w.content,
                    title: UiL10n.t(context, "القراءات"),
                    hasKhilaf: w.hasKhilaf,
                  ),
              if (data.qiraatWords == null || data.qiraatWords!.words.isEmpty)
                Builder(
                  builder: (context) {
                    final downloaded = _wordInfoRepo
                        .isKindDownloaded(WordInfoKind.recitations);
                    return _emptyResourceCard(
                      cardColor: cardColor,
                      showDownloadButton: !downloaded,
                      message: downloaded
                          ? (UiL10n.zhEnabled
                              ? "已下载的资料中无此节的诵读读法记录。"
                              : "لا توجد بيانات قراءات مسجّلة لهذه الآية في الموارد المحملة.")
                          : UiL10n.t(
                              context,
                              "لا توجد بيانات قراءات لهذه الآية. حمّل القراءات من الموارد.",
                            ),
                    );
                  },
                ),
            ],

            if (_selectedTab == 4) ...[
              if (data.mutashabihatEntries != null &&
                  data.mutashabihatEntries!.isNotEmpty) ...[
                Builder(
                  builder: (context) {
                    final allItems =
                        TafsirView.extractRelatedMutashabihatItems(
                      data.mutashabihatEntries!,
                      currentAyahKey: widget.ayahKey,
                    );
                    if (allItems.isNotEmpty) {
                      final strictItems =
                          allItems.where((e) => e.isStrict).toList();
                      final showFilter =
                          data.hasMutashabihatStrictMeta || strictItems.isNotEmpty;
                      final visibleItems =
                          showFilter && _mutashabihatStrictOnly
                              ? strictItems
                              : allItems;
                      final headerColor =
                          isDark ? Colors.white60 : Colors.black54;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showFilter) ...[
                            _mutashabihatFilterBar(
                              allCount: allItems.length,
                              strictCount: strictItems.length,
                              cardColor: cardColor,
                              isDark: isDark,
                              primary: primary,
                            ),
                            const Gap(12),
                          ] else
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                              child: Text(
                                UiL10n.zhEnabled
                                    ? "与本节相似的经文（共 ${allItems.length} 处）"
                                    : "الآيات المتشابهة مع هذه الآية (${allItems.length})",
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: headerColor,
                                ),
                              ),
                            ),
                          if (visibleItems.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 24,
                              ),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white12
                                      : Colors.black.withValues(alpha: 0.06),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    UiL10n.zhEnabled
                                        ? "本节无经典易混经文，有 ${allItems.length} 处广义相似经文。"
                                        : "لا توجد متشابهات لفظية رئيسية، وهناك ${allItems.length} آية مشابهة.",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: "NotoSans",
                                      fontSize: 13.5,
                                      height: 1.6,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                  ),
                                  const Gap(12),
                                  TextButton(
                                    onPressed: () =>
                                        _setMutashabihatStrictOnly(false),
                                    child: Text(
                                      UiL10n.zhEnabled
                                          ? "查看全部相似"
                                          : "عرض الكل",
                                      style: TextStyle(
                                        fontFamily: "NotoSans",
                                        fontWeight: FontWeight.w700,
                                        color: primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (final item in visibleItems)
                              _similarAyahCard(
                                cardColor: cardColor,
                                ayahKey: item.ayahKey,
                                showStrictBadge: showFilter &&
                                    !_mutashabihatStrictOnly &&
                                    item.isStrict,
                              ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final entry in data.mutashabihatEntries!)
                          _mutashabihatCard(cardColor: cardColor, entry: entry),
                      ],
                    );
                  },
                ),
              ],
              if (data.mutashabihatEntries == null ||
                  data.mutashabihatEntries!.isEmpty)
                Builder(
                  builder: (context) {
                    final hasDownloaded = QuranMutashabihatFunction
                        .getDownloadedMutashabihatBooks()
                        .isNotEmpty;
                    return _emptyResourceCard(
                      cardColor: cardColor,
                      showDownloadButton: !hasDownloaded,
                      message: hasDownloaded
                          ? UiL10n.t(
                              context,
                              "لا توجد متشابهات مسجّلة لهذه الآية في الكتب المحملة.",
                            )
                          : UiL10n.t(
                              context,
                              "حمّل كتب المتشابهات من الموارد لعرض بيانات هذه الآية.",
                            ),
                    );
                  },
                ),
            ],
          ],
        );
      },
    );
  }

  Future<_TafsirSectionsData> _loadSections({
    required String surahIntroAyahKey,
    required String namingTitle,
    required String objectivesTitle,
  }) async {
    final TafsirBookModel? tafsirBook =
        tafsirBookList.isEmpty ? null : tafsirBookList.first;

    final String? surahIntroTafsirHtml =
        tafsirBook == null || _selectedTab != 0
            ? null
            : await QuranTafsirFunction.getResolvedTafsirTextForBook(
                tafsirBook,
                surahIntroAyahKey,
              );

    String? ayahTafsirHtml;
    QiraatAyahWords? eerabWords;
    QiraatAyahWords? tasreefWords;
    QiraatAyahWords? qiraatWords;
    List<Map<String, dynamic>>? mutashabihatEntries;
    bool hasMutashabihatStrictMeta = false;

    final surahNum = int.tryParse(widget.ayahKey.split(":").first) ?? 1;
    final ayahNum = int.tryParse(widget.ayahKey.split(":").last) ?? 1;

    if (_selectedTab == 0) {
      if (tafsirBook != null) {
        ayahTafsirHtml = await QuranTafsirFunction.getResolvedTafsirTextForBook(
          tafsirBook,
          widget.ayahKey,
        );
      }
    } else if (_selectedTab == 1) {
      await _wordInfoRepo.ensureKindBundledInstalled(WordInfoKind.eerab);
      if (_wordInfoRepo.isKindDownloaded(WordInfoKind.eerab)) {
        eerabWords = await _wordInfoRepo.getAyahWords(
          kind: WordInfoKind.eerab,
          surahNumber: surahNum,
          ayahNumber: ayahNum,
        );
      }
      ayahTafsirHtml ??= await QuranIrabFunction.getIrabText(widget.ayahKey);
    } else if (_selectedTab == 2) {
      await _wordInfoRepo.ensureKindBundledInstalled(WordInfoKind.tasreef);
      if (_wordInfoRepo.isKindDownloaded(WordInfoKind.tasreef)) {
        tasreefWords = await _wordInfoRepo.getAyahWords(
          kind: WordInfoKind.tasreef,
          surahNumber: surahNum,
          ayahNumber: ayahNum,
        );
      }
    } else if (_selectedTab == 3) {
      await _wordInfoRepo.ensureKindBundledInstalled(WordInfoKind.recitations);
      if (_wordInfoRepo.isKindDownloaded(WordInfoKind.recitations)) {
        qiraatWords = await _wordInfoRepo.getAyahWords(
          kind: WordInfoKind.recitations,
          surahNumber: surahNum,
          ayahNumber: ayahNum,
        );
      }
    } else if (_selectedTab == 4) {
      if (widget.mutashabihatLoader != null) {
        final loaded = await widget.mutashabihatLoader!(widget.ayahKey);
        hasMutashabihatStrictMeta = loaded.hasStrictMeta;
        if (loaded.entries != null && loaded.entries!.isNotEmpty) {
          mutashabihatEntries = List<Map<String, dynamic>>.from(loaded.entries!);
        }
      } else {
        var books =
            await QuranMutashabihatFunction.getMutashabihatSelections() ?? [];
        if (books.isEmpty) {
          books = QuranMutashabihatFunction.getDownloadedMutashabihatBooks();
        }
        if (books.isNotEmpty) {
          final preferred = books.firstWhere(
            (b) => b.fullPath.endsWith("similar_ayah.json.txt"),
            orElse: () => books.first,
          );
          hasMutashabihatStrictMeta =
              await QuranMutashabihatFunction.ensureSimilarAyahStrictSchema(
            preferred,
          );
          final data = await QuranMutashabihatFunction.getMutashabihatForAyah(
            preferred,
            widget.ayahKey,
          );
          if (data != null && data.isNotEmpty) {
            mutashabihatEntries = List<Map<String, dynamic>>.from(data);
          }
        }
      }
    }

    return _TafsirSectionsData(
      surahNamingHtml: _extractSectionHtml(surahIntroTafsirHtml, namingTitle),
      surahObjectivesHtml:
          _extractSectionHtml(surahIntroTafsirHtml, objectivesTitle),
      ayahTafsirHtml: ayahTafsirHtml,
      eerabWords: eerabWords,
      tasreefWords: tasreefWords,
      qiraatWords: qiraatWords,
      mutashabihatEntries: mutashabihatEntries,
      hasMutashabihatStrictMeta: hasMutashabihatStrictMeta,
    );
  }

  String? _extractSectionHtml(String? html, String title) {
    if (html == null || html.trim().isEmpty) return null;

    final pattern = RegExp(
      "<h3>\\s*${RegExp.escape(title)}\\s*<\\/h3>([\\s\\S]*?)(?=<h3>|\$)",
      caseSensitive: false,
    );
    final match = pattern.firstMatch(html);
    if (match == null) return null;

    final content = match.group(1);
    if (content == null) return null;
    return content.trim();
  }

  static bool _containsArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);
  static bool _containsChinese(String s) => RegExp(r'[\u4E00-\u9FFF]').hasMatch(s);

  Widget _sectionCard({
    required Color cardColor,
    required String title,
    required String html,
    required String shareTitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeState = context.read<ThemeCubit>().state;
    final primary = themeState.primary;
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const Gap(8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: UiL10n.t(context, "مشاركة"),
                  onPressed: () async {
                    final buffer = StringBuffer()
                      ..writeln(shareTitle)
                      ..writeln()
                      ..writeln(_stripHtml(html));
                    await SharePlus.instance.share(
                      ShareParams(text: buffer.toString(), subject: shareTitle),
                    );
                  },
                  icon: Icon(
                    Icons.share_rounded,
                    size: 20,
                    color: primary,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color:
                isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.05),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
            child: BlocBuilder<QuranViewCubit, QuranViewState>(
              builder: (context, state) {
                final qSettings = context.watch<QuranSettingsCubit>().state;
                final double tafsirBaseFontSize =
                    (qSettings.fontSize * 15.0 / 23.0)
                        .clamp(14.0, 28.0)
                        .toDouble();
                final bool isZh = _containsChinese(html);
                final normalizedHtml = TafsirView.normalizeTafsirText(html);
                final processedHtml = _wrapBracketsWithQuranStyle(
                  normalizedHtml,
                  primary,
                  isDark: isDark,
                );
                return Directionality(
                  textDirection: isZh ? TextDirection.ltr : TextDirection.rtl,
                  child: Html(
                    data: processedHtml.isEmpty
                        ? "<p>${appLocalizations.tafsirNotAvailable(widget.ayahKey)}</p>"
                        : processedHtml,
                    style: {
                      "*": Style(
                        padding: HtmlPaddings.zero,
                        margin: Margins.zero,
                        fontFamily: isZh ? "NotoSans" : null,
                        fontSize: FontSize(tafsirBaseFontSize),
                        lineHeight: const LineHeight(1.8),
                        textAlign: TextAlign.start,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      "p": Style(textAlign: TextAlign.start),
                      ".quran-ayah": Style(
                        fontFamily: TafsirView._standardUthmaniFont,
                        fontFamilyFallback: TafsirView._arabicFontFallback,
                        fontSize: FontSize(tafsirBaseFontSize + 2),
                        color: isDark ? primary : const Color(0xFF9E7C0A),
                        fontWeight: FontWeight.w500,
                      ),
                      ".bracket-accent": Style(
                        fontFamily: isZh ? "NotoSans" : null,
                        color: isDark
                            ? const Color(0xFFCD853F)
                            : const Color(0xFF8B5E3C),
                        fontWeight: FontWeight.w700,
                      ),
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Wraps text inside brackets with styled spans:
  /// - ﴿...﴾ / ﴁ...ﴂ → Uthmani font + primary color (Quran ayah)
  /// - {...} containing Arabic → Uthmani font + golden yellow
  /// - {...} without Arabic (e.g. Chinese) → NotoSans warm accent
  /// - [...] → warm amber accent
  String _wrapBracketsWithQuranStyle(
    String html,
    Color primaryColor, {
    bool isDark = false,
  }) {
    if (html.trim().isEmpty) return html;

    final curlyHex = isDark ? '#E6B422' : '#9E7C0A';
    final squareHex = isDark ? '#CD853F' : '#8B5E3C';
    final quranHex = isDark
        ? '#${primaryColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}'
        : curlyHex;

    final quranPattern = RegExp(r'[﴿ﴁ][\s\S]*?[﴾ﴂ]', unicode: true);
    var result = html.replaceAllMapped(quranPattern, (match) {
      return '<span class="quran-ayah" style="color:$quranHex">${match.group(0)}</span>';
    });

    final curlyPattern = RegExp(r'\{[^\}]+\}');
    result = result.replaceAllMapped(curlyPattern, (match) {
      final token = match.group(0)!;
      if (_containsArabic(token)) {
        return '<span class="quran-ayah" style="color:$curlyHex">$token</span>';
      }
      return '<span class="bracket-accent" style="color:$squareHex;font-weight:700">$token</span>';
    });

    final squarePattern = RegExp(r'\[[^\]]+\]');
    result = result.replaceAllMapped(squarePattern, (match) {
      return '<span class="bracket-accent" style="color:$squareHex;font-weight:700">${match.group(0)}</span>';
    });

    return result;
  }

  String _removeBasmala(String input) {
    return input
        .replaceAll("بِسْمِ اللهِ الرَّحْمَنِ الرَّحِيمِ", "")
        .replaceAll("بسم الله الرحمن الرحيم", "")
        .trim();
  }

  String? _getPreviousAyahKey(String ayahKey) {
    final parts = ayahKey.split(":");
    if (parts.length != 2) return null;
    final surah = int.tryParse(parts.first);
    final ayah = int.tryParse(parts.last);
    if (surah == null || ayah == null) return null;

    if (ayah > 1) return "$surah:${ayah - 1}";
    if (surah <= 1) return null;
    final prevSurah = surah - 1;
    final lastAyah = quranAyahCount[prevSurah - 1];
    return "$prevSurah:$lastAyah";
  }

  String? _getNextAyahKey(String ayahKey) {
    final parts = ayahKey.split(":");
    if (parts.length != 2) return null;
    final surah = int.tryParse(parts.first);
    final ayah = int.tryParse(parts.last);
    if (surah == null || ayah == null) return null;

    final maxAyah = quranAyahCount[surah - 1];
    if (ayah < maxAyah) return "$surah:${ayah + 1}";
    if (surah >= 114) return null;
    return "${surah + 1}:1";
  }

  String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r"<[^>]*>"), "")
        .replaceAll("&nbsp;", " ")
        .replaceAll("&amp;", "&")
        .replaceAll("&quot;", '"')
        .replaceAll("&#39;", "'")
        .replaceAll(RegExp(r"\s+"), " ")
        .trim();
  }

  Widget _emptyResourceCard({
    required Color cardColor,
    required String message,
    bool showDownloadButton = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.read<ThemeCubit>().state.primary;
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.12 : 0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: 28,
              color: primary.withValues(alpha: 0.65),
            ),
          ),
          const Gap(12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white54 : Colors.black54,
              height: 1.7,
            ),
          ),
          if (showDownloadButton) ...[
            const Gap(14),
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => QuranResourcesView(
                      initTab: switch (_selectedTab) {
                        0 => 1,
                        1 || 2 || 3 => 2,
                        4 => 3,
                        _ => 0,
                      },
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(
                UiL10n.t(context, "تحميل الموارد"),
                style: const TextStyle(
                  fontFamily: "NotoSans",
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: primary.withValues(alpha: isDark ? 0.15 : 0.10),
                foregroundColor: primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _setMutashabihatStrictOnly(bool value) {
    if (_mutashabihatStrictOnly == value) return;
    setState(() => _mutashabihatStrictOnly = value);
    if (Hive.isBoxOpen("user")) {
      Hive.box("user").put("mutashabihat_filter_strict_only", value);
    }
  }

  Widget _mutashabihatFilterBar({
    required int allCount,
    required int strictCount,
    required Color cardColor,
    required bool isDark,
    required Color primary,
  }) {
    final border = isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08);
    final inactiveText = isDark ? Colors.white60 : Colors.black54;

    Widget buildPill({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected ? primary : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? Colors.white : inactiveText,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Row(
        children: [
          buildPill(
            label: UiL10n.zhEnabled
                ? "全部相似 ($allCount)"
                : "الكل ($allCount)",
            selected: !_mutashabihatStrictOnly,
            onTap: () => _setMutashabihatStrictOnly(false),
          ),
          buildPill(
            label: UiL10n.zhEnabled
                ? "精选易混 ($strictCount)"
                : "المتشابهات ($strictCount)",
            selected: _mutashabihatStrictOnly,
            onTap: () => _setMutashabihatStrictOnly(true),
          ),
        ],
      ),
    );
  }
}

class MutashabihatRelatedItem {
  final String ayahKey;
  final bool isStrict;

  const MutashabihatRelatedItem({
    required this.ayahKey,
    this.isStrict = false,
  });
}

class _TafsirSectionsData {
  final String? surahNamingHtml;
  final String? surahObjectivesHtml;
  final String? ayahTafsirHtml;
  final QiraatAyahWords? eerabWords;
  final QiraatAyahWords? tasreefWords;
  final QiraatAyahWords? qiraatWords;
  final List<Map<String, dynamic>>? mutashabihatEntries;
  final bool hasMutashabihatStrictMeta;

  const _TafsirSectionsData({
    required this.surahNamingHtml,
    required this.surahObjectivesHtml,
    required this.ayahTafsirHtml,
    this.eerabWords,
    this.tasreefWords,
    this.qiraatWords,
    this.mutashabihatEntries,
    this.hasMutashabihatStrictMeta = false,
  });
}

extension _WordInfoCard on _TafsirViewState {
  Widget _wordInfoCard({
    required Color cardColor,
    required String word,
    required String content,
    required String title,
    bool hasKhilaf = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.read<ThemeCubit>().state.primary;
    final isZh = _TafsirViewState._containsChinese(content);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 8),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    word,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: context
                          .watch<QuranSettingsCubit>()
                          .state
                          .fontFamily
                          .flutterFontFamily,
                      fontFamilyFallback: TafsirView._arabicFontFallback,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
                if (hasKhilaf) ...[
                  const Gap(8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      UiL10n.t(context, 'خلاف'),
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: UiL10n.t(context, "مشاركة"),
                  onPressed: () async {
                    final buffer = StringBuffer()
                      ..writeln('$title: $word')
                      ..writeln()
                      ..writeln(content);
                    await SharePlus.instance.share(
                      ShareParams(text: buffer.toString(), subject: title),
                    );
                  },
                  icon: Icon(Icons.share_rounded, size: 20, color: primary),
                ),
              ],
            ),
          ),
          if (content.isNotEmpty) ...[
            Divider(
              height: 1,
              color: isDark
                  ? Colors.white12
                  : Colors.black.withValues(alpha: 0.05),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 16),
              child: Text(
                content,
                textDirection: isZh ? TextDirection.ltr : TextDirection.rtl,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: isZh ? "NotoSans" : null,
                  fontSize: 15,
                  height: 1.8,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

extension _MutashabihatCard on _TafsirViewState {
  Widget _similarAyahCard({
    required Color cardColor,
    required String ayahKey,
    bool showStrictBadge = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.read<ThemeCubit>().state.primary;
    final label = TafsirView.formatAyahRef(ayahKey);
    final parts = ayahKey.split(":");
    final surahNum = int.tryParse(parts[0]) ?? 1;
    final ayahNum = int.tryParse(parts.length > 1 ? parts[1] : "1") ?? 1;

    String verseText = "";
    if (surahNum >= 1 &&
        surahNum <= 114 &&
        ayahNum >= 1 &&
        ayahNum <= quranAyahCount[surahNum - 1]) {
      try {
        verseText = TafsirView.sanitizeAyahText(
          qcf.getVerse(surahNum, ayahNum, verseEndSymbol: false),
        );
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TafsirView(
                  ayahKey: ayahKey,
                  initialTab: 0,
                ),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 16,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const Gap(8),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                          if (showStrictBadge) ...[
                            const Gap(6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(
                                  alpha: isDark ? 0.20 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                UiL10n.zhEnabled ? "易混" : "مهم",
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(
                      UiL10n.zhEnabled ? "查看" : "عرض",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const Gap(2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: primary,
                    ),
                  ],
                ),
              ),
              if (verseText.isNotEmpty) ...[
                Divider(
                  height: 1,
                  color: isDark
                      ? Colors.white12
                      : Colors.black.withValues(alpha: 0.05),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
                  child: Text(
                    verseText,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: TafsirView._standardUthmaniFont,
                      fontFamilyFallback: TafsirView._arabicFontFallback,
                      fontSize: 18,
                      height: 1.9,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _mutashabihatCard({
    required Color cardColor,
    required Map<String, dynamic> entry,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = context.read<ThemeCubit>().state.primary;
    final text =
        entry['text']?.toString() ?? entry['ayah_text']?.toString() ?? '';
    final rawSurah =
        entry['surah']?.toString() ?? entry['surah_name']?.toString() ?? '';
    final keyMatch = RegExp(r"(\d+:\d+)").firstMatch(rawSurah);
    final surah = keyMatch != null
        ? TafsirView.formatAyahRef(keyMatch.group(1)!)
        : rawSurah;
    final muts = entry['muts'];
    final mutsDisplay = <String>[];
    if (muts is List) {
      for (final m in muts) {
        if (m is Map) {
          final key = m['ayah_key']?.toString();
          if (key != null && key.isNotEmpty) {
            mutsDisplay.add(TafsirView.formatAyahRef(key));
          }
        }
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const Gap(8),
                Expanded(
                  child: Text(
                    surah.isNotEmpty ? surah : UiL10n.t(context, 'متشابهات'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: UiL10n.t(context, "مشاركة"),
                  onPressed: () async {
                    await SharePlus.instance.share(
                      ShareParams(
                        text: text.isNotEmpty
                            ? text
                            : surah.isNotEmpty
                                ? surah
                                : UiL10n.t(context, 'متشابهات'),
                        subject: UiL10n.t(context, 'متشابهات'),
                      ),
                    );
                  },
                  icon: Icon(Icons.share_rounded, size: 20, color: primary),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color:
                isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.05),
          ),
          if (text.isNotEmpty)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                16,
                14,
                16,
                mutsDisplay.isNotEmpty ? 10.0 : 16.0,
              ),
              child: Text(
                TafsirView.sanitizeAyahText(text),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TafsirView._standardUthmaniFont,
                  fontFamilyFallback: TafsirView._arabicFontFallback,
                  fontSize: 18,
                  height: 1.9,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ),
          if (mutsDisplay.isNotEmpty)
            Container(
              margin: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                mutsDisplay.join(" · "),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

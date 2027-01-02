import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:al_furkan/src/resources/quran_resources/meta/meta_data_surah.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/quran_resources/models/tafsir_book_model.dart";
import "package:al_furkan/src/utils/quran_resources/quran_tafsir_function.dart";
import "package:al_furkan/src/screen/quran_script_view/cubit/ayah_by_ayah_in_scroll_info_cubit.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_state.dart";
import "package:al_furkan/src/screen/surah_list_view/model/surah_info_model.dart";
import "package:al_furkan/src/screen/tafsir_view/tafsir_view.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/widget/history/cubit/quran_history_cubit.dart";
import "package:al_furkan/src/widget/quran_script/model/script_info.dart";
import "package:al_furkan/src/widget/quran_script/script_processor.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;
import "package:visibility_detector/visibility_detector.dart";

final Map<String, Future<String?>> _defaultTafsirFutureCache =
    <String, Future<String?>>{};
final Map<String, String?> _defaultTafsirTextCache = <String, String?>{};
final Map<String, String> _defaultTafsirBookNameCache = <String, String>{};

/// Parses tafsir text and builds a RichText widget where:
/// - ﴿...﴾ / \uFD01...\uFD02 -> Uthmani font + primary color (Quran ayah)
/// - {...} -> Uthmani font + golden yellow (curly brackets)
/// - [...] -> warm amber (square brackets)
Widget _buildTafsirRichText(
  String rawText,
  Color baseColor,
  ThemeState themeState, {
  bool isDark = false,
  String quranFontFamily = "KFGQPC-Uthmanic-HAFS-Regular",
}) {
  final text = rawText
      .replaceAll(RegExp(r"</p>\s*<p[^>]*>", caseSensitive: false), "\n")
      .replaceAll(RegExp(r"<br\s*/?>", caseSensitive: false), "\n")
      .replaceAll(RegExp(r"<[^>]*>"), "")
      .replaceAll("&nbsp;", " ")
      .replaceAll("&amp;", "&")
      .replaceAll("&quot;", '"')
      .replaceAll("&#39;", "'")
      .replaceAll("\u2022", "·")
      .trim();
  // {} -> golden yellow, [] -> warm amber
  final curlyColor = isDark ? const Color(0xFFE6B422) : const Color(0xFF9E7C0A);
  final squareColor = isDark ? const Color(0xFFCD853F) : const Color(0xFF8B5E3C);
  final quranColor = isDark ? themeState.primary : curlyColor;
  final baseTextStyle = TextStyle(
    fontSize: 16,
    height: 1.9,
    fontWeight: FontWeight.w600,
    color: baseColor,
  );

  // Collect all bracket matches with their kind
  final quranPattern = RegExp(
    r'[\uFD3E\uFD3F\uFD01][\s\S]*?[\uFD3E\uFD3F\uFD02]',
    unicode: true,
  );
  final curlyPattern = RegExp(r'\{[^\}]+\}');
  final squarePattern = RegExp(r'\[[^\]]+\]');

  final allMatches = <({int start, int end, String text, _TafsirBracketKind kind})>[];

  for (final m in quranPattern.allMatches(text)) {
    allMatches.add((start: m.start, end: m.end, text: m.group(0)!, kind: _TafsirBracketKind.quran));
  }
  for (final m in curlyPattern.allMatches(text)) {
    final overlaps = allMatches.any((e) => m.start < e.end && m.end > e.start);
    if (!overlaps) allMatches.add((start: m.start, end: m.end, text: m.group(0)!, kind: _TafsirBracketKind.curly));
  }
  for (final m in squarePattern.allMatches(text)) {
    final overlaps = allMatches.any((e) => m.start < e.end && m.end > e.start);
    if (!overlaps) allMatches.add((start: m.start, end: m.end, text: m.group(0)!, kind: _TafsirBracketKind.square));
  }
  allMatches.sort((a, b) => a.start.compareTo(b.start));

  final isArabicText = _hasArabicWithoutCjk(text);
  final textDir = isArabicText ? TextDirection.rtl : UiL10n.rtlStatic();
  final textAlign = isArabicText ? TextAlign.right : TextAlign.start;

  if (allMatches.isEmpty) {
    return RichText(
      textDirection: textDir,
      textAlign: textAlign,
      text: TextSpan(text: text, style: baseTextStyle),
    );
  }

  final spans = <TextSpan>[];
  int lastEnd = 0;

  for (final match in allMatches) {
    if (match.start > lastEnd) {
      final before = text.substring(lastEnd, match.start);
      if (before.isNotEmpty) spans.add(TextSpan(text: before, style: baseTextStyle));
    }

    switch (match.kind) {
      case _TafsirBracketKind.quran:
        spans.add(TextSpan(
          text: match.text,
          style: TextStyle(
            fontSize: 16.5,
            height: 1.9,
            fontWeight: FontWeight.w500,
            fontFamily: quranFontFamily,
            fontFamilyFallback: const ["Amiri-Regular", "AlQuranNeov5x1"],
            color: quranColor,
          ),
        ));
      case _TafsirBracketKind.curly:
        spans.add(TextSpan(
          text: match.text,
          style: TextStyle(
            fontSize: 16,
            height: 1.9,
            fontWeight: FontWeight.w500,
            fontFamily: quranFontFamily,
            fontFamilyFallback: const ["Amiri-Regular", "AlQuranNeov5x1"],
            color: curlyColor,
          ),
        ));
      case _TafsirBracketKind.square:
        spans.add(TextSpan(
          text: match.text,
          style: baseTextStyle.copyWith(color: squareColor, fontWeight: FontWeight.w700),
        ));
    }
    lastEnd = match.end;
  }

  if (lastEnd < text.length) {
    final remaining = text.substring(lastEnd);
    if (remaining.isNotEmpty) spans.add(TextSpan(text: remaining, style: baseTextStyle));
  }

  return RichText(
    textDirection: textDir,
    textAlign: textAlign,
    text: TextSpan(children: spans),
  );
}

bool _hasArabicWithoutCjk(String text) {
  final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  final hasCjk = RegExp(r'[\u4E00-\u9FFF]').hasMatch(text);
  return hasArabic && !hasCjk;
}

enum _TafsirBracketKind { quran, curly, square }

Widget getAyahByAyahTafsirCard({
  dynamic key,
  required String ayahKey,
  required BuildContext context,
  bool showTopOptions = true,
  bool keepMargin = true,
}) {
  final l10n = AppLocalizations.of(context);
  final surahNumber = int.parse(ayahKey.split(":")[0]);
  final ayahNumber = int.parse(ayahKey.split(":")[1]);
  final surahInfoModel = SurahInfoModel.fromMap(metaDataSurah["$surahNumber"]!);
  final bool showSurahBanner = ayahNumber == 1;

  String? sanitizeTafsirTextLocal(String? text) {
    if (text == null) return null;
    var t = text;
    t = t.replaceAll(RegExp(r"```[\s\S]*?```"), "");
    t = t.replaceAll(RegExp(r"<[^>]*>"), " ");
    t = t.replaceAll("&nbsp;", " ");
    t = t.replaceAll("&quot;", '"');
    t = t.replaceAll("&amp;", "&");
    t = t.replaceAll(RegExp(r"\s+"), " ").trim();
    return t;
  }

  Future<String?> cachedLoadDefaultTafsir(String key) {
    final cached = _defaultTafsirTextCache[key];
    if (cached != null && cached.trim().isNotEmpty) {
      return Future.value(cached);
    }

    return _defaultTafsirFutureCache.putIfAbsent(key, () async {
      final selected = await QuranTafsirFunction.getTafsirSelections() ?? [];
      if (selected.isEmpty) return null;

      TafsirBookModel? book;
      for (final b in selected) {
        if (b.name.contains("السعدي")) {
          book = b;
          break;
        }
      }
      for (final b in selected) {
        if (book != null) break;
        if (b.name.contains("الميسر")) {
          book = b;
          break;
        }
      }
      book ??= selected.first;

      _defaultTafsirBookNameCache[key] = book.name;
      final t = await QuranTafsirFunction.getResolvedTafsirTextForBook(
        book,
        key,
      );
      final sanitized = sanitizeTafsirTextLocal(t);
      _defaultTafsirTextCache[key] = sanitized;
      return sanitized;
    });
  }

  return BlocBuilder<ThemeCubit, ThemeState>(
    builder: (context, themeState) {
      return BlocBuilder<QuranViewCubit, QuranViewState>(
        buildWhen: (previous, current) => current != previous,
        builder: (context, quranViewState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final bg = isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF7F1E6);
          final card = isDark
              ? const Color(0xFF252525)
              : const Color(0xFFEFE3D2);
          final onBg = isDark ? Colors.white : const Color(0xFF1B1B1B);

          final qcfTheme = qcf.QcfThemeData.sepia().copyWith(
            pageBackgroundColor: bg,
            headerBackgroundColor: card,
            headerTextColor: onBg,
            verseTextColor: onBg,
            verseNumberColor: onBg,
          );

          return VisibilityDetector(
            key: Key("tafsir_$ayahKey"),
            onVisibilityChanged: (info) {
              if (!context.mounted) return;
              context.read<QuranHistoryCubit>().addHistory(ayahKey: ayahKey);
              try {
                context.read<AyahByAyahInScrollInfoCubit>().setData(
                  surahInfoModel: surahInfoModel,
                  dropdownAyahKey: ayahKey,
                );
              } catch (_) {}
            },
            child: Container(
              width: MediaQuery.of(context).size.width,
              key: key,
              margin: keepMargin
                  ? const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 12,
                      bottom: 12,
                    )
                  : null,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Directionality(
                textDirection: UiL10n.rtl(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    if (showSurahBanner) ...[
                      Center(
                        child: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.92,
                          child: Transform.scale(
                            scale: 1.05,
                            child: qcf.HeaderWidget(
                              suraNumber: surahNumber,
                              theme: qcfTheme,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Center(
                      child: ScriptProcessor(
                        scriptInfo: ScriptInfo(
                          surahNumber: surahNumber,
                          ayahNumber: ayahNumber,
                          quranScriptType: quranViewState.quranScriptType,
                          showWordHighlights: false,
                          skipWordTap: false,
                          textAlign: TextAlign.center,
                          textStyle: TextStyle(
                            fontSize: context
                                .watch<QuranSettingsCubit>()
                                .state
                                .fontSize
                                .clamp(24.0, 52.0),
                            height: 2.05,
                            color: onBg,
                          ),
                        ),
                        themeState: themeState,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _defaultTafsirBookNameCache[ayahKey] ?? UiL10n.t(context, "التفسير"),
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: onBg.withValues(alpha: 0.70),
                              ),
                            ),
                          ),
                          // Share tafsir
                          GestureDetector(
                            onTap: () {
                              final text = _defaultTafsirTextCache[ayahKey];
                              if (text != null && text.isNotEmpty) {
                                Clipboard.setData(ClipboardData(text: text));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(UiL10n.t(context, "تم نسخ التفسير")),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.share_outlined,
                                size: 18,
                                color: onBg.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // More options
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => TafsirView(ayahKey: ayahKey),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                                color: onBg.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 18,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: FutureBuilder<String?>(
                          future: cachedLoadDefaultTafsir(ayahKey),
                          builder: (context, snapshot) {
                            final t = snapshot.data?.trim();
                            if (t == null || t.isEmpty) {
                              return Text(
                                l10n.tafsirNotAvailable(ayahKey),
                                textDirection: UiL10n.rtl(context),
                                textAlign: TextAlign.center,
                                style: const TextStyle(height: 1.7),
                              );
                            }
                            return _buildTafsirRichText(
                              t,
                              onBg,
                              themeState,
                              isDark: isDark,
                              quranFontFamily: "KFGQPC-Uthmanic-HAFS-Regular",
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

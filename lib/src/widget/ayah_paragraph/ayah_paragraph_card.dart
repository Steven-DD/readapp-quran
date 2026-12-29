import "package:al_furkan/src/core/audio/services/idrisium_audio_tracker.dart";
import "package:al_furkan/src/core/unified_quran_settings/cubit/quran_settings_cubit.dart";
import "package:al_furkan/src/resources/quran_resources/models/translation_book_model.dart";
import "package:al_furkan/src/screen/quran_reader/widgets/ayah_options_sheet.dart";
import "package:al_furkan/src/screen/quran_script_view/cubit/ayah_to_highlight.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_cubit.dart";
import "package:al_furkan/src/screen/settings/cubit/quran_script_view_state.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/utils/number_localization.dart";
import "package:al_furkan/src/utils/quran_resources/get_translation.dart";
import "package:al_furkan/src/utils/quran_resources/quran_script_function.dart";
import "package:al_furkan/src/widget/quran_script/model/script_info.dart";
import "package:flutter/gestures.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:gap/gap.dart";

String _arabicIndicDigits(int number) {
  const String digits = "٠١٢٣٤٥٦٧٨٩";
  return number
      .toString()
      .split("")
      .map((String c) => digits[int.parse(c)])
      .join();
}

/// Renders a block of consecutive ayahs as one flowing Arabic paragraph with
/// ornate end-of-ayah markers, followed by one merged translation paragraph
/// per selected translation book. Used by the paragraph reading mode.
class AyahParagraphCard extends StatefulWidget {
  final List<String> ayahKeys;
  final ThemeState themeState;

  const AyahParagraphCard({
    super.key,
    required this.ayahKeys,
    required this.themeState,
  });

  @override
  State<AyahParagraphCard> createState() => _AyahParagraphCardState();
}

class _AyahParagraphCardState extends State<AyahParagraphCard> {
  final List<TapGestureRecognizer> _recognizers = [];
  final Map<String, String> _plainTextCache = {};

  String _plainAyahText(
    QuranScriptType scriptType,
    int surahNumber,
    int ayahNumber,
  ) {
    final String key = "$surahNumber:$ayahNumber";
    return _plainTextCache.putIfAbsent(key, () {
      return QuranScriptFunction.getWordListOfAyah(
        scriptType,
        surahNumber.toString(),
        ayahNumber.toString(),
      )
          .join(" ")
          .replaceAll(RegExp(r"<[^>]+>"), "")
          .replaceAll(RegExp(r"\s+"), " ")
          .trim();
    });
  }

  (int, int) _splitKey(String ayahKey) {
    final List<String> parts = ayahKey.split(":");
    return (int.parse(parts.first), int.parse(parts.last));
  }

  @override
  void dispose() {
    for (final TapGestureRecognizer recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final QuranViewState quranViewState = context.watch<QuranViewCubit>().state;
    final String quranFontFamily = context
        .read<QuranSettingsCubit>()
        .state
        .fontFamily
        .flutterFontFamily;
    final Color background = isDark ? const Color(0xFF1E2121) : Colors.white;
    final Color border = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final Color onSurface = isDark ? Colors.white : Colors.black87;
    final Color secondary = isDark ? Colors.white70 : Colors.black54;

    return Container(
      width: MediaQuery.of(context).size.width,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      margin: const EdgeInsets.only(left: 12, right: 12, bottom: 20),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FutureBuilder<List<List<TranslationOfAyah>>>(
        future: Future.wait(
          widget.ayahKeys.map((String ayahKey) => getTranslation(ayahKey)),
        ),
        builder: (
          BuildContext context,
          AsyncSnapshot<List<List<TranslationOfAyah>>> snapshot,
        ) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildArabicParagraph(quranViewState, quranFontFamily),
              if (!quranViewState.hideTranslation) ...[
                const Gap(14),
                if (snapshot.connectionState != ConnectionState.done ||
                    !snapshot.hasData)
                  Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: widget.themeState.primary,
                      ),
                    ),
                  )
                else
                  ..._buildTranslationParagraphs(
                    snapshot.data!,
                    onSurface,
                    secondary,
                    quranViewState.translationFontSize,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildArabicParagraph(
    QuranViewState quranViewState,
    String quranFontFamily,
  ) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color highlightColor = context
        .watch<QuranSettingsCubit>()
        .state
        .highlightColor;
    final Set<String> keysInCard = widget.ayahKeys.toSet();

    return BlocBuilder<AudioAyahHighlightCubit, AudioAyahHighlightState>(
      buildWhen: (previous, current) =>
          previous.activeAyahKey != current.activeAyahKey &&
          (keysInCard.contains(previous.activeAyahKey) ||
              keysInCard.contains(current.activeAyahKey)),
      builder: (context, audioHighlight) {
        return BlocBuilder<AyahToHighlight, String?>(
          buildWhen: (previous, current) =>
              previous != current &&
              (keysInCard.contains(previous) || keysInCard.contains(current)),
          builder: (context, manualHighlight) {
            final String? effectiveHighlight =
                audioHighlight.activeAyahKey ?? manualHighlight;
            final List<InlineSpan> spans = <InlineSpan>[];
            for (final String ayahKey in widget.ayahKeys) {
              final (int surahNumber, int ayahNumber) = _splitKey(ayahKey);
              final String ayahText = _plainAyahText(
                quranViewState.quranScriptType,
                surahNumber,
                ayahNumber,
              );
              final bool isHighlighted = effectiveHighlight == ayahKey;
              final TextStyle? hlStyle = isHighlighted
                  ? TextStyle(
                      backgroundColor: highlightColor.withValues(
                        alpha: isDark ? 0.26 : 0.22,
                      ),
                    )
                  : null;

              final TapGestureRecognizer recognizer = TapGestureRecognizer()
                ..onTap = () {
                  AyahOptionsSheet.show(
                    context: context,
                    ayahKey: ayahKey,
                    ayahText: ayahText,
                  );
                };
              _recognizers.add(recognizer);

              spans.add(
                TextSpan(
                  text: "$ayahText ",
                  style: hlStyle,
                  recognizer: recognizer,
                ),
              );
              spans.add(
                TextSpan(
                  text: "﴿${_arabicIndicDigits(ayahNumber)}﴾ ",
                  style: TextStyle(
                    color: widget.themeState.primary,
                    fontSize: (quranViewState.fontSize - 3).clamp(12.0, 60.0),
                    backgroundColor: hlStyle?.backgroundColor,
                  ),
                ),
              );
            }

            return Directionality(
              textDirection: TextDirection.rtl,
              child: Text.rich(
                TextSpan(
                  children: spans,
                  style: TextStyle(
                    fontFamily: quranFontFamily,
                    fontSize: quranViewState.fontSize,
                    height: quranViewState.lineHeight,
                  ),
                ),
                textAlign: TextAlign.justify,
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildTranslationParagraphs(
    List<List<TranslationOfAyah>> perAyahTranslations,
    Color onSurface,
    Color secondary,
    double translationFontSize,
  ) {
    final Map<String, List<String>> byBook = <String, List<String>>{};
    final Map<String, String> bookNames = <String, String>{};

    for (int i = 0; i < perAyahTranslations.length; i++) {
      for (final TranslationOfAyah translation in perAyahTranslations[i]) {
        final TranslationBookModel? book = translation.bookInfo;
        final String key = book == null
            ? "?"
            : "${book.language}::${book.fileName}";
        bookNames.putIfAbsent(key, () => book == null ? "" : book.name);
        byBook
            .putIfAbsent(key, () => <String>[])
            .add(translation.translation?["t"]?.toString() ?? "");
      }
    }

    final List<Widget> widgets = <Widget>[];
    for (final MapEntry<String, List<String>> entry in byBook.entries) {
      final List<InlineSpan> spans = <InlineSpan>[];
      for (int i = 0; i < entry.value.length; i++) {
        final (_, int ayahNumber) = _splitKey(widget.ayahKeys[i]);
        spans
          ..add(
            TextSpan(
              text: "${localizedNumber(context, ayahNumber)} ",
              style: TextStyle(
                color: widget.themeState.primary,
                fontSize: translationFontSize - 3,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
          ..add(
            TextSpan(
              text: "${entry.value[i].trim()} ",
              style: TextStyle(color: onSurface),
            ),
          );
      }
      widgets
        ..add(
          Text(
            bookNames[entry.key] ?? "",
            style: TextStyle(
              color: secondary,
              fontSize: translationFontSize - 4,
              fontWeight: FontWeight.w600,
            ),
          ),
        )
        ..add(const Gap(4))
        ..add(Text.rich(TextSpan(children: spans), textAlign: TextAlign.justify))
        ..add(const Gap(14));
    }
    if (widgets.isNotEmpty) widgets.removeLast();
    return widgets;
  }
}

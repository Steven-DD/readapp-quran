import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/utils/number_localization.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";

/// Options sheet that appears when long pressing on an Ayah.
/// Contains: Share, Listen, Listen Range, View Tafsir/Library, Words Pronunciation.
class AyahOptionsSheet extends StatelessWidget {
  final String ayahKey;
  final String ayahText;
  final VoidCallback? onShareAsImage;
  final VoidCallback? onShareWithTafsir;
  final VoidCallback? onViewTafsir;
  final VoidCallback? onWordsPronunciation;
  final VoidCallback? onListen;
  final Future<void> Function()? onListenRange;
  final VoidCallback? onCopy;
  final VoidCallback? onShareAsText;

  const AyahOptionsSheet({
    super.key,
    required this.ayahKey,
    required this.ayahText,
    this.onShareAsImage,
    this.onShareWithTafsir,
    this.onViewTafsir,
    this.onWordsPronunciation,
    this.onListen,
    this.onListenRange,
    this.onCopy,
    this.onShareAsText,
  });

  /// Show the options sheet as a modal bottom sheet.
  static Future<void> show({
    required BuildContext context,
    required String ayahKey,
    required String ayahText,
    VoidCallback? onShareAsImage,
    VoidCallback? onShareWithTafsir,
    VoidCallback? onViewTafsir,
    VoidCallback? onWordsPronunciation,
    VoidCallback? onListen,
    Future<void> Function()? onListenRange,
    VoidCallback? onCopy,
    VoidCallback? onShareAsText,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => AyahOptionsSheet(
        ayahKey: ayahKey,
        ayahText: ayahText,
        onShareAsImage: onShareAsImage,
        onShareWithTafsir: onShareWithTafsir,
        onViewTafsir: onViewTafsir,
        onWordsPronunciation: onWordsPronunciation,
        onListen: onListen,
        onListenRange: onListenRange,
        onCopy: onCopy,
        onShareAsText: onShareAsText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeState = context.read<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final parts = ayahKey.split(":");
    final surahNum = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final verseNum = parts.length == 2 ? int.tryParse(parts[1]) : null;

    final titleSurah = surahNum == null
        ? (parts.isNotEmpty ? parts[0] : "")
        : getSurahName(context, surahNum);
    final titleVerse = verseNum == null
        ? (parts.length == 2 ? parts[1] : "")
        : localizedNumber(context, verseNum);
    final titleText =
        "${titleSurah.isEmpty ? "" : titleSurah}: ${titleVerse.isEmpty ? "" : titleVerse}"
            .trim();

    final bg = isDark ? const Color(0xFF1A1A1A) : const Color(0xFFEDE4D4);
    final card = isDark ? const Color(0xFF252525) : const Color(0xFFF5EBE0);
    final onBg = isDark ? Colors.white : const Color(0xFF1B1B1B);
    final dividerColor =
        isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06);
    final subtitleColor = onBg.withValues(alpha: 0.55);
    final green = themeState.primary;

    return Directionality(
      textDirection: UiL10n.rtl(context),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(22),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white24
                        : Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        Navigator.pop(context);
                        onShareAsImage?.call();
                      },
                      icon: Icon(
                        Icons.share_outlined,
                        color: subtitleColor,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        titleText,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: UiL10n.rtl(context) == TextDirection.rtl
                              ? "Uthmanic"
                              : "NotoSans",
                          fontSize: 20,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: onBg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(height: 1, color: dividerColor),
                const SizedBox(height: 12),
                _MenuGroup(
                  cardColor: card,
                  dividerColor: dividerColor,
                  children: [
                    _MenuItem(
                      title: UiL10n.t(context, "تلاوة"),
                      trailing: const Icon(Icons.play_arrow_rounded),
                      trailingColor: green,
                      onBg: onBg,
                      subtitleColor: subtitleColor,
                      onTap: onListen == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onListen?.call();
                            },
                    ),
                    _MenuItem(
                      title: UiL10n.t(context, "تشغيل إلى..."),
                      trailing: const Icon(Icons.playlist_play_rounded),
                      trailingColor: green,
                      onBg: onBg,
                      subtitleColor: subtitleColor,
                      onTap: onListenRange == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onListenRange?.call();
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _MenuGroup(
                  cardColor: card,
                  dividerColor: dividerColor,
                  children: [
                    _MenuItem(
                      title: UiL10n.t(context, "المكتبة"),
                      subtitle: UiL10n.t(context, "التفسير ومعاني الكلمات"),
                      trailing: const Icon(Icons.menu_book_outlined),
                      trailingColor: green,
                      onBg: onBg,
                      subtitleColor: subtitleColor,
                      onTap: onViewTafsir == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onViewTafsir?.call();
                            },
                    ),
                    _MenuItem(
                      title: UiL10n.t(context, "نطق الكلمات"),
                      subtitle: UiL10n.t(
                        context,
                        "عرض كلمات الآية وتشغيل نطق كل كلمة",
                      ),
                      trailing: const Icon(Icons.record_voice_over_outlined),
                      trailingColor: green,
                      onBg: onBg,
                      subtitleColor: subtitleColor,
                      onTap: onWordsPronunciation == null
                          ? null
                          : () {
                              Navigator.pop(context);
                              onWordsPronunciation?.call();
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SafeArea(
                  top: false,
                  child: SizedBox(
                    height: MediaQuery.of(context).padding.bottom > 0 ? 0 : 8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuGroup extends StatelessWidget {
  final List<Widget> children;
  final Color cardColor;
  final Color dividerColor;

  const _MenuGroup({
    required this.children,
    required this.cardColor,
    this.dividerColor = const Color(0x10000000),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _withDividers(children),
      ),
    );
  }

  List<Widget> _withDividers(List<Widget> items) {
    if (items.length <= 1) return items;
    final out = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      out.add(items[i]);
      if (i != items.length - 1) {
        out.add(
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            color: dividerColor,
          ),
        );
      }
    }
    return out;
  }
}

class _MenuItem extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget trailing;
  final Color trailingColor;
  final Color onBg;
  final Color subtitleColor;
  final VoidCallback? onTap;

  const _MenuItem({
    required this.title,
    this.subtitle,
    required this.trailing,
    required this.trailingColor,
    required this.onBg,
    required this.subtitleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: onBg,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconTheme(
              data: IconThemeData(color: trailingColor, size: 22),
              child: trailing,
            ),
          ],
        ),
      ),
    );
  }
}

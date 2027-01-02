import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/resources/quran_resources/quran_pages_info.dart";
import "package:al_furkan/src/utils/basic_functions.dart";
import "package:flutter/widgets.dart";
import "package:qcf_quran/qcf_quran.dart" as qcf;

enum KhatmaDivisionMode {
  juz,
  pages;

  String get storageKey => this == KhatmaDivisionMode.juz ? "juz" : "pages";

  static KhatmaDivisionMode fromStorageKey(dynamic raw) {
    if (raw == "juz") return KhatmaDivisionMode.juz;
    return KhatmaDivisionMode.pages;
  }
}

class KhatmaDayTask {
  final int dayNumber;
  final int totalDays;
  final KhatmaDivisionMode mode;
  final String startAyahKey;
  final String endAyahKey;
  final int startPage;
  final int endPage;
  final int? startQuarterIndex;
  final int? endQuarterIndex;

  const KhatmaDayTask({
    required this.dayNumber,
    required this.totalDays,
    required this.mode,
    required this.startAyahKey,
    required this.endAyahKey,
    required this.startPage,
    required this.endPage,
    this.startQuarterIndex,
    this.endQuarterIndex,
  });
}

class KhatmaPlanCalculator {
  static const int totalPages = 604;
  static const int totalQuarters = 240;

  static int clampDays(int days, KhatmaDivisionMode mode) {
    final maxDays = mode == KhatmaDivisionMode.juz ? totalQuarters : totalPages;
    return days.clamp(1, maxDays);
  }

  static KhatmaDayTask taskForDay({
    required int dayIndex,
    required int totalDays,
    required KhatmaDivisionMode mode,
  }) {
    final d = clampDays(totalDays, mode);
    final idx = dayIndex.clamp(0, d - 1);

    if (mode == KhatmaDivisionMode.juz) {
      final startQ = idx * totalQuarters ~/ d;
      final endQExcl = ((idx + 1) * totalQuarters ~/ d).clamp(
        startQ + 1,
        totalQuarters,
      );
      final startEntry = qcf.quarters[startQ] as Map;
      final startSurah = (startEntry["surah"] as int?) ?? 1;
      final startAyah = (startEntry["ayah"] as int?) ?? 1;
      final startKey = "$startSurah:$startAyah";

      String endKey;
      if (endQExcl >= totalQuarters) {
        endKey = "114:6";
      } else {
        final nextEntry = qcf.quarters[endQExcl] as Map;
        final nextSurah = (nextEntry["surah"] as int?) ?? 114;
        final nextAyah = (nextEntry["ayah"] as int?) ?? 6;
        final nextAbs = convertKeyToAyahNumber("$nextSurah:$nextAyah");
        if (nextAbs != null && nextAbs > 1) {
          endKey = convertAyahNumberToKey(nextAbs - 1) ?? "114:6";
        } else {
          endKey = "114:6";
        }
      }

      final endParts = endKey.split(":");
      final endSurah = int.tryParse(endParts.first) ?? 114;
      final endAyah = int.tryParse(endParts.last) ?? 6;
      final startPage = qcf.getPageNumber(startSurah, startAyah);
      final endPage = qcf.getPageNumber(endSurah, endAyah);

      return KhatmaDayTask(
        dayNumber: idx + 1,
        totalDays: d,
        mode: mode,
        startAyahKey: startKey,
        endAyahKey: endKey,
        startPage: startPage,
        endPage: endPage < startPage ? startPage : endPage,
        startQuarterIndex: startQ,
        endQuarterIndex: endQExcl - 1,
      );
    }

    final startPage = (idx * totalPages ~/ d) + 1;
    final endPage = ((idx + 1) * totalPages ~/ d).clamp(startPage, totalPages);

    final startIdx = (startPage - 1).clamp(0, quranPagesInfo.length - 1);
    final endIdx = (endPage - 1).clamp(0, quranPagesInfo.length - 1);
    final startAbs = quranPagesInfo[startIdx]["s"] ?? 1;
    final endAbs = quranPagesInfo[endIdx]["e"] ?? 7;

    return KhatmaDayTask(
      dayNumber: idx + 1,
      totalDays: d,
      mode: mode,
      startAyahKey: convertAyahNumberToKey(startAbs) ?? "1:1",
      endAyahKey: convertAyahNumberToKey(endAbs) ?? "1:7",
      startPage: startPage,
      endPage: endPage,
    );
  }

  static int pagesReadThroughDay({
    required int completedDays,
    required int totalDays,
    required KhatmaDivisionMode mode,
  }) {
    if (completedDays <= 0) return 0;
    final d = clampDays(totalDays, mode);
    if (completedDays >= d) return totalPages;
    return taskForDay(
      dayIndex: completedDays - 1,
      totalDays: d,
      mode: mode,
    ).endPage;
  }

  static String formatPresetSubtitle({
    required int days,
    required KhatmaDivisionMode mode,
    required bool zh,
  }) {
    final d = clampDays(days, mode);
    if (mode == KhatmaDivisionMode.juz) {
      if (zh) {
        switch (d) {
          case 30:
            return "每日 1 卷 · 莱麦丹月常用";
          case 60:
            return "每日半卷（1 篇）· 轻松坚持";
          case 15:
            return "每日 2 卷 · 进阶节奏";
          case 7:
            return "每日约 4.3 卷 · 密集通读";
        }
        final avgJuz = 30 / d;
        if (avgJuz >= 1.0) {
          final formatted = avgJuz % 1 == 0
              ? avgJuz.toInt().toString()
              : avgJuz.toStringAsFixed(1);
          return "每日约 $formatted 卷 · 按卷边界划分";
        }
        final avgQuarters = (totalQuarters / d).toStringAsFixed(1);
        return "每日约 $avgQuarters 个四分之一篇";
      }
      switch (d) {
        case 30:
          return "جزء يومياً · مناسب لرمضان";
        case 60:
          return "نصف جزء يومياً · وتيرة هادئة";
        case 15:
          return "جزءان يومياً · وتيرة متقدمة";
        case 7:
          return "نحو 4.3 أجزاء يومياً · ختمة مكثفة";
      }
      final avgJuz = (30 / d).toStringAsFixed(1);
      return "نحو $avgJuz جزء يومياً";
    }

    if (zh) {
      switch (d) {
        case 30:
          return "每日约 20 页 · 604 页均分";
        case 60:
          return "每日约 10 页 · 节奏舒缓";
        case 15:
          return "每日约 40 页 · 半月完成";
        case 7:
          return "每日约 86 页 · 7 日完成";
      }
      final avgPages = (totalPages / d).round().clamp(1, totalPages);
      return "每日约 $avgPages 页 · 604 页均分";
    }
    final avgPages = (totalPages / d).round().clamp(1, totalPages);
    return "نحو $avgPages صفحة يومياً";
  }

  static String formatScopeBadge(KhatmaDayTask task, {required bool zh}) {
    if (task.mode == KhatmaDivisionMode.juz &&
        task.startQuarterIndex != null &&
        task.endQuarterIndex != null) {
      final startQ = task.startQuarterIndex!;
      final endQExcl = task.endQuarterIndex! + 1;
      final span = endQExcl - startQ;

      // Exact whole-juz alignment (1 juz = 8 quarters)
      if (startQ % 8 == 0 && endQExcl % 8 == 0) {
        final startJuz = (startQ ~/ 8) + 1;
        final endJuz = endQExcl ~/ 8;
        if (startJuz == endJuz) {
          return zh ? "第 $startJuz 卷" : "الجزء $startJuz";
        }
        return zh ? "第 $startJuz–$endJuz 卷" : "الأجزاء $startJuz–$endJuz";
      }

      // Exact half-juz alignment (1 hizb = 4 quarters)
      if (startQ % 4 == 0 && span == 4) {
        final juz = (startQ ~/ 8) + 1;
        final isFirstHalf = (startQ % 8) == 0;
        if (zh) {
          return isFirstHalf ? "第 $juz 卷上半卷" : "第 $juz 卷下半卷";
        }
        final hizb = (startQ ~/ 4) + 1;
        return "الحزب $hizb (الجزء $juz)";
      }
    }

    if (task.startPage == task.endPage) {
      return zh ? "第 ${task.startPage} 页" : "صفحة ${task.startPage}";
    }
    return zh
        ? "第 ${task.startPage}–${task.endPage} 页"
        : "صفحة ${task.startPage}–${task.endPage}";
  }

  static String formatAyahRef(
    BuildContext context,
    String ayahKey, {
    required bool zh,
  }) {
    final parts = ayahKey.split(":");
    final surah = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 1) : 1;
    final verse = parts.length == 2 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final rawName = getSurahName(context, surah);
    if (zh) {
      final surahTitle = rawName.endsWith("章") ? rawName : "$rawName章";
      return "$surahTitle · 第 $verse 节";
    }
    return "$rawName · آية $verse";
  }
}

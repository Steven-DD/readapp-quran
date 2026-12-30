import "package:al_furkan/src/utils/number_localization.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:hijri/hijri_calendar.dart";

String hijriDate(BuildContext context) {
  final hijriCalendar = HijriCalendar.now();
  if (UiL10n.zhEnabled) {
    return "伊历 ${hijriCalendar.hYear} 年 ${hijriCalendar.hMonth} 月 ${hijriCalendar.hDay} 日";
  }
  return "${localizedNumber(context, hijriCalendar.hDay)} ${hijriCalendar.longMonthName} ${localizedNumber(context, hijriCalendar.hYear)}";
}

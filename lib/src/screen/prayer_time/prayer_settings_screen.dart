import "package:adhan_dart/adhan_dart.dart" hide Prayer;
import "package:adhan_dart/adhan_dart.dart" as adhan;
import "package:al_furkan/src/core/notifications/wahy_notification_service.dart";
import "package:al_furkan/src/core/services/ayah_of_the_day_service.dart";
import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart";
import "package:al_furkan/src/screen/prayer_time/models/prayer_enum.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_extensions.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_functions/prayer_time_helper.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:gap/gap.dart";
import "package:hive_ce_flutter/hive_flutter.dart";

/// Dedicated Stitch-styled settings screen for prayer notifications,
/// calculation method, madhab, adhan minute adjustments, and iqamah offsets.
class PrayerSettingsScreen extends StatefulWidget {
  const PrayerSettingsScreen({super.key});

  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends State<PrayerSettingsScreen> {
  static const List<Prayer> _prayers = [
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  final _notifications = WahyNotificationService.instance;
  bool _notifEnabled = false;
  bool _syncing = false;
  int _leadMinutes = 0;
  Set<Prayer> _selectedAlerts = _prayers.toSet();
  Map<Prayer, int> _adjustments = {
    for (final p in _prayers) p: 0,
  };
  Map<Prayer, int> _iqamahTimes = {
    Prayer.fajr: 20,
    Prayer.dhuhr: 15,
    Prayer.asr: 15,
    Prayer.maghrib: 10,
    Prayer.isha: 20,
  };

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  void _loadPrefs() {
    final box = Hive.box("user");
    final adj = box.get("prayer_adjustments");
    if (adj is Map) {
      _adjustments = {
        for (final p in _prayers) p: (adj[p.name] as int?) ?? 0,
      };
    }
    final iqamah = box.get("iqamah_times");
    if (iqamah is Map) {
      _iqamahTimes = {
        for (final p in _prayers)
          p: (iqamah[p.name] as int?) ?? _iqamahTimes[p]!,
      };
    }
    _notifEnabled = _notifications.isPrayerEnabled();
    _leadMinutes = _notifications.getPrayerOffsetMinutes();
    _selectedAlerts = _notifications.getPrayerSelections();
  }

  Future<void> _saveAdjustments() async {
    final box = Hive.box("user");
    await box.put(
      "prayer_adjustments",
      {for (final p in _prayers) p.name: _adjustments[p]},
    );
    await box.put(
      "iqamah_times",
      {for (final p in _prayers) p.name: _iqamahTimes[p]},
    );
  }

  Future<void> _saveNotifPrefs() {
    return _notifications.savePrayerAlertPreferences(
      enabled: _notifEnabled,
      selectedPrayers: _selectedAlerts,
      minutesBefore: _leadMinutes,
    );
  }

  Future<void> _syncNotificationsIfLocated(
    LocationQiblaPrayerDataState state,
  ) async {
    if (!_notifEnabled || state.latLon == null) return;
    final method =
        state.calculationMethod?.method ?? CalculationMethod.muslimWorldLeague;
    final params = getCalculationParameters(fromLibraryEnum(method));
    params.madhab = state.madhab ?? Madhab.shafi;
    params.adjustments[adhan.Prayer.fajr] = _adjustments[Prayer.fajr] ?? 0;
    params.adjustments[adhan.Prayer.dhuhr] = _adjustments[Prayer.dhuhr] ?? 0;
    params.adjustments[adhan.Prayer.asr] = _adjustments[Prayer.asr] ?? 0;
    params.adjustments[adhan.Prayer.maghrib] = _adjustments[Prayer.maghrib] ?? 0;
    params.adjustments[adhan.Prayer.isha] = _adjustments[Prayer.isha] ?? 0;

    final now = DateTime.now();
    final coords = Coordinates(state.latLon!.latitude, state.latLon!.longitude);
    final today = PrayerTimes(
      date: now,
      coordinates: coords,
      calculationParameters: params,
      precision: true,
    );
    final tomorrow = PrayerTimes(
      date: now.add(const Duration(days: 1)),
      coordinates: coords,
      calculationParameters: params,
      precision: true,
    );

    final alerts = <Prayer, DateTime>{};
    final offset = Duration(minutes: _leadMinutes);
    for (final prayer in _prayers) {
      var when = (today.timeForCustomPrayer(prayer) ?? now).subtract(offset);
      if (!when.isAfter(now.add(const Duration(seconds: 30)))) {
        when = (tomorrow.timeForCustomPrayer(prayer) ?? now).subtract(offset);
      }
      alerts[prayer] = when;
    }

    setState(() => _syncing = true);
    try {
      await _notifications.schedulePrayerAlerts(
        alertTimes: alerts,
        selectedPrayers: _selectedAlerts,
        minutesBefore: _leadMinutes,
        locationLabel:
            "${state.latLon!.latitude.toStringAsFixed(2)},${state.latLon!.longitude.toStringAsFixed(2)}",
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final zh = UiL10n.zhEnabled;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textMain, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          zh ? "礼拜计算与提醒" : UiL10n.t(context, "إعدادات التنبيه والحساب"),
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
      ),
      body: BlocBuilder<LocationQiblaPrayerDataCubit,
          LocationQiblaPrayerDataState>(
        builder: (context, state) {
          final methodLabel = fromLibraryEnum(
            state.calculationMethod?.method ?? CalculationMethod.muslimWorldLeague,
          ).localizedName(context);
          final madhabLabel = UiL10n.t(
            context,
            (state.madhab ?? Madhab.shafi) == Madhab.shafi
                ? "المذهب الشافعي"
                : "المذهب الحنفي",
          );

          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              // ── Section 1: Prayer Alerts ──
              _sectionLabel(zh ? "礼拜提醒" : UiL10n.t(context, "تنبيهات الصلوات"), textSub),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _notifEnabled
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                          color: accent,
                          size: 22,
                        ),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                zh ? "启用五番拜提醒" : UiL10n.t(context, "تنبيهات الصلوات"),
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: textMain,
                                ),
                              ),
                              const Gap(2),
                              Text(
                                _syncing
                                    ? (zh ? "正在同步时刻..." : UiL10n.t(context, "جاري تحديث المواعيد..."))
                                    : _notifEnabled
                                        ? (zh ? "已开启，按以下规则推送" : UiL10n.t(context, "مفعلة"))
                                        : (zh ? "已关闭" : UiL10n.t(context, "معطلة")),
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
                          value: _notifEnabled,
                          onChanged: (value) async {
                            HapticFeedback.selectionClick();
                            setState(() => _notifEnabled = value);
                            await _saveNotifPrefs();
                            if (!value) {
                              await _notifications.cancelPrayerAlerts();
                            } else {
                              await _syncNotificationsIfLocated(state);
                            }
                          },
                        ),
                      ],
                    ),
                    if (_notifEnabled) ...[
                      const Gap(14),
                      Divider(height: 1, color: border),
                      const Gap(14),
                      Text(
                        zh ? "提醒时机" : UiL10n.t(context, "توقيت التنبيه"),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textSub,
                        ),
                      ),
                      const Gap(10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [0, 10, 20, 30].map((minutes) {
                          final selected = _leadMinutes == minutes;
                          final label = minutes == 0
                              ? (zh ? "准点" : UiL10n.t(context, "عند الوقت"))
                              : UiL10n.fmt(context, "قبل {mins} د", {"mins": minutes});
                          return ChoiceChip(
                            label: Text(label),
                            selected: selected,
                            selectedColor: accent.withValues(alpha: 0.16),
                            backgroundColor: bg,
                            side: BorderSide(
                              color: selected ? accent : border,
                            ),
                            labelStyle: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? accent : textMain,
                            ),
                            onSelected: (_) async {
                              HapticFeedback.selectionClick();
                              setState(() => _leadMinutes = minutes);
                              await _saveNotifPrefs();
                              await _syncNotificationsIfLocated(state);
                            },
                          );
                        }).toList(),
                      ),
                      const Gap(16),
                      Text(
                        zh ? "启用的礼拜" : UiL10n.t(context, "الصلوات المفعلة"),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textSub,
                        ),
                      ),
                      const Gap(10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _prayers.map((prayer) {
                          final selected = _selectedAlerts.contains(prayer);
                          return FilterChip(
                            label: Text(
                              PrayerTimeHelper.localizedPrayerName(context, prayer) ??
                                  prayer.name,
                            ),
                            selected: selected,
                            selectedColor: accent.withValues(alpha: 0.16),
                            backgroundColor: bg,
                            checkmarkColor: accent,
                            side: BorderSide(
                              color: selected ? accent : border,
                            ),
                            labelStyle: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? accent : textMain,
                            ),
                            onSelected: (_) async {
                              HapticFeedback.selectionClick();
                              final nextSet = Set<Prayer>.from(_selectedAlerts);
                              if (nextSet.contains(prayer)) {
                                if (nextSet.length > 1) nextSet.remove(prayer);
                              } else {
                                nextSet.add(prayer);
                              }
                              setState(() => _selectedAlerts = nextSet);
                              await _saveNotifPrefs();
                              await _syncNotificationsIfLocated(state);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),

              const Gap(24),

              // ── Section 2: Calculation Rules ──
              _sectionLabel(zh ? "计算规则" : UiL10n.t(context, "إعدادات الحساب"), textSub),
              Container(
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    _navRow(
                      icon: Icons.menu_book_outlined,
                      title: UiL10n.t(context, "المذهب الفقهي"),
                      value: madhabLabel,
                      accent: accent,
                      textMain: textMain,
                      textSub: textSub,
                      onTap: () => _showMadhabPicker(state, card, border, textMain, textSub, accent),
                    ),
                    Divider(height: 1, indent: 54, endIndent: 16, color: border),
                    _navRow(
                      icon: Icons.calculate_outlined,
                      title: UiL10n.t(context, "طريقة الحساب"),
                      value: methodLabel,
                      accent: accent,
                      textMain: textMain,
                      textSub: textSub,
                      onTap: () => _showMethodPicker(state, card, border, textMain, textSub, accent),
                    ),
                  ],
                ),
              ),

              const Gap(24),

              // ── Section 3: Adjustments & Iqamah ──
              _sectionLabel(zh ? "各拜微调与成拜间隔" : "التعديل ووقت الإقامة", textSub),
              Container(
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (int i = 0; i < _prayers.length; i++) ...[
                      _adjustmentRow(
                        prayer: _prayers[i],
                        state: state,
                        isDark: isDark,
                        card: card,
                        textMain: textMain,
                        textSub: textSub,
                        accent: accent,
                      ),
                      if (i < _prayers.length - 1)
                        Divider(height: 1, indent: 16, endIndent: 16, color: border),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionLabel(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _navRow({
    required IconData icon,
    required String title,
    required String value,
    required Color accent,
    required Color textMain,
    required Color textSub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 22),
            const Gap(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                  const Gap(2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12.5,
                      color: textSub,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: textSub, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _adjustmentRow({
    required Prayer prayer,
    required LocationQiblaPrayerDataState state,
    required bool isDark,
    required Color card,
    required Color textMain,
    required Color textSub,
    required Color accent,
  }) {
    final name = PrayerTimeHelper.localizedPrayerName(context, prayer) ?? prayer.name;
    final adj = _adjustments[prayer] ?? 0;
    final iqamah = _iqamahTimes[prayer] ?? 0;
    final adjLabel = adj == 0 ? "0 分钟" : "${adj > 0 ? '+' : ''}$adj 分钟";
    final iqamahLabel = UiL10n.zhEnabled ? "成拜 +$iqamah 分" : "+$iqamah د";

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
                const Gap(2),
                Text(
                  UiL10n.zhEnabled
                      ? "微调 $adjLabel · $iqamahLabel"
                      : "$adjLabel · $iqamahLabel",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12,
                    color: textSub,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: accent,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => _editValueDialog(
              title: UiL10n.zhEnabled ? "$name · 宣礼微调" : UiL10n.t(context, "تعديل وقت الأذان"),
              subtitle: UiL10n.t(context, "يمكنك تقديم أو تأخير الأذان بالدقائق ليتوافق مع المسجد."),
              initial: adj,
              allowNegative: true,
              card: card,
              textMain: textMain,
              textSub: textSub,
              accent: accent,
              onSaved: (val) async {
                setState(() => _adjustments[prayer] = val);
                await _saveAdjustments();
                await _syncNotificationsIfLocated(state);
              },
            ),
            child: Text(UiL10n.zhEnabled ? "微调" : UiL10n.t(context, "تعديل")),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: accent,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => _editValueDialog(
              title: UiL10n.zhEnabled ? "$name · 成拜间隔" : UiL10n.t(context, "وقت الإقامة"),
              subtitle: UiL10n.t(context, "كم دقيقة بين الأذان والإقامة؟"),
              initial: iqamah,
              allowNegative: false,
              card: card,
              textMain: textMain,
              textSub: textSub,
              accent: accent,
              onSaved: (val) async {
                setState(() => _iqamahTimes[prayer] = val);
                await _saveAdjustments();
              },
            ),
            child: Text(UiL10n.zhEnabled ? "成拜" : UiL10n.t(context, "الإقامة")),
          ),
        ],
      ),
    );
  }

  Future<void> _showMadhabPicker(
    LocationQiblaPrayerDataState state,
    Color card,
    Color border,
    Color textMain,
    Color textSub,
    Color accent,
  ) async {
    final result = await showModalBottomSheet<Madhab>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Gap(16),
              Text(
                UiL10n.t(context, "اختر المذهب الفقهي"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              const Gap(4),
              Text(
                UiL10n.t(context, "يؤثر على حساب وقت صلاة العصر"),
                style: TextStyle(fontFamily: "NotoSans", fontSize: 12.5, color: textSub),
              ),
              const Gap(16),
              for (final option in [
                (Madhab.shafi, UiL10n.t(context, "المذهب الشافعي"), UiL10n.t(context, "العصر عندما يصبح ظل الشيء مثله")),
                (Madhab.hanafi, UiL10n.t(context, "المذهب الحنفي"), UiL10n.t(context, "العصر عندما يصبح ظل الشيء مثليه")),
              ]) ...[
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: (state.madhab ?? Madhab.shafi) == option.$1
                          ? accent
                          : border,
                    ),
                  ),
                  title: Text(option.$2, style: TextStyle(fontFamily: "NotoSans", fontWeight: FontWeight.w600, color: textMain)),
                  subtitle: Text(option.$3, style: TextStyle(fontFamily: "NotoSans", fontSize: 12, color: textSub)),
                  trailing: (state.madhab ?? Madhab.shafi) == option.$1
                      ? Icon(Icons.check_circle_rounded, color: accent)
                      : Icon(Icons.circle_outlined, color: textSub),
                  onTap: () => Navigator.pop(ctx, option.$1),
                ),
                const Gap(10),
              ],
            ],
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      context.read<LocationQiblaPrayerDataCubit>().saveMadhab(result);
      await _syncNotificationsIfLocated(
        context.read<LocationQiblaPrayerDataCubit>().state,
      );
      AyahOfTheDayService.updateWidget(forceRefresh: true).catchError((_) {});
    }
  }

  Future<void> _showMethodPicker(
    LocationQiblaPrayerDataState state,
    Color card,
    Color border,
    Color textMain,
    Color textSub,
    Color accent,
  ) async {
    final currentMethod = fromLibraryEnum(
      state.calculationMethod?.method ?? CalculationMethod.muslimWorldLeague,
    );
    final result = await showModalBottomSheet<CalculationMethodEnum>(
      context: context,
      backgroundColor: card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Gap(16),
              Text(
                UiL10n.t(context, "اختر طريقة الحساب"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              const Gap(12),
              SizedBox(
                height: 380,
                child: ListView.separated(
                  itemCount: CalculationMethodEnum.values.length,
                  separatorBuilder: (_, _) => const Gap(8),
                  itemBuilder: (_, idx) {
                    final method = CalculationMethodEnum.values[idx];
                    final selected = method == currentMethod;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: selected ? accent : border),
                      ),
                      title: Text(
                        method.localizedName(context),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 14,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? accent : textMain,
                        ),
                      ),
                      trailing: selected
                          ? Icon(Icons.check_circle_rounded, color: accent)
                          : Icon(Icons.circle_outlined, color: textSub),
                      onTap: () => Navigator.pop(ctx, method),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      context.read<LocationQiblaPrayerDataCubit>().saveCalculationMethod(
            getCalculationParameters(result),
          );
      await _syncNotificationsIfLocated(
        context.read<LocationQiblaPrayerDataCubit>().state,
      );
      AyahOfTheDayService.updateWidget(forceRefresh: true).catchError((_) {});
    }
  }

  Future<void> _editValueDialog({
    required String title,
    required String subtitle,
    required int initial,
    required bool allowNegative,
    required Color card,
    required Color textMain,
    required Color textSub,
    required Color accent,
    required Future<void> Function(int) onSaved,
  }) async {
    int temp = initial;
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: card,
          title: Text(title, style: TextStyle(fontFamily: "NotoSans", fontSize: 17, fontWeight: FontWeight.w700, color: textMain)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(subtitle, style: TextStyle(fontFamily: "NotoSans", fontSize: 13, color: textSub)),
              const Gap(18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: (!allowNegative && temp <= 0)
                        ? null
                        : () => setDialogState(() => temp--),
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: accent,
                  ),
                  const Gap(12),
                  Text(
                    UiL10n.fmt(context, "{mins} دقيقة", {"mins": temp}),
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Gap(12),
                  IconButton(
                    onPressed: () => setDialogState(() => temp++),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: accent,
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(UiL10n.t(context, "إلغاء")),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: () => Navigator.pop(ctx, temp),
              child: Text(UiL10n.t(context, "حفظ")),
            ),
          ],
        ),
      ),
    );
    if (res != null && res != initial) {
      await onSaved(res);
    }
  }
}

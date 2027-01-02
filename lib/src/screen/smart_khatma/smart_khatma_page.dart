import "dart:math";

import "package:al_furkan/src/core/notifications/khatma_notification_service.dart";
import "package:al_furkan/src/resources/quran_resources/meaning_of_surah.dart";
import "package:al_furkan/src/screen/smart_khatma/khatma_plan_calculator.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:gap/gap.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:percent_indicator/percent_indicator.dart";

class SmartKhatmaPage extends StatefulWidget {
  final bool embeddedInSheet;

  const SmartKhatmaPage({
    super.key,
    this.embeddedInSheet = false,
  });

  @override
  State<SmartKhatmaPage> createState() => _SmartKhatmaPageState();
}

enum _KhatmaStep { empty, setup, pickStart, active, schedule }

class _SmartKhatmaPageState extends State<SmartKhatmaPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const String _boxName = "user";
  static const String _kEnabledKey = "smart_khatma_enabled";
  static const String _kPlanDaysKey = "smart_khatma_plan_days";
  static const String _kCurrentDayIndexKey = "smart_khatma_current_day_index";
  static const String _kStartedAtKey = "smart_khatma_started_at";
  static const String _kDivisionModeKey = "smart_khatma_division_mode";
  static const String _kReminderEnabledKey = "wahy_khatma_reminder_enabled";
  static const String _kReminderTimeKey = "wahy_khatma_reminder_time";

  static const List<int> _presetDays = <int>[30, 60, 15, 7];
  static const List<int> _quickCustomDays = <int>[10, 20, 45, 90];

  bool _enabled = false;
  int _planDays = 30;
  int _dayIndex = 0;
  KhatmaDivisionMode _activeMode = KhatmaDivisionMode.juz;

  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 7, minute: 0);

  _KhatmaStep _step = _KhatmaStep.empty;

  // Draft setup selections
  KhatmaDivisionMode _draftMode = KhatmaDivisionMode.juz;
  int _draftDays = 30;
  bool _isCustomDays = false;
  bool _pickStartManually = false;

  @override
  void initState() {
    super.initState();
    if (surahNameLocalization.isEmpty) {
      loadMetaSurah().then((_) {
        if (mounted) setState(() {});
      });
    }
    _load();
  }

  void _load() {
    final box = Hive.box(_boxName);
    final enabled = box.get(_kEnabledKey, defaultValue: false) == true;
    final rawMode = box.get(_kDivisionModeKey);
    final mode = KhatmaDivisionMode.fromStorageKey(rawMode);
    final rawDays = (box.get(_kPlanDaysKey, defaultValue: 30) as int?) ?? 30;
    final clampedDays = KhatmaPlanCalculator.clampDays(rawDays, mode);
    final rawIdx =
        (box.get(_kCurrentDayIndexKey, defaultValue: 0) as int?) ?? 0;

    final reminderEnabled =
        box.get(_kReminderEnabledKey, defaultValue: false) == true;
    final parsedTime = _parseTimeOfDay(box.get(_kReminderTimeKey));

    setState(() {
      _enabled = enabled;
      _activeMode = mode;
      _planDays = clampedDays;
      _dayIndex = rawIdx.clamp(0, clampedDays);
      _reminderEnabled = reminderEnabled;
      if (parsedTime != null) _reminderTime = parsedTime;
      _step = _enabled ? _KhatmaStep.active : _KhatmaStep.empty;
    });
  }

  Future<void> _startPlan({
    required int days,
    required KhatmaDivisionMode mode,
    int startDayIndex = 0,
  }) async {
    final box = Hive.box(_boxName);
    final clampedDays = KhatmaPlanCalculator.clampDays(days, mode);
    final clampedStart = startDayIndex.clamp(0, clampedDays - 1);

    await box.put(_kEnabledKey, true);
    await box.put(_kPlanDaysKey, clampedDays);
    await box.put(_kDivisionModeKey, mode.storageKey);
    await box.put(_kCurrentDayIndexKey, clampedStart);
    await box.put(_kStartedAtKey, DateTime.now().toIso8601String());

    _load();
  }

  Future<void> _markTodayDone() async {
    if (!_enabled || _dayIndex >= _planDays) return;
    HapticFeedback.lightImpact();
    final box = Hive.box(_boxName);
    final next = min(_planDays, _dayIndex + 1);
    await box.put(_kCurrentDayIndexKey, next);
    _load();
  }

  Future<void> _undoLastCheckIn() async {
    if (!_enabled || _dayIndex <= 0) return;
    HapticFeedback.selectionClick();
    final box = Hive.box(_boxName);
    await box.put(_kCurrentDayIndexKey, _dayIndex - 1);
    _load();
  }

  Future<void> _resetPlan() async {
    final box = Hive.box(_boxName);
    await box.put(_kEnabledKey, false);
    await box.delete(_kPlanDaysKey);
    await box.delete(_kCurrentDayIndexKey);
    await box.delete(_kStartedAtKey);
    await box.delete(_kDivisionModeKey);
    await KhatmaNotificationService.instance.cancelDailyReminder();
    await box.put(_kReminderEnabledKey, false);
    _load();
  }

  Future<void> _confirmResetPlan(BuildContext context, bool zh) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: UiL10n.rtl(context),
        child: AlertDialog(
          backgroundColor: card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            zh ? "重置通读计划" : UiL10n.t(context, "حذف الختمة"),
            style: TextStyle(
              fontFamily: "NotoSans",
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          content: Text(
            zh
                ? "确定要重置当前通读计划并清除已有进度吗？"
                : UiL10n.t(
                    context,
                    "هل أنت متأكد من حذف الختمة الحالية ومسح جميع بيانات تقدمك؟",
                  ),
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
                zh ? "取消" : UiL10n.t(context, "إلغاء"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  color: textSub,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                zh ? "确认重置" : UiL10n.t(context, "حذف"),
                style: const TextStyle(
                  fontFamily: "NotoSans",
                  color: Color(0xFFDC2626),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirm == true) {
      await _resetPlan();
    }
  }

  TimeOfDay? _parseTimeOfDay(dynamic raw) {
    if (raw is! String) return null;
    final parts = raw.split(":");
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hh = t.hour.toString().padLeft(2, "0");
    final mm = t.minute.toString().padLeft(2, "0");
    return "$hh:$mm";
  }

  Future<void> _setReminderEnabled(bool value) async {
    final box = Hive.box(_boxName);
    if (value) {
      final granted = await KhatmaNotificationService.instance
          .requestPermissionIfNeeded();
      if (!granted) {
        if (!mounted) return;
        setState(() => _reminderEnabled = false);
        await box.put(_kReminderEnabledKey, false);
        return;
      }
      await KhatmaNotificationService.instance.scheduleDailyReminder(
        time: _reminderTime,
      );
      await box.put(_kReminderEnabledKey, true);
      await box.put(_kReminderTimeKey, _formatTimeOfDay(_reminderTime));
      if (!mounted) return;
      setState(() => _reminderEnabled = true);
      return;
    }

    await KhatmaNotificationService.instance.cancelDailyReminder();
    await box.put(_kReminderEnabledKey, false);
    if (!mounted) return;
    setState(() => _reminderEnabled = false);
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
      builder: (ctx, child) {
        return Directionality(
          textDirection: UiL10n.rtl(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;

    final box = Hive.box(_boxName);
    if (!mounted) return;
    setState(() => _reminderTime = picked);
    await box.put(_kReminderTimeKey, _formatTimeOfDay(picked));

    if (_reminderEnabled) {
      await KhatmaNotificationService.instance.scheduleDailyReminder(
        time: picked,
      );
    }
  }

  void _openSetup() {
    setState(() {
      _draftMode = KhatmaDivisionMode.juz;
      _draftDays = 30;
      _isCustomDays = false;
      _pickStartManually = false;
      _step = _KhatmaStep.setup;
    });
  }

  void _setDraftMode(KhatmaDivisionMode mode) {
    if (_draftMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _draftMode = mode;
      _draftDays = KhatmaPlanCalculator.clampDays(_draftDays, mode);
    });
  }

  void _adjustCustomDays(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _draftDays =
          KhatmaPlanCalculator.clampDays(_draftDays + delta, _draftMode);
    });
  }

  String _presetTitle(int days, bool zh) {
    if (zh) {
      switch (days) {
        case 30:
          return "30 天 · 一月通读";
        case 60:
          return "60 天 · 两月通读";
        case 15:
          return "15 天 · 半月通读";
        case 7:
          return "7 天 · 一周通读";
        default:
          return "$days 天通读";
      }
    }
    switch (days) {
      case 30:
        return "30 يوماً · ختمة شهر";
      case 60:
        return "60 يوماً · ختمة شهرين";
      case 15:
        return "15 يوماً · نصف شهر";
      case 7:
        return "7 أيام · ختمة أسبوع";
      default:
        return "$days يوماً";
    }
  }

  String _modeLabel(KhatmaDivisionMode mode, bool zh) {
    if (mode == KhatmaDivisionMode.juz) {
      return zh ? "按卷划分" : "حسب الأجزاء";
    }
    return zh ? "按页均分" : "حسب الصفحات";
  }

  Widget _editorialCard({
    required Widget child,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      margin: margin,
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
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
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

  Widget _stepHeader({
    required String title,
    required VoidCallback onBack,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: textMain,
              size: 19,
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: textMain,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scopeBadge(String label, {Color? color}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final resolved = color ?? primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: resolved.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: "NotoSans",
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: resolved,
        ),
      ),
    );
  }

  Widget _buildEmpty(bool zh) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              Icons.auto_stories_outlined,
              size: 34,
              color: primary,
            ),
          ),
          const Gap(20),
          Text(
            zh ? "制定古兰经通读计划" : "خطّة لختم القرآن الكريم",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          const Gap(10),
          Text(
            zh
                ? "自由选择按卷或按页规划周期，每日按节奏跟进诵读，从容完成全经通读。"
                : "اختر التقسيم المناسب بالأجزاء أو الصفحات وتابع قراءتك اليومية بهدوء وانتظام.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 14.5,
              height: 1.65,
              color: textSub,
            ),
          ),
          const Gap(28),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _openSetup,
              child: Text(
                zh ? "新建通读计划" : "إنشاء خطة ختمة",
                style: const TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const Gap(40),
        ],
      ),
    );
  }

  Widget _buildSetup(bool zh) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final caption = _draftMode == KhatmaDivisionMode.juz
        ? (zh
            ? "严格对齐标准 30 卷 / 240 篇分界，每份从完整节首起止。"
            : "مقسم بدقة وفق الأجزاء الثلاثين والأرباع المعتمدة.")
        : (zh
            ? "将标准 604 页按所选天数均匀分配，每日页数基本一致。"
            : "تقسيم صفحات المصحف الـ 604 بالتساوي على عدد الأيام.");

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _stepHeader(
          title: zh ? "新建通读计划" : "إنشاء خطة ختمة",
          onBack: () => setState(
            () => _step = _enabled ? _KhatmaStep.active : _KhatmaStep.empty,
          ),
        ),
        _sectionLabel(zh ? "划分方式" : "طريقة التقسيم"),
        Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 0.8),
          ),
          child: Row(
            children: [
              for (final mode in KhatmaDivisionMode.values)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _setDraftMode(mode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _draftMode == mode ? card : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: _draftMode == mode
                            ? Border.all(
                                color: primary.withValues(alpha: 0.25),
                                width: 0.8,
                              )
                            : null,
                      ),
                      child: Text(
                        _modeLabel(mode, zh),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13.5,
                          fontWeight: _draftMode == mode
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _draftMode == mode ? primary : textSub,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
          child: Text(
            caption,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 12,
              height: 1.45,
              color: textSub,
            ),
          ),
        ),
        _sectionLabel(zh ? "通读周期" : "مدة الختمة"),
        _editorialCard(
          child: Column(
            children: [
              for (int i = 0; i < _presetDays.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.7,
                    indent: 48,
                    endIndent: 16,
                    color: border,
                  ),
                _buildPresetRow(
                  days: _presetDays[i],
                  recommended: _presetDays[i] == 30,
                  zh: zh,
                  primary: primary,
                  textMain: textMain,
                  textSub: textSub,
                ),
              ],
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _isCustomDays = true;
                    if (_presetDays.contains(_draftDays)) {
                      _draftDays = 45;
                    }
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                  child: Row(
                    children: [
                      Icon(
                        _isCustomDays
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 20,
                        color: _isCustomDays ? primary : textSub,
                      ),
                      const Gap(14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              zh ? "自定义天数" : "مدة مخصصة",
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            if (_isCustomDays) ...[
                              const SizedBox(height: 2),
                              Text(
                                KhatmaPlanCalculator.formatPresetSubtitle(
                                  days: _draftDays,
                                  mode: _draftMode,
                                  zh: zh,
                                ),
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 12,
                                  color: textSub,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_isCustomDays)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _stepperButton(
                            icon: Icons.remove_rounded,
                            onTap: () => _adjustCustomDays(-1),
                            border: border,
                            color: textMain,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              zh ? "$_draftDays 天" : "$_draftDays يوم",
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ),
                          _stepperButton(
                            icon: Icons.add_rounded,
                            onTap: () => _adjustCustomDays(1),
                            border: border,
                            color: textMain,
                          ),
                        ],
                      ),
                      const Gap(10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final q in _quickCustomDays)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(
                                  () => _draftDays =
                                      KhatmaPlanCalculator.clampDays(
                                    q,
                                    _draftMode,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _draftDays == q
                                      ? primary.withValues(
                                          alpha: isDark ? 0.20 : 0.12,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _draftDays == q ? primary : border,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  zh ? "$q 天" : "$q ي",
                                  style: TextStyle(
                                    fontFamily: "NotoSans",
                                    fontSize: 12,
                                    fontWeight: _draftDays == q
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: _draftDays == q ? primary : textSub,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _sectionLabel(zh ? "起始位置" : "نقطة البداية"),
        _editorialCard(
          child: Column(
            children: [
              _buildStartOptionRow(
                selected: !_pickStartManually,
                title: zh ? "从头开始" : "من بداية المصحف",
                subtitle: zh
                    ? "第 1 天 · 开端章 第 1 节"
                    : "اليوم 1 · الفاتحة آية 1",
                onTap: () => setState(() => _pickStartManually = false),
                primary: primary,
                textMain: textMain,
                textSub: textSub,
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              _buildStartOptionRow(
                selected: _pickStartManually,
                title: zh ? "从指定进度开始" : "البدء من يوم محدد",
                subtitle: zh
                    ? "从进度表中选择起始天数"
                    : "اختر اليوم الذي ترغب في البدء منه",
                onTap: () => setState(() => _pickStartManually = true),
                primary: primary,
                textMain: textMain,
                textSub: textSub,
              ),
            ],
          ),
        ),
        const Gap(24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () async {
              if (_pickStartManually) {
                setState(() => _step = _KhatmaStep.pickStart);
                return;
              }
              await _startPlan(
                days: _draftDays,
                mode: _draftMode,
                startDayIndex: 0,
              );
            },
            child: Text(
              _pickStartManually
                  ? (zh ? "选择起始进度" : "اختيار اليوم")
                  : (zh ? "开启通读计划" : "بدء الخطة"),
              style: const TextStyle(
                fontFamily: "NotoSans",
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresetRow({
    required int days,
    required bool recommended,
    required bool zh,
    required Color primary,
    required Color textMain,
    required Color textSub,
  }) {
    final selected = !_isCustomDays && _draftDays == days;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _isCustomDays = false;
          _draftDays = days;
        });
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected ? primary : textSub,
            ),
            const Gap(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _presetTitle(days, zh),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                      ),
                      if (recommended) ...[
                        const Gap(8),
                        _scopeBadge(zh ? "推荐" : "مقترح"),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    KhatmaPlanCalculator.formatPresetSubtitle(
                      days: days,
                      mode: _draftMode,
                      zh: zh,
                    ),
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12,
                      color: textSub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartOptionRow({
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color primary,
    required Color textMain,
    required Color textSub,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected ? primary : textSub,
            ),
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12,
                      color: textSub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color border,
    required Color color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border, width: 0.9),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }

  Widget _buildPickStart(bool zh) {
    final days = KhatmaPlanCalculator.clampDays(_draftDays, _draftMode);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _stepHeader(
            title: zh ? "选择起始进度" : "اختر اليوم الذي تبدأ منه",
            onBack: () => setState(() => _step = _KhatmaStep.setup),
          ),
        ),
        Expanded(
          child: _editorialCard(
            margin: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              16 + MediaQuery.of(context).padding.bottom,
            ),
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: days,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.7,
                indent: 16,
                endIndent: 16,
                color: border,
              ),
              itemBuilder: (ctx, idx) {
                final task = KhatmaPlanCalculator.taskForDay(
                  dayIndex: idx,
                  totalDays: days,
                  mode: _draftMode,
                );
                final startRef = KhatmaPlanCalculator.formatAyahRef(
                  ctx,
                  task.startAyahKey,
                  zh: zh,
                );
                final endRef = KhatmaPlanCalculator.formatAyahRef(
                  ctx,
                  task.endAyahKey,
                  zh: zh,
                );
                return InkWell(
                  onTap: () => _startPlan(
                    days: days,
                    mode: _draftMode,
                    startDayIndex: idx,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              zh ? "第 ${task.dayNumber} 天" : "اليوم ${task.dayNumber}",
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            const Spacer(),
                            _scopeBadge(
                              KhatmaPlanCalculator.formatScopeBadge(
                                task,
                                zh: zh,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          "$startRef → $endRef",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12.5,
                            color: textSub,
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
    );
  }

  Widget _buildActive(bool zh) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final isComplete = _dayIndex >= _planDays;
    final percentTotal = (_dayIndex / _planDays).clamp(0.0, 1.0);
    final pagesRead = KhatmaPlanCalculator.pagesReadThroughDay(
      completedDays: _dayIndex,
      totalDays: _planDays,
      mode: _activeMode,
    );
    final pagesRemaining =
        max(0, KhatmaPlanCalculator.totalPages - pagesRead);

    final todayTask = isComplete
        ? null
        : KhatmaPlanCalculator.taskForDay(
            dayIndex: _dayIndex,
            totalDays: _planDays,
            mode: _activeMode,
          );

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        // Progress Hero Card
        _editorialCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _scopeBadge(
                zh
                    ? "$_planDays 天通读 · ${_modeLabel(_activeMode, zh)}"
                    : "خطة $_planDays يوم · ${_modeLabel(_activeMode, zh)}",
              ),
              const Gap(16),
              Row(
                children: [
                  CircularPercentIndicator(
                    radius: 48,
                    lineWidth: 9,
                    animation: true,
                    animateFromLastPercent: true,
                    animationDuration: 700,
                    curve: Curves.easeOutCubic,
                    percent: percentTotal,
                    circularStrokeCap: CircularStrokeCap.round,
                    backgroundColor: border,
                    progressColor: primary,
                    center: Text(
                      "${(percentTotal * 100).round()}%",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                  ),
                  const Gap(20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _metricRow(
                          label: zh ? "已完成" : "المنجز",
                          value: zh
                              ? "$_dayIndex / $_planDays 天"
                              : "$_dayIndex / $_planDays يوم",
                          textMain: textMain,
                          textSub: textSub,
                        ),
                        const Gap(8),
                        _metricRow(
                          label: zh ? "已读页数" : "صفحات مقروءة",
                          value: zh ? "$pagesRead 页" : "$pagesRead ص",
                          textMain: textMain,
                          textSub: textSub,
                        ),
                        const Gap(8),
                        _metricRow(
                          label: zh ? "剩余页数" : "صفحات متبقية",
                          value: zh ? "$pagesRemaining 页" : "$pagesRemaining ص",
                          textMain: primary,
                          textSub: textSub,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Today's Task Card
        _sectionLabel(zh ? "今日诵读任务" : "ورد اليوم"),
        if (isComplete)
          _editorialCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.18 : 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 30,
                    color: primary,
                  ),
                ),
                const Gap(14),
                Text(
                  zh ? "恭喜完成本轮通读" : "مبارك! أتممت الختمة",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                const Gap(6),
                Text(
                  zh
                      ? "愿主接纳你的诵读与功修，你可以随时开启新一轮计划。"
                      : "تقبّل الله منك، يمكنك بدء خطة ختمة جديدة في أي وقت.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 13.5,
                    height: 1.5,
                    color: textSub,
                  ),
                ),
                const Gap(18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _openSetup,
                    child: Text(
                      zh ? "开启新一轮通读" : "بدء ختمة جديدة",
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          _editorialCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      zh
                          ? "第 ${todayTask!.dayNumber} 天"
                          : "اليوم ${todayTask!.dayNumber}",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    const Spacer(),
                    _scopeBadge(
                      KhatmaPlanCalculator.formatScopeBadge(
                        todayTask,
                        zh: zh,
                      ),
                    ),
                  ],
                ),
                const Gap(14),
                _rangeRow(
                  tag: zh ? "起" : "من",
                  text: KhatmaPlanCalculator.formatAyahRef(
                    context,
                    todayTask.startAyahKey,
                    zh: zh,
                  ),
                  primary: primary,
                  textMain: textMain,
                ),
                const Gap(8),
                _rangeRow(
                  tag: zh ? "止" : "إلى",
                  text: KhatmaPlanCalculator.formatAyahRef(
                    context,
                    todayTask.endAyahKey,
                    zh: zh,
                  ),
                  primary: primary,
                  textMain: textMain,
                ),
                const Gap(16),
                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _markTodayDone,
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                    label: Text(
                      zh ? "标记今日已完成" : "إتمام ورد اليوم",
                      style: const TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (_dayIndex > 0) ...[
                  const Gap(4),
                  Center(
                    child: TextButton(
                      onPressed: _undoLastCheckIn,
                      child: Text(
                        zh ? "撤销上次打卡" : "التراجع عن آخر إتمام",
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: textSub,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

        // Daily Reminder Card
        _sectionLabel(zh ? "每日诵读提醒" : "التذكير اليومي"),
        _editorialCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              InkWell(
                onTap: _reminderEnabled ? _pickReminderTime : null,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _reminderEnabled
                        ? primary.withValues(alpha: isDark ? 0.16 : 0.09)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _reminderEnabled
                          ? primary.withValues(alpha: 0.3)
                          : border,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    _formatTimeOfDay(_reminderTime),
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _reminderEnabled ? primary : textSub,
                    ),
                  ),
                ),
              ),
              const Gap(12),
              Expanded(
                child: Text(
                  zh ? "每日定时提醒" : "تذكير يومي",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: textMain,
                  ),
                ),
              ),
              if (_reminderEnabled)
                IconButton(
                  onPressed: () {
                    KhatmaNotificationService.instance.sendTestNotification();
                  },
                  icon: Icon(
                    Icons.notifications_active_outlined,
                    size: 20,
                    color: primary,
                  ),
                  tooltip: zh ? "发送测试通知" : "إرسال إشعار تجريبي",
                ),
              Switch(
                value: _reminderEnabled,
                activeThumbColor: primary,
                onChanged: _setReminderEnabled,
              ),
            ],
          ),
        ),

        // Management Card
        const Gap(16),
        _editorialCard(
          child: Column(
            children: [
              InkWell(
                onTap: () => setState(() => _step = _KhatmaStep.schedule),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.format_list_bulleted_rounded,
                        size: 20,
                        color: primary,
                      ),
                      const Gap(12),
                      Expanded(
                        child: Text(
                          zh ? "查看完整进度表" : "عرض كامل الجدول",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: textSub.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              InkWell(
                onTap: () => _confirmResetPlan(context, zh),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.restart_alt_rounded,
                        size: 20,
                        color: Color(0xFFDC2626),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Text(
                          zh ? "重置通读计划" : "إعادة ضبط الخطة",
                          style: const TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricRow({
    required String label,
    required String value,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 13,
            color: textSub,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
      ],
    );
  }

  Widget _rangeRow({
    required String tag,
    required String text,
    required Color primary,
    required Color textMain,
  }) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            tag,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: primary,
            ),
          ),
        ),
        const Gap(12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSchedule(bool zh) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _stepHeader(
            title: zh ? "完整进度表" : "جدول الختمة الكامل",
            onBack: () => setState(() => _step = _KhatmaStep.active),
          ),
        ),
        Expanded(
          child: _editorialCard(
            margin: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              16 + MediaQuery.of(context).padding.bottom,
            ),
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: _planDays,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.7,
                indent: 52,
                endIndent: 16,
                color: border,
              ),
              itemBuilder: (ctx, idx) {
                final task = KhatmaPlanCalculator.taskForDay(
                  dayIndex: idx,
                  totalDays: _planDays,
                  mode: _activeMode,
                );
                final isDone = idx < _dayIndex;
                final isToday = idx == _dayIndex;
                final startRef = KhatmaPlanCalculator.formatAyahRef(
                  ctx,
                  task.startAyahKey,
                  zh: zh,
                );
                final endRef = KhatmaPlanCalculator.formatAyahRef(
                  ctx,
                  task.endAyahKey,
                  zh: zh,
                );

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          isDone
                              ? Icons.check_circle_rounded
                              : isToday
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: isDone || isToday
                              ? primary
                              : textSub.withValues(alpha: 0.45),
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  zh
                                      ? "第 ${task.dayNumber} 天"
                                      : "اليوم ${task.dayNumber}",
                                  style: TextStyle(
                                    fontFamily: "NotoSans",
                                    fontSize: 14.5,
                                    fontWeight: isToday
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isDone ? textSub : textMain,
                                  ),
                                ),
                                if (isToday) ...[
                                  const Gap(8),
                                  _scopeBadge(zh ? "今日" : "اليوم"),
                                ],
                                const Spacer(),
                                _scopeBadge(
                                  KhatmaPlanCalculator.formatScopeBadge(
                                    task,
                                    zh: zh,
                                  ),
                                  color: isDone ? textSub : primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "$startRef → $endRef",
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 12,
                                color: textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final zh = UiL10n.zhEnabled;

    Widget content;
    switch (_step) {
      case _KhatmaStep.empty:
        content = _buildEmpty(zh);
      case _KhatmaStep.setup:
        content = _buildSetup(zh);
      case _KhatmaStep.pickStart:
        content = _buildPickStart(zh);
      case _KhatmaStep.active:
        content = _buildActive(zh);
      case _KhatmaStep.schedule:
        content = _buildSchedule(zh);
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: bg,
      appBar: widget.embeddedInSheet
          ? null
          : AppBar(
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
                zh ? "通读计划" : UiL10n.t(context, "الختمة"),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
            ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: content,
        ),
      ),
    );
  }
}

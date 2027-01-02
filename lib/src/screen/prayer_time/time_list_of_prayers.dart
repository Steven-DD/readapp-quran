import "dart:async";

import "package:adhan_dart/adhan_dart.dart" hide Prayer;
import "package:adhan_dart/adhan_dart.dart" as adhan;
import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/core/notifications/wahy_notification_service.dart";
import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/location_aquire.dart";
import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/location_handler/widgets/location_waiting_view.dart";
import "package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart";
import "package:al_furkan/src/screen/prayer_time/models/prayer_enum.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_extensions.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_time_functions/prayer_time_helper.dart";
import "package:al_furkan/src/screen/prayer_time/widgets/nearby_mosques_card.dart";
import "package:al_furkan/src/screen/qibla/qibla_direction.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/utils/format_time_of_day.dart";
import "package:al_furkan/src/utils/hijri_date.dart";
import "package:al_furkan/src/utils/location_geocoding.dart";
import "package:flutter/material.dart";
import "package:flutter_animate/flutter_animate.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:gap/gap.dart";
import "package:permission_handler/permission_handler.dart";
import "package:url_launcher/url_launcher.dart";

import "package:hive_ce_flutter/hive_flutter.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:al_furkan/src/widget/components/rolling_number_text.dart";
import "package:al_furkan/src/widget/components/solar_arc_painter.dart";
import "package:flutter/foundation.dart";

// Design System Colors (aligned with Stitch DESIGN.md)
const _primaryGreen = AppColors.lightPrimary;

class TimeListOfPrayers extends StatefulWidget {
  final double bottomNavInset;
  final bool isActiveTab;
  final ValueListenable<int>? settingsRevision;
  final VoidCallback? onOpenSettings;

  const TimeListOfPrayers({
    super.key,
    this.bottomNavInset = 0,
    this.isActiveTab = true,
    this.settingsRevision,
    this.onOpenSettings,
  });

  @override
  State<TimeListOfPrayers> createState() => _TimeListOfPrayersState();
}

class _TimeListOfPrayersState extends State<TimeListOfPrayers> {
  static const List<Prayer> _prayers = [
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  // Prayer Icons
  IconData _prayerIcon(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return Icons.wb_twilight_rounded;
      case Prayer.dhuhr:
        return Icons.wb_sunny_rounded;
      case Prayer.asr:
        return Icons.wb_cloudy_rounded;
      case Prayer.maghrib:
        return Icons.wb_twilight_rounded;
      case Prayer.isha:
        return Icons.nightlight_round;
      default:
        return Icons.access_time_rounded;
    }
  }

  Color _prayerColor(Prayer prayer, bool isDark) {
    return isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
  }

  final _notifications = WahyNotificationService.instance;
  Timer? _ticker;
  DateTime _now = DateTime.now();
  Future<String?>? _locationFuture;
  String? _locationKey;
  bool _notifLoaded = false;
  bool _notifEnabled = false;
  int _leadMinutes = 0;
  Set<Prayer> _selectedAlerts = _prayers.toSet();
  String? _scheduleSignature;
  Map<Prayer, int> _adjustments = {
    Prayer.fajr: 0,
    Prayer.dhuhr: 0,
    Prayer.asr: 0,
    Prayer.maghrib: 0,
    Prayer.isha: 0,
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
    _loadAdjustments();
    _syncTicker();
    _restoreNotifications();
    widget.settingsRevision?.addListener(_onSettingsRevision);
  }

  void _onSettingsRevision() {
    if (!mounted) return;
    _loadAdjustments();
    _restoreNotifications();
    _scheduleSignature = null;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant TimeListOfPrayers oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActiveTab != widget.isActiveTab) {
      _syncTicker();
    }
    if (oldWidget.settingsRevision != widget.settingsRevision) {
      oldWidget.settingsRevision?.removeListener(_onSettingsRevision);
      widget.settingsRevision?.addListener(_onSettingsRevision);
    }
  }

  void _syncTicker() {
    if (widget.isActiveTab) {
      _now = DateTime.now();
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _loadAdjustments() {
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
        for (final p in _prayers) p: (iqamah[p.name] as int?) ?? _iqamahTimes[p]!,
      };
    }
    
  }

  Future<void> _restoreNotifications() async {
    if (!mounted) return;
    setState(() {
      _notifEnabled = _notifications.isPrayerEnabled();
      _leadMinutes = _notifications.getPrayerOffsetMinutes();
      _selectedAlerts = _notifications.getPrayerSelections();
      _notifLoaded = true;
    });
  }

  @override
  void dispose() {
    widget.settingsRevision?.removeListener(_onSettingsRevision);
    _ticker?.cancel();
    super.dispose();
  }

  void _ensureLocationFuture(LocationQiblaPrayerDataState state) {
    if (state.latLon == null) return;
    final key =
        "${state.latLon!.latitude.toStringAsFixed(4)}:${state.latLon!.longitude.toStringAsFixed(4)}";
    if (_locationKey == key && _locationFuture != null) return;
    _locationKey = key;
    _locationFuture = locationName(
      context,
      LatLon(
        latitude: state.latLon!.latitude,
        longitude: state.latLon!.longitude,
      ),
    );
  }

  CalculationParameters _params(LocationQiblaPrayerDataState state) {
    final method =
        state.calculationMethod?.method ?? CalculationMethod.muslimWorldLeague;
    final params = getCalculationParameters(fromLibraryEnum(method));
    params.madhab = state.madhab ?? Madhab.shafi;
    params.adjustments[adhan.Prayer.fajr] = _adjustments[Prayer.fajr] ?? 0;
    params.adjustments[adhan.Prayer.dhuhr] = _adjustments[Prayer.dhuhr] ?? 0;
    params.adjustments[adhan.Prayer.asr] = _adjustments[Prayer.asr] ?? 0;
    params.adjustments[adhan.Prayer.maghrib] = _adjustments[Prayer.maghrib] ?? 0;
    params.adjustments[adhan.Prayer.isha] = _adjustments[Prayer.isha] ?? 0;
    return params;
  }

  PrayerTimes _times(LocationQiblaPrayerDataState state, DateTime date) {
    return PrayerTimes(
      date: date,
      coordinates: Coordinates(state.latLon!.latitude, state.latLon!.longitude),
      calculationParameters: _params(state),
      precision: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeState = context.watch<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<
      LocationQiblaPrayerDataCubit,
      LocationQiblaPrayerDataState
    >(
      builder: (context, state) {
        final isLocating = state.isGettingLocation;
        final zh = UiL10n.zhEnabled;
        if (state.latLon == null) {
          if (isLocating) {
            return LocationWaitingView(
              title: zh ? "正在获取当前位置..." : "جاري تحديد موقعك...",
              subtitle: zh
                  ? "定位完成后将自动计算礼拜时间与附近清真寺"
                  : "سيتم حساب مواقيت الصلاة والمساجد القريبة تلقائياً بعد اكتمال تحديد الموقع",
            );
          }
          return const LocationAcquire();
        }
        if (!isLocating) {
          _ensureLocationFuture(state);
        }
        final today = _times(state, _now);
        final tomorrow = _times(state, _now.add(const Duration(days: 1)));
        return FutureBuilder<String?>(
          future: _locationFuture,
          builder: (context, snapshot) {
            String? resolvedName;
            if (isLocating) {
              resolvedName = zh ? "正在获取当前位置..." : "جاري تحديد الموقع...";
            } else if (snapshot.connectionState == ConnectionState.waiting) {
              resolvedName = zh ? "正在解析位置名称..." : "جاري تحديد اسم الموقع...";
            } else if (snapshot.data?.trim().isNotEmpty == true) {
              resolvedName = snapshot.data!.trim();
            } else {
              final lat = state.latLon!.latitude;
              final lng = state.latLon!.longitude;
              resolvedName = zh
                  ? "${lat >= 0 ? '北纬' : '南纬'} ${lat.abs().toStringAsFixed(2)}° · ${lng >= 0 ? '东经' : '西经'} ${lng.abs().toStringAsFixed(2)}°"
                  : "${lat.toStringAsFixed(2)}, ${lng.toStringAsFixed(2)}";
            }
            return _buildPage(
              context: context,
              state: state,
              isLocating: isLocating,
              today: today,
              tomorrow: tomorrow,
              locationName: resolvedName,
              themeState: themeState,
              isDark: isDark,
              l10n: l10n,
            );
          },
        );
      },
    );
  }

  DateTime _timeOf(PrayerTimes t, Prayer prayer) {
    return t.timeForCustomPrayer(prayer) ?? _now;
  }

  double _progress(DateTime start, DateTime end) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    return (_now.difference(start).inSeconds / total).clamp(0.0, 1.0);
  }

  Future<void> _syncNotifications({
    required PrayerTimes today,
    required PrayerTimes tomorrow,
    required String locationHint,
  }) async {
    if (!_notifEnabled) return;
    final alerts = <Prayer, DateTime>{};
    final offset = Duration(minutes: _leadMinutes);
    for (final prayer in _prayers) {
      var when = _timeOf(today, prayer).subtract(offset);
      if (!when.isAfter(_now.add(const Duration(seconds: 30)))) {
        when = _timeOf(tomorrow, prayer).subtract(offset);
      }
      alerts[prayer] = when;
    }
    await _notifications.schedulePrayerAlerts(
      alertTimes: alerts,
      selectedPrayers: _selectedAlerts,
      minutesBefore: _leadMinutes,
      locationLabel: locationHint,
    );
  }

  void _scheduleSync(
    LocationQiblaPrayerDataState state,
    PrayerTimes today,
    PrayerTimes tomorrow,
  ) {
    if (!_notifLoaded || !_notifEnabled) return;
    final locationHint =
        "${state.latLon!.latitude.toStringAsFixed(2)},${state.latLon!.longitude.toStringAsFixed(2)}";
    final signature =
        "${_now.year}-${_now.month}-${_now.day}|$locationHint|${state.calculationMethod?.method.name}|${state.madhab?.name}|$_leadMinutes|${_selectedAlerts.map((e) => e.name).toList()..sort()}";
    if (_scheduleSignature == signature) return;
    _scheduleSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncNotifications(
        today: today,
        tomorrow: tomorrow,
        locationHint: locationHint,
      );
    });
  }

  Future<void> _refreshLocation() async {
    final cubit = context.read<LocationQiblaPrayerDataCubit>();
    if (cubit.state.isGettingLocation) return;
    final permission = await Permission.location.status;
    if (permission.isGranted) {
      final ok = await cubit.getLocation();
      if (!mounted) return;
      final zh = UiL10n.zhEnabled;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? (zh ? "已更新位置与礼拜时间" : UiL10n.t(context, "تم تحديث الموقع ومواقيت الصلاة."))
                : (zh ? "定位未完成，已保留当前位置" : "تعذر تحديث الموقع حالياً"),
            style: const TextStyle(fontFamily: "NotoSans"),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const LocationAcquire(backToPage: true),
      ),
    );
  }

  Widget _buildPage({
    required BuildContext context,
    required LocationQiblaPrayerDataState state,
    required bool isLocating,
    required PrayerTimes today,
    required PrayerTimes tomorrow,
    required String? locationName,
    required ThemeState themeState,
    required bool isDark,
    required AppLocalizations l10n,
  }) {
    final current = today.currentPrayerExtension(date: _now);
    final next = today.nextPrayerExtension(date: _now);
    final currentTime = today.currentPrayerDateTime(now: _now);
    final nextTime = today.nextPrayerDateTime(now: _now);
    final progress = _progress(currentTime, nextTime);
    if (!isLocating) {
      _scheduleSync(state, today, tomorrow);
    }
    final zh = UiL10n.zhEnabled;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        widget.bottomNavInset > 0 ? (widget.bottomNavInset + 36) : 120,
      ),
      children: [
        _buildCompactHeaderRow(
          state,
          locationName,
          isLocating,
          themeState,
          isDark,
        ).animate().fadeIn(duration: 220.ms),
        if (isLocating) ...[
          const Gap(10),
          LocationWaitingBanner(
            message: zh
                ? "正在定位中，完成后将自动更新礼拜时间与附近清真寺..."
                : "جاري تحديد الموقع، سيتم تحديث المواقيت والمساجد تلقائياً...",
          ),
        ],
        const Gap(12),
        AbsorbPointer(
          absorbing: isLocating,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isLocating ? 0.45 : 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSummaryCard(
                  current,
                  next,
                  currentTime,
                  nextTime,
                  progress,
                  themeState,
                ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.02),
                const Gap(10),
                _buildQuickSettingsStrip(state, isDark),
                const Gap(16),
                _buildPrayerRows(today, current, next, themeState, isDark),
              ],
            ),
          ),
        ),
        const Gap(16),
        NearbyMosquesCard(
          latLon: state.latLon,
          isDark: isDark,
          isLocating: isLocating,
        ).animate().fadeIn(duration: 340.ms).slideY(begin: 0.02),
        const Gap(14),
        AbsorbPointer(
          absorbing: isLocating,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isLocating ? 0.45 : 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildForbiddenCard(today, l10n, themeState, isDark),
                const Gap(12),
                _buildExtraTimes(today, isDark),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactHeaderRow(
    LocationQiblaPrayerDataState state,
    String? locationName,
    bool isLocating,
    ThemeState themeState,
    bool isDark,
  ) {
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final surface = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          Icon(Icons.location_on_outlined, color: accent, size: 20),
          const Gap(8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  locationName?.isNotEmpty == true
                      ? locationName!
                      : UiL10n.t(context, "جاري تحديد اسم الموقع..."),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                const Gap(1),
                Text(
                  hijriDate(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textSub,
                  ),
                ),
              ],
            ),
          ),
          const Gap(8),
          Material(
            color: surface,
            shape: CircleBorder(side: BorderSide(color: border)),
            child: IconButton(
              tooltip: UiL10n.t(context, "القبلة"),
              visualDensity: VisualDensity.compact,
              onPressed: isLocating
                  ? null
                  : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const QiblaDirection(),
                        ),
                      );
                    },
              icon: Icon(
                Icons.explore_outlined,
                color: isLocating ? textSub.withValues(alpha: 0.45) : accent,
                size: 20,
              ),
            ),
          ),
          const Gap(6),
          Material(
            color: surface,
            shape: CircleBorder(side: BorderSide(color: border)),
            child: IconButton(
              tooltip: UiL10n.t(context, "تحديث"),
              visualDensity: VisualDensity.compact,
              onPressed: isLocating ? null : _refreshLocation,
              icon: isLocating
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    )
                  : Icon(Icons.refresh_rounded, color: accent, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickSettingsStrip(
    LocationQiblaPrayerDataState state,
    bool isDark,
  ) {
    final surface = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final madhabShort = UiL10n.t(
      context,
      (state.madhab ?? Madhab.shafi) == Madhab.shafi
          ? "المذهب الشافعي"
          : "المذهب الحنفي",
    );
    final methodShort = fromLibraryEnum(
      state.calculationMethod?.method ?? CalculationMethod.muslimWorldLeague,
    ).localizedName(context);
    final alertShort = UiL10n.zhEnabled
        ? (_notifEnabled ? "提醒已开启" : "提醒已关闭")
        : (_notifEnabled ? UiL10n.t(context, "مفعلة") : UiL10n.t(context, "معطلة"));

    return InkWell(
      onTap: widget.onOpenSettings,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Icon(
              _notifEnabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              size: 16,
              color: _notifEnabled ? accent : textSub,
            ),
            const Gap(8),
            Expanded(
              child: Text(
                "$madhabShort · $methodShort · $alertShort",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textSub,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: textSub),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    Prayer current,
    Prayer next,
    DateTime currentTime,
    DateTime nextTime,
    double progress,
    ThemeState themeState,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawLeft = nextTime.difference(_now);
    final timeLeft = rawLeft.isNegative ? Duration.zero : rawLeft;
    final hours = timeLeft.inHours;
    final minutes = timeLeft.inMinutes.remainder(60);
    final seconds = timeLeft.inSeconds.remainder(60);
    final countdown =
        "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";

    final surfaceTop = isDark ? AppColors.darkCard : AppColors.lightCard;
    final surfaceBottom =
        isDark ? AppColors.darkBackgroundSecondary : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final accent = isDark ? AppColors.darkSecondary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final nextName = PrayerTimeHelper.localizedPrayerName(context, next) ?? "-";
    final nextTimeFormatted =
        formatTimeOfDay(context, TimeOfDay.fromDateTime(nextTime));
    final currentName =
        PrayerTimeHelper.localizedPrayerName(context, current) ?? "-";
    final currentTimeFormatted =
        formatTimeOfDay(context, TimeOfDay.fromDateTime(currentTime));

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [surfaceTop, surfaceBottom],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Calm 180° Solar Progress Arc framing next prayer & rolling countdown
          SizedBox(
            height: 170,
            child: SolarArcWidget(
              progress: progress.clamp(0.03, 0.99),
              trackColor: textMuted.withValues(alpha: isDark ? 0.22 : 0.16),
              activeColor: accent,
              glowColor: accent,
              strokeWidth: 5.5,
              style: SolarArcStyle.horizon180,
              nodeCount: 5,
              showNodes: true,
              animate: true,
              centerAlignment: Alignment.bottomCenter,
              centerChild: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_prayerIcon(next), size: 15, color: accent),
                        const Gap(6),
                        Text(
                          UiL10n.t(context, "الصلاة القادمة"),
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                          ),
                        ),
                      ],
                    ),
                    const Gap(4),
                    Text(
                      "$nextName · $nextTimeFormatted",
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Gap(4),
                    RollingNumberText(
                      text: countdown,
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Gap(14),
          Divider(height: 1, color: border),
          const Gap(12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "$currentName  $currentTimeFormatted",
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                "$nextName  $nextTimeFormatted",
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerRows(
    PrayerTimes today,
    Prayer current,
    Prayer next,
    ThemeState themeState,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: _primaryGreen,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Gap(10),
              Text(
                UiL10n.t(context, "جدول الصلوات اليومية"),
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkTextMain : AppColors.lightTextMain,
                ),
              ),
            ],
          ),
        ),
        const Gap(12),
        
        // Prayer Cards
        ..._prayers.asMap().entries.map((entry) {
          final index = entry.key;
          final prayer = entry.value;
          final isCurrent = prayer == current;
          final isNext = prayer == next;
          final time = _timeOf(today, prayer);
          final iqamahTime = time.add(Duration(minutes: _iqamahTimes[prayer] ?? 0));
          final prayerColor = _prayerColor(prayer, isDark);
          
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: _buildPrayerCard(
              prayer: prayer,
              time: time,
              iqamahTime: iqamahTime,
              isCurrent: isCurrent,
              isNext: isNext,
              prayerColor: prayerColor,
              isDark: isDark,
              themeState: themeState,
              index: index,
            ),
          ).animate().fadeIn(
            duration: Duration(milliseconds: 300 + (index * 80)),
            curve: Curves.easeOutCubic,
          ).slideX(
            begin: 0.1,
            end: 0,
            duration: Duration(milliseconds: 400 + (index * 80)),
            curve: Curves.easeOutCubic,
          );
        }),
      ],
    );
  }

  Widget _buildPrayerCard({
    required Prayer prayer,
    required DateTime time,
    required DateTime iqamahTime,
    required bool isCurrent,
    required bool isNext,
    required Color prayerColor,
    required bool isDark,
    required ThemeState themeState,
    required int index,
  }) {
    final hasIqamah = _iqamahTimes[prayer] != null && _iqamahTimes[prayer]! > 0;
    final hasNotification = _notifEnabled && _selectedAlerts.contains(prayer);
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryAccent =
        isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final surface = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final highlightBorder = isCurrent
        ? accent.withValues(alpha: 0.55)
        : (isNext ? secondaryAccent.withValues(alpha: 0.45) : border);
    final cardBg = isCurrent
        ? accent.withValues(alpha: isDark ? 0.14 : 0.08)
        : (isNext
            ? secondaryAccent.withValues(alpha: isDark ? 0.10 : 0.06)
            : surface);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlightBorder,
          width: (isCurrent || isNext) ? 1.4 : 0.9,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onOpenSettings,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: (isCurrent
                            ? accent
                            : (isNext ? secondaryAccent : textSub))
                        .withValues(alpha: isDark ? 0.18 : 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _prayerIcon(prayer),
                    color: isCurrent
                        ? accent
                        : (isNext ? secondaryAccent : textSub),
                    size: 20,
                  ),
                ),
                const Gap(14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            PrayerTimeHelper.localizedPrayerName(context, prayer) ?? "-",
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 16,
                              fontWeight: (isCurrent || isNext)
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          if (isCurrent) ...[
                            const Gap(8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                UiL10n.t(context, "الآن"),
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.darkBackground : Colors.white,
                                ),
                              ),
                            ),
                          ] else if (isNext) ...[
                            const Gap(8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: secondaryAccent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                UiL10n.t(context, "القادمة"),
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.darkBackground : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const Gap(2),
                      Row(
                        children: [
                          Icon(
                            hasNotification
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            size: 13,
                            color: hasNotification ? accent : textSub,
                          ),
                          const Gap(5),
                          Text(
                            hasIqamah
                                ? (UiL10n.zhEnabled
                                    ? "成拜 ${formatTimeOfDay(context, TimeOfDay.fromDateTime(iqamahTime))}"
                                    : formatTimeOfDay(context, TimeOfDay.fromDateTime(iqamahTime)))
                                : (hasNotification
                                    ? UiL10n.t(context, "التنبيه مفعّل")
                                    : UiL10n.t(context, "بدون تنبيه")),
                            style: TextStyle(
                              fontFamily: "NotoSans",
                              fontSize: 11.5,
                              color: textSub,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  formatTimeOfDay(context, TimeOfDay.fromDateTime(time)),
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontSize: 20,
                    fontWeight: (isCurrent || isNext)
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: isCurrent
                        ? accent
                        : (isNext ? secondaryAccent : textMain),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForbiddenCard(
    PrayerTimes today,
    AppLocalizations l10n,
    ThemeState themeState,
    bool isDark,
  ) {
    return _card(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(l10n.forbiddenSalatTimes, style: _titleStyle(isDark)),
              const Spacer(),
              IconButton(
                onPressed: () {
                  launchUrl(
                    Uri.parse(
                      "https://islamqa.info/en/answers/48998/forbidden-prayer-times",
                    ),
                    mode: LaunchMode.externalApplication,
                  );
                },
                icon: Icon(
                  Icons.info_outline_rounded,
                  color: themeState.primary,
                ),
              ),
            ],
          ),
          const Gap(10),
          _forbiddenRow(
            l10n.sunrise,
            today.sunriseLocal,
            today.sunriseLocal.add(const Duration(minutes: 15)),
            isDark,
          ),
          const Gap(8),
          _forbiddenRow(
            l10n.noon,
            today.dhuhrLocal.subtract(const Duration(minutes: 10)),
            today.dhuhrLocal,
            isDark,
          ),
          const Gap(8),
          _forbiddenRow(
            l10n.sunset,
            today.maghribLocal.subtract(const Duration(minutes: 15)),
            today.maghribLocal,
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildExtraTimes(PrayerTimes today, bool isDark) {
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary =
        isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Row(
      children: [
        Expanded(
          child: _extraTile(
            UiL10n.t(context, "انتهاء السحور"),
            today.fajrLocal.subtract(const Duration(minutes: 1)),
            accent,
            isDark,
          ),
        ),
        const Gap(10),
        Expanded(
          child: _extraTile(
            UiL10n.t(context, "بداية الإفطار"),
            today.maghribLocal,
            secondary,
            isDark,
          ),
        ),
        const Gap(10),
        Expanded(
          child: _extraTile(
            UiL10n.t(context, "بداية التهجد"),
            today.tahajjud,
            muted,
            isDark,
          ),
        ),
      ],
    );
  }

  Widget _card({required bool isDark, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171717) : const Color(0xFFFFFCF7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
        ),
      ),
      child: child,
    );
  }

  Widget _forbiddenRow(
    String title,
    DateTime start,
    DateTime end,
    bool isDark,
  ) {
    final localStart = start.isUtc ? start.toLocal() : start;
    final localEnd = end.isUtc ? end.toLocal() : end;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const CircleAvatar(radius: 6, backgroundColor: Color(0xFFB91C1C)),
          const Gap(12),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.start,
              style: _titleStyle(isDark),
            ),
          ),
          const Gap(12),
          Text(
            "${formatTimeOfDay(context, TimeOfDay.fromDateTime(localStart))} - ${formatTimeOfDay(context, TimeOfDay.fromDateTime(localEnd))}",
            style: _mutedStyle(isDark),
          ),
        ],
      ),
    );
  }

  Widget _extraTile(String title, DateTime time, Color color, bool isDark) {
    final localTime = time.isUtc ? time.toLocal() : time;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.start,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const Gap(10),
          Text(
            formatTimeOfDay(context, TimeOfDay.fromDateTime(localTime)),
            textAlign: TextAlign.start,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _titleStyle(bool isDark) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    color: isDark ? Colors.white : Colors.black87,
  );

  TextStyle _mutedStyle(bool isDark) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: isDark ? Colors.white60 : Colors.black54,
  );
}

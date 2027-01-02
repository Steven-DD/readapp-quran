import "dart:async";
import "dart:io";
import "dart:math" as math;

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/location_aquire.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/location_handler/widgets/location_waiting_view.dart";
import "package:al_furkan/src/screen/qibla/ar_qibla_screen.dart";
import "package:al_furkan/src/screen/qibla/qibla_guidance.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/utils/number_localization.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_compass_v2/flutter_compass_v2.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:gap/gap.dart";
import "package:share_plus/share_plus.dart";
import "package:vector_math/vector_math.dart" as vector;
import "package:vibration/vibration.dart";

class QiblaDirection extends StatefulWidget {
  final bool showAppBar;
  @visibleForTesting
  final Stream<CompassEvent>? compassStream;

  const QiblaDirection({
    super.key,
    this.showAppBar = false,
    @visibleForTesting this.compassStream,
  });

  @override
  State<QiblaDirection> createState() => _QiblaDirectionState();
}

class _QiblaDirectionState extends State<QiblaDirection> {
  static const double _emaAlpha = 0.5;

  double? _smoothedHeading;
  double? _continuousHeading;
  double? _emaValue;
  bool _alignedLatch = false;
  bool _hasVibrator = false;
  bool _hasAmplitudeSupport = false;

  int _calibrationProgress = 0;
  bool _isCalibrating = false;
  Timer? _calibrationTimer;

  bool _showAdvancedStats = false;
  bool _compassLocked = false;
  bool _autoVibrate = true;
  bool _showDistance = true;

  int _alignmentCount = 0;
  double _distanceToKaaba = 0.0;
  double _lastDeclination = 0.0;

  DateTime? _lastUpdateTime;
  double _updateFrequency = 0.0;
  final List<double> _frequencyHistory = <double>[];

  @override
  void initState() {
    super.initState();
    _initVibration();
  }

  @override
  void dispose() {
    _calibrationTimer?.cancel();
    super.dispose();
  }

  double _smoothHeadingValue(double rawHeading) {
    if (_emaValue == null) {
      _emaValue = rawHeading;
      return rawHeading;
    }
    final diff = shortestSignedAngleDifference(_emaValue!, rawHeading);
    _emaValue = normalizeDegrees(_emaValue! + _emaAlpha * diff);
    return _emaValue!;
  }

  void _startCalibration() {
    _calibrationTimer?.cancel();
    setState(() {
      _isCalibrating = true;
      _calibrationProgress = 0;
    });
    _calibrationTimer = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _calibrationProgress += 2;
        if (_calibrationProgress >= 100) {
          _calibrationProgress = 100;
          _isCalibrating = false;
          t.cancel();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                UiL10n.zhEnabled ? "校准完成" : UiL10n.t(context, "تمت المعايرة بنجاح!"),
                style: const TextStyle(
                  fontFamily: "NotoSans",
                  fontWeight: FontWeight.w600,
                ),
              ),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      });
    });
  }

  Future<void> _initVibration() async {
    try {
      final hasVib = await Vibration.hasVibrator();
      _hasVibrator = hasVib == true;
      if (_hasVibrator) {
        final hasAmp = await Vibration.hasCustomVibrationsSupport();
        _hasAmplitudeSupport = hasAmp == true;
      }
    } catch (_) {
      // Safe no-op in tests or devices without vibrator service.
    }
  }

  Future<void> _refreshLocation() async {
    HapticFeedback.selectionClick();
    final cubit = context.read<LocationQiblaPrayerDataCubit>();
    if (cubit.state.isGettingLocation) return;
    final ok = await cubit.getLocation();
    if (!mounted) return;
    final zh = UiL10n.zhEnabled;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (zh ? "已更新位置与天房朝向" : UiL10n.t(context, "تم تحديث الموقع واتجاه القبلة."))
              : (zh ? "定位未完成，已保留当前位置" : "تعذر تحديث الموقع حالياً"),
          style: const TextStyle(fontFamily: "NotoSans"),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _vibrateOnAlignment() async {
    if (!_hasVibrator || _alignedLatch) return;
    _alignedLatch = true;
    try {
      await Vibration.vibrate(
        amplitude: _hasAmplitudeSupport ? 180 : -1,
        duration: 70,
      );
    } catch (_) {}
  }

  void _handleAlignment(QiblaGuidance guidance) {
    final now = DateTime.now();
    if (_lastUpdateTime != null) {
      final timeDiff = now.difference(_lastUpdateTime!).inMilliseconds;
      if (timeDiff > 0) {
        _frequencyHistory.add(1000 / timeDiff);
        if (_frequencyHistory.length > 10) _frequencyHistory.removeAt(0);
        _updateFrequency = _frequencyHistory.reduce((a, b) => a + b) /
            _frequencyHistory.length;
      }
    }
    _lastUpdateTime = now;

    if (guidance.isAligned) {
      if (!_alignedLatch) {
        _alignmentCount++;
      }
      if (_autoVibrate) {
        _vibrateOnAlignment();
      } else {
        _alignedLatch = true;
      }
    } else {
      _alignedLatch = false;
    }
  }

  void _calculateDistance(double userLat, double userLon) {
    const double earthRadius = 6371.0;
    final double dLat = (kaabaLatDegrees - userLat) * math.pi / 180;
    final double dLon = (kaabaLonDegrees - userLon) * math.pi / 180;
    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(userLat * math.pi / 180) *
            math.cos(kaabaLatDegrees * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    _distanceToKaaba = earthRadius * c;
  }

  Future<void> _shareQiblaInfo(
    QiblaGuidance guidance,
    LocationQiblaPrayerDataState state,
  ) async {
    final zh = UiL10n.zhEnabled;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    final lat = state.latLon!.latitude.toStringAsFixed(4);
    final lng = state.latLon!.longitude.toStringAsFixed(4);
    final declText =
        "${_lastDeclination >= 0 ? '+' : ''}${_lastDeclination.toStringAsFixed(1)}°";
    final distText = _distanceToKaaba.toStringAsFixed(0);

    final summary = zh
        ? "礼拜朝向信息\n"
            "当前位置：$lat°, $lng°\n"
            "天房方位角：${guidance.bearing.round()}°（${_cardinal(guidance.bearing, true)}）\n"
            "当前偏差：${guidance.absoluteDifference.round()}°\n"
            "距天房距离：约 $distText 公里\n"
            "磁偏角估算（WMM2025）：$declText"
        : "معلومات القبلة\n"
            "الموقع: $lat, $lng\n"
            "زاوية القبلة: ${guidance.bearing.round()}°\n"
            "الفرق: ${guidance.absoluteDifference.round()}°\n"
            "المسافة: $distText كم\n"
            "الانحراف المغناطيسي (WMM2025): $declText";

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isDismissible: true,
      enableDrag: true,
      barrierColor: Colors.black54,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSub.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const Gap(14),
                Text(
                  zh ? "分享朝向信息" : "مشاركة معلومات القبلة",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                const Gap(12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border, width: 0.8),
                  ),
                  child: SelectableText(
                    summary,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 13.5,
                      height: 1.65,
                      color: textMain,
                    ),
                  ),
                ),
                const Gap(16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          side: BorderSide(color: primary, width: 0.9),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: summary));
                          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                zh ? "已复制到剪贴板" : "تم النسخ",
                                style: const TextStyle(fontFamily: "NotoSans"),
                              ),
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(
                          zh ? "复制文本" : "نسخ",
                          style: const TextStyle(
                            fontFamily: "NotoSans",
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          Navigator.pop(sheetCtx);
                          await SharePlus.instance.share(
                            ShareParams(text: summary),
                          );
                        },
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: Text(
                          zh ? "系统分享" : "مشاركة",
                          style: const TextStyle(
                            fontFamily: "NotoSans",
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _resetStatistics() {
    setState(() {
      _alignmentCount = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          UiL10n.zhEnabled ? "已重置统计数据" : UiL10n.t(context, "تم إعادة تعيين الإحصائيات بنجاح"),
          style: const TextStyle(fontFamily: "NotoSans"),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _editorialCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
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

  @override
  Widget build(BuildContext context) {
    final themeState = context.watch<ThemeCubit>().state;
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final onBg = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final accent = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final zh = UiL10n.zhEnabled;

    return BlocBuilder<LocationQiblaPrayerDataCubit,
        LocationQiblaPrayerDataState>(
      builder: (context, state) {
        final canOpenAr = !state.isGettingLocation && state.latLon != null;
        return Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            title: Text(
              zh ? "朝向指南针" : l10n.qibla,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: onBg,
              ),
            ),
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: onBg,
                size: 20,
              ),
              tooltip: zh ? "返回" : UiL10n.t(context, "رجوع"),
            ),
            actions: [
              IconButton(
                onPressed: canOpenAr
                    ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ARQiblaScreen(),
                          ),
                        );
                      }
                    : null,
                icon: Icon(
                  Icons.view_in_ar_rounded,
                  color: canOpenAr ? accent : accent.withValues(alpha: 0.35),
                ),
                tooltip: zh ? "AR 实景" : UiL10n.t(context, "القبلة بالواقع المعزز"),
              ),
              const Gap(4),
            ],
          ),
          body: _buildBodyForState(
            context: context,
            state: state,
            themeState: themeState,
            l10n: l10n,
            isDark: isDark,
            zh: zh,
          ),
        );
      },
    );
  }

  Widget _buildBodyForState({
    required BuildContext context,
    required LocationQiblaPrayerDataState state,
    required ThemeState themeState,
    required AppLocalizations l10n,
    required bool isDark,
    required bool zh,
  }) {
    if (state.isGettingLocation) {
      return LocationWaitingView(
        title: zh ? "正在获取当前位置..." : "جاري تحديد موقعك...",
        subtitle: zh
            ? "定位完成后将自动计算麦加天房方位、磁偏角与距离"
            : "سيتم حساب اتجاه الكعبة والانحراف المغناطيسي والمسافة بعد اكتمال تحديد الموقع",
      );
    }
    if (state.latLon == null) {
      return const LocationAcquire();
    }
    if (state.kaabaAngle == null) {
      return LocationWaitingView(
        title: zh ? "正在计算天房朝向..." : "جاري حساب اتجاه القبلة...",
        subtitle: zh ? "请稍候" : "يرجى الانتظار قليلاً",
      );
    }

    return StreamBuilder<CompassEvent>(
      stream: widget.compassStream ?? FlutterCompass.events,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildUnavailableState(
            icon: Icons.explore_off_rounded,
            title: zh
                ? "无法读取指南针数据"
                : UiL10n.t(context, "تعذر قراءة بيانات البوصلة"),
            subtitle: l10n.unableToGetCompassData,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return LocationWaitingView(
            title: zh ? "正在初始化指南针..." : "جاري تهيئة البوصلة...",
            subtitle: zh
                ? "请平持手机，传感器就绪后将自动指示天房朝向"
                : "أمسك الهاتف بشكل مستوٍ حتى يجهز مستشعر البوصلة",
          );
        }

        final direction = snapshot.data?.heading;
        if (direction == null || !direction.isFinite) {
          return _buildUnavailableState(
            icon: Icons.sensors_off_rounded,
            title: zh ? "传感器不可用" : UiL10n.t(context, "الحساسات غير متاحة"),
            subtitle: l10n.deviceDoesNotHaveSensors,
          );
        }

        double rawHeading = direction;
        if (rawHeading < 0) {
          rawHeading = 180 + (180 - rawHeading.abs());
        }
        _lastDeclination = estimateMagneticDeclination(
          state.latLon!.latitude,
          state.latLon!.longitude,
        );
        if (Platform.isAndroid && widget.compassStream == null) {
          rawHeading = normalizeDegrees(rawHeading + _lastDeclination);
        }

        _smoothedHeading = _smoothHeadingValue(rawHeading);
        if (_continuousHeading == null) {
          _continuousHeading = _smoothedHeading!;
        } else {
          final step = shortestSignedAngleDifference(
            _continuousHeading!,
            _smoothedHeading!,
          );
          _continuousHeading = _continuousHeading! + step;
        }

        final guidance = resolveQiblaGuidance(
          headingDegrees: _smoothedHeading!,
          qiblaDegrees: state.kaabaAngle!,
        );
        _handleAlignment(guidance);
        _calculateDistance(
          state.latLon!.latitude,
          state.latLon!.longitude,
        );

        return _buildBody(
          context: context,
          themeState: themeState,
          guidance: guidance,
          state: state,
          l10n: l10n,
          isDark: isDark,
          zh: zh,
        );
      },
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ThemeState themeState,
    required QiblaGuidance guidance,
    required LocationQiblaPrayerDataState state,
    required AppLocalizations l10n,
    required bool isDark,
    required bool zh,
  }) {
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final statusColor = _statusColor(guidance, primary);
    final screenWidth = MediaQuery.of(context).size.width;
    final compassSize = math.min(screenWidth - 72, 280.0);

    final lat = state.latLon!.latitude;
    final lng = state.latLon!.longitude;
    final coordLine = zh
        ? "${lat >= 0 ? '北纬' : '南纬'} ${lat.abs().toStringAsFixed(4)}° · ${lng >= 0 ? '东经' : '西经'} ${lng.abs().toStringAsFixed(4)}°"
        : "${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}";
    final distSuffix = _showDistance
        ? (zh
            ? " · 距天房约 ${_distanceToKaaba.toStringAsFixed(0)} 公里"
            : " · ${_distanceToKaaba.toStringAsFixed(0)} كم")
        : "";
    final declText =
        "${_lastDeclination >= 0 ? '+' : ''}${_lastDeclination.toStringAsFixed(1)}°";

    final diffSubtitle = guidance.isAligned
        ? (zh ? "已对准" : "مطابق")
        : guidance.turn == QiblaTurn.right
            ? (zh ? "向右微调" : "لليمين")
            : (zh ? "向左微调" : "لليسار");

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // 1. Status Hero Card
        _editorialCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.20 : 0.11),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      guidance.isAligned
                          ? Icons.check_circle_rounded
                          : Icons.adjust_rounded,
                      size: 14,
                      color: statusColor,
                    ),
                    const Gap(5),
                    Text(
                      _statusLabel(guidance, zh),
                      style: TextStyle(
                        fontFamily: "NotoSans",
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(10),
              Text(
                _guidanceText(guidance, zh),
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                  height: 1.3,
                ),
              ),
              const Gap(6),
              Text(
                "$coordLine$distSuffix",
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontSize: 12,
                  color: textSub,
                ),
              ),
            ],
          ),
        ),
        const Gap(14),

        // 2. Compass Dial Card
        _editorialCard(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
          child: Column(
            children: [
              SizedBox(
                width: compassSize,
                height: compassSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedRotation(
                      turns: _compassLocked
                          ? 0
                          : -((_continuousHeading ?? guidance.heading) / 360),
                      duration: const Duration(milliseconds: 100),
                      curve: Curves.linear,
                      child: CustomPaint(
                        size: Size(compassSize, compassSize),
                        painter: _CompassPainter(
                          context: context,
                          kaabaAngle: guidance.bearing,
                          themeState: themeState,
                          appLocalizations: l10n,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color:
                            statusColor.withValues(alpha: isDark ? 0.22 : 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(color: statusColor, width: 2.2),
                      ),
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: SvgPicture.asset(
                          "assets/img/kaaba.svg",
                          colorFilter: ColorFilter.mode(
                            statusColor,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(18),
              Row(
                children: [
                  Text(
                    zh ? "对准度" : "الدقة",
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSub,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    "${(guidance.progress * 100).round()}%",
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
              const Gap(6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: guidance.progress,
                  minHeight: 7,
                  backgroundColor: border,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
            ],
          ),
        ),
        const Gap(14),

        // 3. Metrics Card
        _editorialCard(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _metricCell(
                    label: zh ? "天房方位" : "زاوية القبلة",
                    value: "${guidance.bearing.round()}°",
                    sub: _cardinal(guidance.bearing, zh),
                    valueColor: primary,
                    textSub: textSub,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 0.7,
                  color: border,
                  indent: 4,
                  endIndent: 4,
                ),
                Expanded(
                  child: _metricCell(
                    label: zh ? "手机朝向" : "اتجاه الهاتف",
                    value: "${guidance.heading.round()}°",
                    sub: _cardinal(guidance.heading, zh),
                    valueColor: textMain,
                    textSub: textSub,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 0.7,
                  color: border,
                  indent: 4,
                  endIndent: 4,
                ),
                Expanded(
                  child: _metricCell(
                    label: zh ? "当前偏差" : "الفرق الحالي",
                    value: "${guidance.absoluteDifference.round()}°",
                    sub: diffSubtitle,
                    valueColor: statusColor,
                    textSub: textSub,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Gap(12),

        // 4. Quick Action Row
        Row(
          children: [
            Expanded(
              child: _quickActionTile(
                icon: Icons.autorenew_rounded,
                label: zh ? "校准指南针" : "معايرة",
                primary: primary,
                textMain: textMain,
                onTap: _startCalibration,
              ),
            ),
            const Gap(10),
            Expanded(
              child: _quickActionTile(
                icon: Icons.my_location_rounded,
                label: zh ? "更新位置" : "تحديث الموقع",
                primary: primary,
                textMain: textMain,
                onTap: _refreshLocation,
              ),
            ),
            const Gap(10),
            Expanded(
              child: _quickActionTile(
                icon: Icons.view_in_ar_rounded,
                label: zh ? "AR 实景" : "وضع AR",
                primary: primary,
                textMain: textMain,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ARQiblaScreen()),
                  );
                },
              ),
            ),
          ],
        ),
        if (_isCalibrating) ...[
          const Gap(10),
          _editorialCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  zh
                      ? "请手持手机做「8」字形晃动校准（$_calibrationProgress%）"
                      : "حرّك الهاتف على شكل الرقم 8 للمعايرة ($_calibrationProgress%)",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
                const Gap(8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _calibrationProgress / 100,
                    minHeight: 6,
                    backgroundColor: border,
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
              ],
            ),
          ),
        ],
        const Gap(14),

        // 5. Compass Settings Card
        _editorialCard(
          child: Column(
            children: [
              _switchRow(
                icon: Icons.vibration_rounded,
                label: zh ? "对准时振动提示" : "اهتزاز تلقائي عند المحاذاة",
                value: _autoVibrate,
                primary: primary,
                textMain: textMain,
                onChanged: (v) => setState(() => _autoVibrate = v),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              _switchRow(
                icon: Icons.straighten_rounded,
                label: zh ? "显示距天房距离" : "عرض المسافة إلى الكعبة",
                value: _showDistance,
                primary: primary,
                textMain: textMain,
                onChanged: (v) => setState(() => _showDistance = v),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              _switchRow(
                icon: Icons.lock_outline_rounded,
                label: zh ? "锁定罗盘（暂停旋转）" : "قفل البوصلة",
                value: _compassLocked,
                primary: primary,
                textMain: textMain,
                onChanged: (v) => setState(() => _compassLocked = v),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 48,
                endIndent: 16,
                color: border,
              ),
              _switchRow(
                icon: Icons.analytics_outlined,
                label: zh ? "高级传感器数据" : "عرض الإحصائيات المتقدمة",
                value: _showAdvancedStats,
                primary: primary,
                textMain: textMain,
                onChanged: (v) => setState(() => _showAdvancedStats = v),
              ),
              if (_showAdvancedStats)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.black.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _miniMetric(
                            label: zh ? "更新频率" : "التردد",
                            value: "${_updateFrequency.toStringAsFixed(1)} Hz",
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ),
                        Expanded(
                          child: _miniMetric(
                            label: zh ? "估算磁偏角" : "الانحراف",
                            value: declText,
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ),
                        Expanded(
                          child: _miniMetric(
                            label: zh ? "对准次数" : "المحاذاة",
                            value: "$_alignmentCount",
                            textMain: textMain,
                            textSub: textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Divider(height: 1, thickness: 0.7, color: border),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _shareQiblaInfo(guidance, state),
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: Text(
                          zh ? "分享朝向信息" : "مشاركة",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textMain,
                          side: BorderSide(color: border, width: 0.9),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _resetStatistics,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: Text(
                          zh ? "重置统计" : "إعادة تعيين",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Gap(14),

        // 6. Algorithm Summary & Authoritative Sources Card
        _editorialCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_outlined, size: 19, color: primary),
                  const Gap(8),
                  Text(
                    zh ? "算法与数据来源" : "الخوارزمية ومصادر البيانات",
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                  ),
                ],
              ),
              const Gap(12),
              _algoRow(
                title: zh ? "天房基准坐标" : "إحداثيات الكعبة",
                detail: zh
                    ? "21.422487°N, 39.826206°E（麦加禁寺天房）"
                    : "21.422487°N, 39.826206°E (المسجد الحرام)",
                textMain: textMain,
                textSub: textSub,
              ),
              const Gap(8),
              _algoRow(
                title: zh ? "方位角计算" : "حساب زاوية القبلة",
                detail: zh
                    ? "球面大圆初始方位角公式（Spherical Great-Circle Bearing，由 adhan_dart 计算真北方位）"
                    : "معادلة الدائرة العظمى الكروية عبر مكتبة adhan_dart نسبةً إلى الشمال الحقيقي",
                textMain: textMain,
                textSub: textSub,
              ),
              const Gap(8),
              _algoRow(
                title: zh ? "磁偏角校正" : "تصحيح الانحراف المغناطيسي",
                detail: zh
                    ? "内置 4 阶球谐地磁模型 WMM2025（Epoch 2025.0，来源：NOAA/NCEI & BGS），当前位置估算约 $declText"
                    : "نموذج المجال المغناطيسي العالمي WMM2025 (NOAA/NCEI & BGS)، التقدير الحالي: $declText",
                textMain: textMain,
                textSub: textSub,
              ),
              const Gap(8),
              _algoRow(
                title: zh ? "距离与平滑" : "المسافة والتنعيم",
                detail: zh
                    ? "Haversine 球面距离公式（R = 6371 km）+ 指数移动平均滤波（EMA, α = 0.5）防抖"
                    : "معادلة Haversine للمسافة الكروية (R = 6371 كم) مع مرشح EMA (α = 0.5)",
                textMain: textMain,
                textSub: textSub,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricCell({
    required String label,
    required String value,
    required String sub,
    required Color valueColor,
    required Color textSub,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
          const Gap(6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontFeatures: const [FontFeature.tabularFigures()],
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const Gap(4),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: 11.5,
              color: textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required String label,
    required Color primary,
    required Color textMain,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 0.8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: primary),
              const Gap(6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchRow({
    required IconData icon,
    required String label,
    required bool value,
    required Color primary,
    required Color textMain,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: primary),
          const Gap(12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: "NotoSans",
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: textMain,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _miniMetric({
    required String label,
    required String value,
    required Color textMain,
    required Color textSub,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontFeatures: const [FontFeature.tabularFigures()],
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
        const Gap(2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 11,
            color: textSub,
          ),
        ),
      ],
    );
  }

  Widget _algoRow({
    required String title,
    required String detail,
    required Color textMain,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: textMain,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 12,
            height: 1.5,
            color: textSub,
          ),
        ),
      ],
    );
  }

  Widget _buildUnavailableState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 46, color: Theme.of(context).colorScheme.primary),
            const Gap(14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: "NotoSans",
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Gap(8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: "NotoSans",
                fontSize: 13,
                height: 1.6,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(QiblaGuidance guidance, Color primary) {
    switch (guidance.alignment) {
      case QiblaAlignment.aligned:
        return primary;
      case QiblaAlignment.close:
        return const Color(0xFFC6922D);
      case QiblaAlignment.adjusting:
        return const Color(0xFF6B7280);
    }
  }

  String _statusLabel(QiblaGuidance guidance, bool zh) {
    switch (guidance.alignment) {
      case QiblaAlignment.aligned:
        return zh ? "已对准朝向" : "محاذاة ممتازة";
      case QiblaAlignment.close:
        return zh ? "接近朝向" : "قريب جدًا";
      case QiblaAlignment.adjusting:
        return zh ? "请调整方向" : "يحتاج ضبط";
    }
  }

  String _guidanceText(QiblaGuidance guidance, bool zh) {
    if (guidance.isAligned) {
      return zh ? "正前方即麦加天房朝向" : "القبلة أمامك الآن";
    }
    final deg = guidance.absoluteDifference.round();
    if (guidance.turn == QiblaTurn.right) {
      return zh ? "请向右转 $deg°" : "لف يمين $deg°";
    }
    if (guidance.turn == QiblaTurn.left) {
      return zh ? "请向左转 $deg°" : "لف يسار $deg°";
    }
    return zh ? "保持手机平稳" : "ثبّت الهاتف";
  }

  String _cardinal(double degrees, bool zh) {
    final dirs = zh
        ? const ["正北", "东北", "正东", "东南", "正南", "西南", "正西", "西北"]
        : const [
            "شمال",
            "شمال شرقي",
            "شرق",
            "جنوب شرقي",
            "جنوب",
            "جنوب غربي",
            "غرب",
            "شمال غربي",
          ];
    return dirs[((degrees + 22.5) / 45).floor() % 8];
  }
}

class _CompassPainter extends CustomPainter {
  final BuildContext context;
  final double kaabaAngle;
  final ThemeState themeState;
  final AppLocalizations appLocalizations;

  _CompassPainter({
    required this.context,
    required this.kaabaAngle,
    required this.themeState,
    required this.appLocalizations,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    canvas.translate(center.dx, center.dy);

    final Paint degreeAnglePaint = Paint();
    final Color grayColor = Theme.of(context).brightness != Brightness.light
        ? Colors.grey.shade500
        : Colors.grey.shade700;

    canvas.drawCircle(
      const Offset(0, 0),
      22,
      degreeAnglePaint..color = grayColor.withValues(alpha: 0.25),
    );

    final double radius = size.width / 2;
    final double kRad = vector.radians(kaabaAngle);
    final double maxX = math.sin(kRad) * (radius - 26);
    final double maxY = -math.cos(kRad) * (radius - 26);

    canvas.drawLine(
      Offset(maxX, maxY),
      const Offset(0, 0),
      degreeAnglePaint
        ..color = themeState.primary.withValues(alpha: 0.25)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.drawLine(
      Offset(maxX, maxY),
      const Offset(0, 0),
      degreeAnglePaint
        ..color = themeState.primary
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..maskFilter = null,
    );

    for (int degree = 0; degree < 360; degree += 2) {
      final bool is30 = degree % 30 == 0;
      final bool is90 = degree % 90 == 0;
      double length = 5;

      degreeAnglePaint
        ..color = grayColor.withValues(alpha: 0.6)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1;

      if (is30) {
        length = 10;
        degreeAnglePaint
          ..color = themeState.primary
          ..strokeWidth = 2;
      }
      if (is90) {
        length = 14;
        degreeAnglePaint
          ..color = themeState.primary
          ..strokeWidth = 2.6;
      }

      final double r = vector.radians(degree.toDouble());
      final double ox = math.sin(r) * radius;
      final double oy = -math.cos(r) * radius;
      final double ix = math.sin(r) * (radius - length);
      final double iy = -math.cos(r) * (radius - length);
      canvas.drawLine(Offset(ox, oy), Offset(ix, iy), degreeAnglePaint);

      if (is30) {
        canvas.save();
        final tp = TextPainter(
          text: TextSpan(
            text: localizedNumber(context, degree),
            style: TextStyle(
              fontSize: is90 ? 13 : 11,
              color: is90 ? themeState.primary : grayColor,
              fontWeight: is90 ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.rotate(r);
        tp.paint(canvas, Offset(-tp.width / 2, -(radius - 23)));

        if (is90) {
          final dirs = [
            appLocalizations.north,
            appLocalizations.east,
            appLocalizations.south,
            appLocalizations.west,
          ];
          final dp = TextPainter(
            text: TextSpan(
              text: dirs[degree ~/ 90],
              style: TextStyle(
                fontSize: 16,
                color: themeState.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
          )..layout();
          dp.paint(canvas, Offset(-dp.width / 2, -(radius - 46)));
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CompassPainter oldDelegate) {
    return oldDelegate.kaabaAngle != kaabaAngle ||
        oldDelegate.themeState.primary != themeState.primary;
  }
}

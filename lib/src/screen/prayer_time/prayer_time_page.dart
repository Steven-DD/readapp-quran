import "package:al_furkan/src/screen/location_handler/cubit/location_data_qibla_data_cubit.dart";
import "package:al_furkan/src/screen/location_handler/location_aquire.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/location_handler/widgets/location_waiting_view.dart";
import "package:al_furkan/src/screen/prayer_time/time_list_of_prayers.dart";
import "package:al_furkan/src/screen/mushaf/widgets/wahy_side_drawer.dart";
import "package:al_furkan/src/screen/prayer_time/prayer_settings_screen.dart";
import "package:al_furkan/src/theme/app_colors.dart";

import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";

class PrayerTimePage extends StatefulWidget {
  final bool embeddedInShell;
  final double bottomNavInset;
  final bool isActiveTab;

  const PrayerTimePage({
    super.key,
    this.embeddedInShell = false,
    this.bottomNavInset = 0,
    this.isActiveTab = true,
  });

  @override
  State<PrayerTimePage> createState() => _PrayerTimePageState();
}

class _PrayerTimePageState extends State<PrayerTimePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ValueNotifier<int> _settingsRevision = ValueNotifier<int>(0);

  @override
  void dispose() {
    _settingsRevision.dispose();
    super.dispose();
  }

  Future<void> _openPrayerSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrayerSettingsScreen()),
    );
    if (mounted) _settingsRevision.value++;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final onBg = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: bg,
      drawer: widget.embeddedInShell
          ? null
          : WahySideDrawer(
              primary: cs.primary,
              onOpenIndex: () {},
              onJumpToAyah: (_) {},
            ),
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          UiL10n.zhEnabled ? "礼拜时间" : UiL10n.t(context, "مواقيت الصلاة"),
          style: TextStyle(
            fontFamily: "NotoSans",
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: onBg,
          ),
        ),
        leading: widget.embeddedInShell
            ? null
            : IconButton(
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: Icon(Icons.menu_rounded, color: primary),
                tooltip: UiL10n.t(context, "القائمة الرئيسية"),
              ),
        actions: [
          if (widget.embeddedInShell)
            IconButton(
              onPressed: _openPrayerSettings,
              icon: Icon(Icons.tune_rounded, color: primary, size: 22),
              tooltip: UiL10n.zhEnabled ? "礼拜计算与提醒" : "إعدادات التنبيه والحساب",
            ),
        ],
      ),
      body: BlocBuilder<
        LocationQiblaPrayerDataCubit,
        LocationQiblaPrayerDataState
      >(
        builder: (context, state) {
          final zh = UiL10n.zhEnabled;
          if (state.isGettingLocation && state.latLon == null) {
            return LocationWaitingView(
              title: zh ? "正在获取当前位置..." : "جاري تحديد موقعك...",
              subtitle: zh
                  ? "定位完成后将自动计算礼拜时间与附近清真寺"
                  : "سيتم حساب مواقيت الصلاة والمساجد القريبة تلقائياً بعد اكتمال تحديد الموقع",
            );
          }
          if (state.latLon == null) {
            return const LocationAcquire();
          }
          return TimeListOfPrayers(
            bottomNavInset: widget.bottomNavInset,
            isActiveTab: widget.isActiveTab,
            settingsRevision: _settingsRevision,
            onOpenSettings: _openPrayerSettings,
          );
        },
      ),
    );
  }
}

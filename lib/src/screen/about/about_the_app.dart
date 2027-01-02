import 'dart:ui' as ui;
import 'package:al_furkan/src/core/update/app_update_dialog.dart';
import 'package:al_furkan/src/core/update/app_update_models.dart';
import 'package:al_furkan/src/core/update/app_update_service.dart';
import 'package:al_furkan/src/theme/controller/theme_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:simple_icons/simple_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import "package:al_furkan/src/utils/ui_l10n.dart";

class AboutAppPage extends StatefulWidget {
  const AboutAppPage({super.key});

  @override
  State<AboutAppPage> createState() => _AboutAppPageState();
}

class _AboutAppPageState extends State<AboutAppPage> {
  String _appVersion = UiL10n.tStatic("جاري التحميل...");

  @override
  void initState() {
    super.initState();
    _loadVersion();
    AppUpdateService.instance.init();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(
        () => _appVersion = UiL10n.fmtStatic(
          "الإصدار {ver} ({build})",
          {"ver": info.version, "build": info.buildNumber},
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeState = context.watch<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final primary = themeState.primary;

    return Scaffold(
      backgroundColor: isDark ? Theme.of(context).colorScheme.surface : const Color(0xFFF9F6F0),
      body: Stack(
        children: [
          if (isDark)
            Positioned(
              top: -100,
              right: -100,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary.withValues(alpha: 0.15),
                ),
              ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.2, 1.2),
                    duration: const Duration(seconds: 4),
                    curve: Curves.easeInOutSine,
                  ),
            ),
          if (isDark)
            Positioned(
              bottom: -150,
              left: -50,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary.withValues(alpha: 0.08),
                ),
              ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scale(
                    begin: const Offset(1.2, 1.2),
                    end: const Offset(0.8, 0.8),
                    duration: const Duration(seconds: 6),
                    curve: Curves.easeInOutSine,
                  ),
            ),

          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                pinned: true,
                stretch: true,
                expandedHeight: 280,
                leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: isDark ? Colors.white : Colors.black,
                      size: 18,
                    ),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Subtly blurred backdrop for the top
                      Positioned.fill(
                        child: ClipRect(
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                            child: Container(color: Colors.transparent),
                          ),
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Gap(40),
                          Container(
                            width: 110,
                            height: 110,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.3),
                                  blurRadius: 40,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: Image.asset(
                                "assets/img/Quran_Logo_v3.jpg",
                                fit: BoxFit.cover,
                              ),
                            ),
                          )
                              .animate()
                              .scale(
                                begin: const Offset(0.8, 0.8),
                                curve: Curves.easeOutBack,
                                duration: const Duration(milliseconds: 700),
                              )
                              .fadeIn(),
                          const Gap(16),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              UiL10n.t(context, "الفُرقان"),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ).animate().fadeIn(delay: const Duration(milliseconds: 200)),
                          const Gap(6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: primary.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _appVersion,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primary,
                              ),
                            ),
                          ).animate().fadeIn(delay: const Duration(milliseconds: 300)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildGlassCard(
                      isDark: isDark,
                      primary: primary,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.favorite_rounded, color: primary, size: 24),
                              const Gap(8),
                              Text(
                                UiL10n.t(context, "رسالة التطبيق"),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const Gap(12),
                          Text(
                            UiL10n.t(
                              context,
                              "هذا العمل صدقة جارية خالصة لوجه الله تعالى. التطبيق مجاني بالكامل، لا يحتوي على إعلانات، ومتاح للجميع للنفع والانتفاع بكتاب الله.",
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.8,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ).animate().slideY(begin: 0.2).fadeIn(duration: const Duration(milliseconds: 500)),
                    
                    const Gap(20),

                    _buildUpdateCard(isDark: isDark, primary: primary)
                        .animate()
                        .slideY(begin: 0.2)
                        .fadeIn(
                          delay: const Duration(milliseconds: 60),
                          duration: const Duration(milliseconds: 500),
                        ),

                    const Gap(20),

                    InkWell(
                      onTap: () => launchUrl(
                        Uri.parse("https://github.com/Steven-DD/readapp-quran"),
                        mode: LaunchMode.externalApplication,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              isDark ? const Color(0xFF2C2C2C) : const Color(0xFFFFFFFF),
                              isDark ? const Color(0xFF1F1F1F) : const Color(0xFFF0F0F0),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.05),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                              ),
                              child: Icon(SimpleIcons.github, color: isDark ? Colors.white : Colors.black, size: 30),
                            ),
                            const Gap(16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    UiL10n.t(context, "الكود المصدري المفتوح"),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: isDark ? Colors.white : Colors.black,
                                    ),
                                  ),
                                  Text(
                                    "GitHub Repository",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.1,
                                      color: isDark ? Colors.white60 : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: isDark ? Colors.white38 : Colors.black38,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ).animate().slideY(begin: 0.2).fadeIn(delay: const Duration(milliseconds: 100), duration: const Duration(milliseconds: 500)),

                    const Gap(40),
                  ]),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _onCheckUpdateTap() async {
    final svc = AppUpdateService.instance;
    final outcome = await svc.checkForUpdate(manual: true);
    if (!mounted) return;
    final zh = UiL10n.zhEnabled;
    switch (outcome) {
      case UpdateCheckOutcome.available:
        final info = svc.state.availableUpdate;
        if (info != null) {
          await showAppUpdateDialog(context, info, service: svc);
        }
        return;
      case UpdateCheckOutcome.upToDate:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(zh ? "当前已是最新版本" : "أنت على أحدث إصدار")),
        );
        return;
      case UpdateCheckOutcome.unsupportedPlatform:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              zh
                  ? "当前平台暂不支持应用内更新，请前往 GitHub Releases 查看"
                  : "التحديث داخل التطبيق غير مدعوم على هذه المنصة",
            ),
          ),
        );
        return;
      case UpdateCheckOutcome.error:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              svc.state.errorMessage ??
                  (zh ? "检查更新失败，请检查网络连接" : "تعذر التحقق من التحديثات"),
            ),
          ),
        );
        return;
      case UpdateCheckOutcome.skipped:
        return;
    }
  }

  Widget _buildUpdateCard({required bool isDark, required Color primary}) {
    final zh = UiL10n.zhEnabled;
    final textMain = isDark ? Colors.white : Colors.black87;
    final textMuted = isDark ? Colors.white60 : Colors.black54;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return ListenableBuilder(
      listenable: AppUpdateService.instance,
      builder: (context, _) {
        final state = AppUpdateService.instance.state;
        final isChecking = state.stage == AppUpdateStage.checking;
        final available = state.availableUpdate;

        final String checkSubtitle;
        if (isChecking) {
          checkSubtitle = zh ? "正在检查新版本…" : "جارٍ التحقق…";
        } else if (available != null) {
          final sizeText = available.isIncremental
              ? (zh
                  ? "增量 ${formatUpdateBytes(available.downloadSize)}"
                  : formatUpdateBytes(available.downloadSize))
              : formatUpdateBytes(available.manifest.fullApk.size);
          checkSubtitle = zh
              ? "发现新版本 v${available.manifest.latestVersionName} · $sizeText"
              : "إصدار جديد v${available.manifest.latestVersionName} · $sizeText";
        } else if (state.stage == AppUpdateStage.upToDate) {
          checkSubtitle = zh ? "当前已是最新版本" : "أنت على أحدث إصدار";
        } else {
          checkSubtitle = zh ? "点击检查是否有新版本" : "اضغط للتحقق من التحديثات";
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : Colors.white.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                ),
              ),
              child: Column(
                children: [
                  InkWell(
                    onTap: isChecking ? null : _onCheckUpdateTap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.system_update_rounded,
                              color: primary,
                              size: 20,
                            ),
                          ),
                          const Gap(14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  zh ? "检查更新" : "التحقق من التحديثات",
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: textMain,
                                  ),
                                ),
                                const Gap(2),
                                Text(
                                  checkSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isChecking)
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(primary),
                              ),
                            )
                          else if (available != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                zh ? "新版本" : "جديد",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            )
                          else
                            Icon(
                              Icons.chevron_right_rounded,
                              color: isDark ? Colors.white38 : Colors.black38,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: 0.8,
                    indent: 70,
                    endIndent: 16,
                    color: dividerColor,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.autorenew_rounded,
                            color: primary,
                            size: 20,
                          ),
                        ),
                        const Gap(14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                zh ? "启动时自动检查更新" : "التحقق التلقائي عند التشغيل",
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: textMain,
                                ),
                              ),
                              const Gap(2),
                              Text(
                                zh ? "每 24 小时静默检查一次，不打扰阅读" : "فحص هادئ كل 24 ساعة",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: state.autoCheckEnabled,
                          activeTrackColor: primary,
                          onChanged: (val) =>
                              AppUpdateService.instance.setAutoCheckEnabled(val),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGlassCard({
    required bool isDark,
    required Color primary,
    required Widget child,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

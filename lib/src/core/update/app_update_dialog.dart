import "package:al_furkan/src/core/update/app_update_models.dart";
import "package:al_furkan/src/core/update/app_update_service.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

bool _isUpdateDialogOpen = false;

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateAvailableInfo info, {
  AppUpdateService? service,
}) async {
  if (_isUpdateDialogOpen) return;
  _isUpdateDialogOpen = true;
  final svc = service ?? AppUpdateService.instance;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: !info.forceUpdate,
      builder: (dialogContext) => _AppUpdateDialog(
        info: info,
        service: svc,
      ),
    );
  } finally {
    _isUpdateDialogOpen = false;
  }
}

class _AppUpdateDialog extends StatelessWidget {
  final AppUpdateAvailableInfo info;
  final AppUpdateService service;

  const _AppUpdateDialog({
    required this.info,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final zh = UiL10n.zhEnabled;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final state = service.state;
        final stage = state.stage;
        final isBusy = stage == AppUpdateStage.downloading ||
            stage == AppUpdateStage.patching ||
            stage == AppUpdateStage.verifying;
        final canDismiss = !info.forceUpdate &&
            stage != AppUpdateStage.patching &&
            stage != AppUpdateStage.verifying;

        final showIncremental = state.fallbackNotice == null &&
            (state.usingIncremental || info.isIncremental);
        final badgeBg = showIncremental
            ? primary.withValues(alpha: 0.14)
            : (isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06));
        final badgeFg = showIncremental ? primary : textMuted;
        final sizeLabel = showIncremental
            ? (zh
                ? "增量更新 · ${formatUpdateBytes(info.downloadSize)}（省 ${formatUpdateBytes(info.savedBytes)}）"
                : "تحديث تفاضلي · ${formatUpdateBytes(info.downloadSize)}")
            : (zh
                ? "完整安装包 · ${formatUpdateBytes(info.manifest.fullApk.size)}"
                : "الحزمة الكاملة · ${formatUpdateBytes(info.manifest.fullApk.size)}");

        return PopScope(
          canPop: canDismiss,
          child: Dialog(
            backgroundColor: bg,
            insetPadding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: border, width: 0.8),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.system_update_rounded,
                            color: primary,
                            size: 22,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                zh ? "发现新版本" : "تحديث جديد متاح",
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textMain,
                                ),
                              ),
                              const Gap(2),
                              Text(
                                "v${info.currentVersionName} → v${info.manifest.latestVersionName}",
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Gap(14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            showIncremental
                                ? Icons.bolt_rounded
                                : Icons.download_for_offline_outlined,
                            size: 15,
                            color: badgeFg,
                          ),
                          const Gap(4),
                          Flexible(
                            child: Text(
                              sizeLabel,
                              style: TextStyle(
                                fontFamily: "NotoSans",
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.fallbackNotice != null) ...[
                      const Gap(10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.35),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          state.fallbackNotice!,
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12,
                            color: textMain,
                          ),
                        ),
                      ),
                    ],
                    if (info.manifest.releaseNotes.isNotEmpty) ...[
                      const Gap(14),
                      Text(
                        zh ? "更新内容" : "ما الجديد",
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                      const Gap(6),
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final note in info.manifest.releaseNotes)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "•  ",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: primary,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          note,
                                          style: TextStyle(
                                            fontFamily: "NotoSans",
                                            fontSize: 13,
                                            height: 1.45,
                                            color: textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (isBusy) ...[
                      const Gap(16),
                      LinearProgressIndicator(
                        value: stage == AppUpdateStage.downloading
                            ? state.progress
                            : null,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(999),
                        backgroundColor: primary.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation<Color>(primary),
                      ),
                      const Gap(8),
                      Text(
                        _busyStatusText(state, zh),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 12,
                          color: textMuted,
                        ),
                      ),
                    ],
                    if (stage == AppUpdateStage.needPermission) ...[
                      const Gap(14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.25),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          zh
                              ? "需要开启“允许安装未知应用”权限才能继续更新，开启后返回点击“立即安装”即可，无需重新下载。"
                              : "يرجى تفعيل إذن تثبيت التطبيقات من مصادر غير معروفة ثم العودة والنقر على تثبيت.",
                          style: TextStyle(
                            fontFamily: "NotoSans",
                            fontSize: 12.5,
                            height: 1.45,
                            color: textMain,
                          ),
                        ),
                      ),
                    ],
                    if (stage == AppUpdateStage.error &&
                        state.errorMessage != null) ...[
                      const Gap(14),
                      Text(
                        state.errorMessage!,
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const Gap(18),
                    _buildActions(context, state, primary, zh),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _busyStatusText(AppUpdateState state, bool zh) {
    switch (state.stage) {
      case AppUpdateStage.downloading:
        final percent = state.progress != null
            ? "${(state.progress! * 100).round()}%"
            : "";
        final pkgLabel = state.usingIncremental
            ? (zh ? "增量补丁" : "التحديث التفاضلي")
            : (zh ? "完整安装包" : "الحزمة الكاملة");
        if (state.totalBytes > 0) {
          return zh
              ? "正在下载$pkgLabel $percent（${formatUpdateBytes(state.downloadedBytes)} / ${formatUpdateBytes(state.totalBytes)}）"
              : "جارٍ تنزيل $pkgLabel $percent";
        }
        return zh ? "正在下载$pkgLabel $percent…" : "جارٍ التنزيل…";
      case AppUpdateStage.patching:
        return zh ? "正在合成新版安装包…" : "جارٍ دمج التحديث…";
      case AppUpdateStage.verifying:
        return zh ? "正在校验文件完整性…" : "جارٍ التحقق من الملف…";
      default:
        return "";
    }
  }

  Widget _buildActions(
    BuildContext context,
    AppUpdateState state,
    Color primary,
    bool zh,
  ) {
    switch (state.stage) {
      case AppUpdateStage.downloading:
        return Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            onPressed: service.cancelActiveDownload,
            child: Text(zh ? "取消下载" : "إلغاء"),
          ),
        );
      case AppUpdateStage.patching:
      case AppUpdateStage.verifying:
        return const SizedBox.shrink();
      case AppUpdateStage.needPermission:
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => service.openInstallPermissionSettings(),
              child: Text(zh ? "前往设置开启" : "فتح الإعدادات"),
            ),
            const Gap(8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: primary),
              onPressed: () => service.retryInstallReadyApk(),
              child: Text(zh ? "立即安装" : "تثبيت الآن"),
            ),
          ],
        );
      case AppUpdateStage.readyToInstall:
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (!info.forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(zh ? "关闭" : "إغلاق"),
              ),
            const Gap(8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: primary),
              onPressed: () => service.retryInstallReadyApk(),
              child: Text(zh ? "重新拉起安装" : "إعادة التثبيت"),
            ),
          ],
        );
      case AppUpdateStage.error:
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (!info.forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(zh ? "关闭" : "إغلاق"),
              ),
            const Gap(8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: primary),
              onPressed: () => service.startUpdate(info),
              child: Text(zh ? "重试" : "إعادة المحاولة"),
            ),
          ],
        );
      default:
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 6,
          runSpacing: 6,
          children: [
            if (!info.forceUpdate)
              TextButton(
                onPressed: () async {
                  await service.ignoreVersion(info.manifest.latestVersionCode);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(zh ? "忽略此版本" : "تجاهل الإصدار"),
              ),
            if (!info.forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(zh ? "暂不更新" : "لاحقًا"),
              ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: primary),
              onPressed: () => service.startUpdate(info),
              child: Text(zh ? "立即更新" : "تحديث الآن"),
            ),
          ],
        );
    }
  }
}

import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

/// Editorial waiting card shown while GPS positioning or compass initialization
/// is in progress so location-dependent features wait cleanly before rendering.
class LocationWaitingView extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool compact;
  final String? actionLabel;
  final VoidCallback? onAction;

  const LocationWaitingView({
    super.key,
    required this.title,
    required this.subtitle,
    this.compact = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final content = Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 18 : 24,
        vertical: compact ? 20 : 28,
      ),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 44 : 56,
            height: compact ? 44 : 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: compact ? 20 : 24,
              height: compact ? 20 : 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: primary,
              ),
            ),
          ),
          Gap(compact ? 12 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: compact ? 15 : 17,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          const Gap(6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: "NotoSans",
              fontSize: compact ? 12.5 : 13.5,
              height: 1.5,
              color: textSub,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const Gap(16),
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (compact) return Center(child: content);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: content,
      ),
    );
  }
}

/// Compact inline banner placed under page headers while refreshing GPS location.
class LocationWaitingBanner extends StatelessWidget {
  final String message;

  const LocationWaitingBanner({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.35 : 0.25),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: primary,
                  ),
                ),
                const Gap(10),
                Expanded(
                  child: Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                ),
              ],
            ),
          ),
          LinearProgressIndicator(
            minHeight: 2.5,
            backgroundColor: border,
            valueColor: AlwaysStoppedAnimation<Color>(primary),
          ),
        ],
      ),
    );
  }
}

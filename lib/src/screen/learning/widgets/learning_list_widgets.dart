import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";

/// Unified editorial search bar for Learning module screens (L1 & L2).
class LearningSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final String hintText;
  final String query;

  const LearningSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hintText,
    required this.query,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 0.8),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(
          fontFamily: "NotoSans",
          color: textMain,
          fontSize: 14.5,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            fontFamily: "NotoSans",
            color: textSub,
            fontSize: 14,
          ),
          prefixIcon: Icon(Icons.search_rounded, color: primary),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, color: textSub),
                  onPressed: () {
                    controller.clear();
                    if (onClear != null) {
                      onClear!();
                    } else {
                      onChanged("");
                    }
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
        ),
      ),
    );
  }
}

/// Unified L1 flat grouped list card (`18px` radius, `0.8px` hairline border).
class LearningFlatGroupCard extends StatelessWidget {
  final List<Widget> children;

  const LearningFlatGroupCard({
    super.key,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.7,
                indent: 54,
                endIndent: 16,
                color: border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Unified L1 flat list row used across Azkar, Hadith, and Sunnah hubs.
class LearningFlatRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final String? badgeText;
  final Color? badgeColor;
  final bool isLoading;

  const LearningFlatRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.badgeText,
    this.badgeColor,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final resolvedBadgeColor = badgeColor ?? primary;

    return InkWell(
      onTap: isLoading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Icon(icon, size: 21, color: primary),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontSize: 12,
                      color: textSub,
                    ),
                  ),
                ],
              ),
            ),
            if (isLoading) ...[
              const Gap(8),
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: primary,
                ),
              ),
            ] else if (badgeText != null && badgeText!.isNotEmpty) ...[
              const Gap(8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: resolvedBadgeColor.withValues(
                    alpha: isDark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText!,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: resolvedBadgeColor,
                  ),
                ),
              ),
            ],
            const Gap(4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: textSub.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unified L2 sub-page AppBar aligned with `AppColors`.
PreferredSizeWidget learningSubPageAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
  final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;

  return AppBar(
    backgroundColor: bg,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: true,
    leading: IconButton(
      icon: Icon(Icons.arrow_back_ios_rounded, size: 20, color: textMain),
      onPressed: () => Navigator.of(context).pop(),
    ),
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: "NotoSans",
        fontWeight: FontWeight.w700,
        fontSize: 17,
        color: textMain,
      ),
    ),
    actions: actions,
  );
}

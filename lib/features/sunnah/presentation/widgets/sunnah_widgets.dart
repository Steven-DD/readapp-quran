import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../core/theme/sunnah_theme.dart';
import "package:al_furkan/src/utils/ui_l10n.dart";

/// Unified editorial Sunnah widgets aligned with `AppColors` & Stitch guide:
/// - Warm Paper / Dark Obsidian surfaces, 18px radius, 0.8px hairline borders
/// - Zero drop shadows, calm Pine Sage & Ochre Gold accents
/// - Consistent typography matching SettingsHubScreen & HadithHubScreen

class SunnahIntroCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isDark;

  const SunnahIntroCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primary = SunnahTheme.getPrimaryColor(isDark);
    return Semantics(
      label: '$title. $description',
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: primary.withValues(alpha: isDark ? 0.28 : 0.22),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: isDark ? const Color(0xFF15130E) : Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'NotoSans',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: SunnahTheme.getTextPrimaryColor(isDark),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: SunnahTheme.getTextSecondaryColor(isDark),
                height: 1.72,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SunnahImportanceCard extends StatelessWidget {
  final bool isDark;

  const SunnahImportanceCard({
    super.key,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final gold = SunnahTheme.getGoldColor(isDark);
    return Semantics(
      label: UiL10n.t(context, 'فضل الصلاة'),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: SunnahTheme.getSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: SunnahTheme.getBorderColor(isDark),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: isDark ? 0.16 : 0.11),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.star_outline_rounded,
                    color: gold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    UiL10n.t(context, 'فضل الصلاة'),
                    style: TextStyle(
                      fontFamily: 'NotoSans',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: SunnahTheme.getTextPrimaryColor(isDark),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildHadithBox(
              UiL10n.t(
                context,
                'عن أبي هريرة رضي الله عنه قال: سمعت رسول الله ﷺ يقول: "أرأيتم لو أن نهراً بباب أحدكم يغتسل منه كل يوم خمس مرات، هل يبقى من درنه شيء؟" قالوا: لا يبقى من درنه شيء. قال: "فذلك مثل الصلوات الخمس، يمحو الله بهن الخطايا"',
              ),
              UiL10n.t(context, 'متفق عليه'),
              gold,
              isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHadithBox(
    String hadith,
    String source,
    Color gold,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: isDark ? 0.10 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: gold.withValues(alpha: isDark ? 0.24 : 0.20),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_quote_rounded, color: gold, size: 17),
              const SizedBox(width: 6),
              Text(
                UiL10n.tStatic("حديث شريف"),
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hadith,
            style: TextStyle(
              fontFamily: 'NotoSans',
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: SunnahTheme.getTextPrimaryColor(isDark),
              height: 1.75,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: gold.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              source,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: gold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SunnahSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isDark;

  const SunnahSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final muted = SunnahTheme.getTextSecondaryColor(isDark);
    return Semantics(
      header: true,
      label: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Icon(icon, color: muted, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SunnahStepCard extends StatelessWidget {
  final int number;
  final String title;
  final String description;
  final String? evidence;
  final String? badgeText;
  final Color? badgeColor;
  final bool isDark;
  final VoidCallback? onShare;

  const SunnahStepCard({
    super.key,
    required this.number,
    required this.title,
    required this.description,
    this.evidence,
    this.badgeText,
    this.badgeColor,
    required this.isDark,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final primary = SunnahTheme.getPrimaryColor(isDark);
    final gold = SunnahTheme.getGoldColor(isDark);
    final resolvedBadgeColor = badgeColor ?? gold;

    return Semantics(
      label: '$title. $description',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: SunnahTheme.getSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: SunnahTheme.getBorderColor(isDark),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.20 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontFamily: 'NotoSans',
                        fontSize: 13.5.sp.clamp(12.0, 15.0),
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'NotoSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SunnahTheme.getTextPrimaryColor(isDark),
                    ),
                  ),
                ),
                if (badgeText != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: resolvedBadgeColor.withValues(
                        alpha: isDark ? 0.18 : 0.10,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        fontFamily: 'NotoSans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: resolvedBadgeColor,
                      ),
                    ),
                  ),
                ],
                if (onShare != null) ...[
                  const SizedBox(width: 2),
                  IconButton(
                    onPressed: onShare,
                    icon: const Icon(Icons.share_outlined),
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    color: primary,
                    tooltip: UiL10n.t(context, "مشاركة"),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: SunnahTheme.getTextSecondaryColor(isDark),
                height: 1.72,
              ),
            ),
            if (evidence != null) ...[
              const SizedBox(height: 10),
              _buildEvidenceBox(evidence!, primary, isDark),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEvidenceBox(String evidence, Color primary, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.10 : 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.22 : 0.16),
          width: 0.8,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_outlined, size: 15, color: primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              evidence,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: primary,
                height: 1.65,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SunnahScholarCard extends StatelessWidget {
  final String scholarName;
  final String? scholarTitle;
  final String statement;
  final bool isDark;

  const SunnahScholarCard({
    super.key,
    required this.scholarName,
    this.scholarTitle,
    required this.statement,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primary = SunnahTheme.getPrimaryColor(isDark);
    return Semantics(
      label: '$scholarName. $statement',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: SunnahTheme.getSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: SunnahTheme.getBorderColor(isDark),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.school_outlined,
                    color: primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scholarName,
                        style: TextStyle(
                          fontFamily: 'NotoSans',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: SunnahTheme.getTextPrimaryColor(isDark),
                        ),
                      ),
                      if (scholarTitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          scholarTitle!,
                          style: TextStyle(
                            fontFamily: 'NotoSans',
                            fontSize: 11.5,
                            color: SunnahTheme.getTextMutedColor(isDark),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              statement,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 13.5,
                color: SunnahTheme.getTextSecondaryColor(isDark),
                height: 1.72,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SunnahBenefitCard extends StatelessWidget {
  final String benefit;
  final bool isDark;

  const SunnahBenefitCard({
    super.key,
    required this.benefit,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primary = SunnahTheme.getPrimaryColor(isDark);
    return Semantics(
      label: benefit,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SunnahTheme.getSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: SunnahTheme.getBorderColor(isDark),
            width: 0.8,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: primary,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                benefit,
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontSize: 13.5,
                  color: SunnahTheme.getTextSecondaryColor(isDark),
                  height: 1.68,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/controller/theme_state.dart";
import "package:al_furkan/src/theme/values/values.dart";
import "package:al_furkan/src/utils/restart_widget.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";

class AppLanguageSettings extends StatefulWidget {
  const AppLanguageSettings({super.key});

  @override
  State<AppLanguageSettings> createState() => _AppLanguageSettingsState();
}

class _AppLanguageSettingsState extends State<AppLanguageSettings> {
  final ScrollController scrollController = ScrollController();

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  Future<void> _onSelectLanguage(
    MyAppLocalization current,
    bool changed,
  ) async {
    await context.read<LanguageCubit>().changeLanguage(current);
    if (!mounted || !changed) return;

    final bool? restartNow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(UiL10n.t(dialogContext, "تم تغيير لغة التطبيق")),
        content: Text(
          UiL10n.t(
            dialogContext,
            "يجب إعادة تشغيل التطبيق لتطبيق التغييرات بالكامل.",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(UiL10n.t(dialogContext, "لاحقاً")),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(UiL10n.t(dialogContext, "إعادة التشغيل الآن")),
          ),
        ],
      ),
    );
    if (restartNow == true && mounted) {
      RestartWidget.restartApp(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeState themeState = context.read<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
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
          l10n.languageSettings,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: textMain,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: border),
        ),
      ),
      body: BlocBuilder<LanguageCubit, MyAppLocalization>(
        builder: (_, languageState) {
          final sortedLanguages = [...usedAppLanguageMap]
            ..sort((a, b) {
              final aCur = a.locale.languageCode ==
                  languageState.locale.languageCode;
              final bCur = b.locale.languageCode ==
                  languageState.locale.languageCode;
              if (aCur != bCur) return aCur ? -1 : 1;
              return 0;
            });
          return Scrollbar(
            controller: scrollController,
            thickness: 6,
            radius: Radius.circular(roundedRadius),
            interactive: true,
            child: ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: sortedLanguages.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, indent: 56, endIndent: 16, color: border),
              itemBuilder: (_, index) {
                final MyAppLocalization current = sortedLanguages[index];
                final selected = languageState.locale.languageCode ==
                    current.locale.languageCode;
                return ListTile(
                  minTileHeight: 52,
                  title: Text(
                    current.native,
                    style: TextStyle(
                      fontFamily: "NotoSans",
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: textMain,
                    ),
                  ),
                  subtitle: Text(current.english),
                  leading: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected
                        ? themeState.primary
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  ),
                  onTap: () {
                    _onSelectLanguage(current, !selected);
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

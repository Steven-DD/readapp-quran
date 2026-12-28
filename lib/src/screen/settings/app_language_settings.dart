import "dart:ui";

import "package:al_furkan/l10n/app_localizations.dart";
import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/resources/translation/languages.dart";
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
  ScrollController scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeState themeState = context.read<ThemeCubit>().state;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        flexibleSpace: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: themeState.mutedGray)),
              ),
            ),
          ),
        ),
        title: Text(l10n.languageSettings),
      ),
      body: BlocBuilder<LanguageCubit, MyAppLocalization>(
        builder: (context, languageState) {
          return Scrollbar(
            controller: scrollController,
            thickness: 10,
            radius: Radius.circular(roundedRadius),
            interactive: true,
            child: ListView.builder(
              controller: scrollController,
              itemCount: usedAppLanguageMap.length,
              itemBuilder: (context, index) {
                final MyAppLocalization current = usedAppLanguageMap[index];
                return Container(
                  color:
                      index % 2 == 1
                          ? themeState.primaryShade100.withValues(alpha: 0.05)
                          : null,
                  child: ListTile(
                    minTileHeight: 40,
                    title: Text(current.native),
                    subtitle: Text(current.english),
                    leading: Icon(
                      languageState.locale.languageCode ==
                              current.locale.languageCode
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: themeState.primary,
                    ),
                    onTap: () async {
                      final bool changed =
                          languageState.locale.languageCode !=
                          current.locale.languageCode;
                      await context.read<LanguageCubit>().changeLanguage(
                            current,
                          );
                      if (!mounted) return;
                      if (changed) {
                        final bool? restartNow = await showDialog<bool>(
                          context: context,
                          barrierDismissible: false,
                          builder: (dialogContext) => AlertDialog(
                            title: Text(
                              UiL10n.t(context, "تم تغيير لغة التطبيق"),
                            ),
                            content: Text(
                              UiL10n.t(
                                context,
                                UiL10n.t(context, "يجب إعادة تشغيل التطبيق لتطبيق التغييرات بالكامل."),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                child: Text(UiL10n.t(context, "لاحقاً")),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                                child: Text(
                                  UiL10n.t(context, "إعادة التشغيل الآن"),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (restartNow == true && mounted) {
                          RestartWidget.restartApp(context);
                        }
                      }
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

import "package:al_furkan/src/resources/translation/languages.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:dartx/dartx.dart";
import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:shared_preferences/shared_preferences.dart";

class LanguageCubit extends Cubit<MyAppLocalization> {
  LanguageCubit(MyAppLocalization initialLocale)
    : super(
        usedAppLanguageMap.firstOrNullWhere(
              (element) =>
                  element.locale.languageCode ==
                  initialLocale.locale.languageCode,
            ) ??
            defaultAppLocalization,
      ) {
    UiL10n.zhEnabled = state.locale.languageCode == "zh";
  }

  static const String _selectedLanguageCodeKey = "selectedLanguageCode";

  Future<void> changeLanguage(MyAppLocalization localeInfo) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _selectedLanguageCodeKey,
      localeInfo.locale.languageCode,
    );

    UiL10n.zhEnabled = localeInfo.locale.languageCode == "zh";
    emit(localeInfo);
    
    // Force app rebuild by emitting again after a short delay
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!isClosed) {
        emit(localeInfo);
      }
    });
  }

  static Future<MyAppLocalization> getInitialLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final languageCode = prefs.getString(_selectedLanguageCodeKey);
    if (languageCode != null) {
      return usedAppLanguageMap.firstOrNullWhere(
            (element) => element.locale.languageCode == languageCode,
          ) ??
          defaultAppLocalization;
    }

    final deviceLanguageCode =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return usedAppLanguageMap.firstOrNullWhere(
          (element) => element.locale.languageCode == deviceLanguageCode,
        ) ??
        defaultAppLocalization;
  }
}

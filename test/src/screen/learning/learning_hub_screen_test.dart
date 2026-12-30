import "package:al_furkan/features/sunnah/presentation/screens/sunnah_prayer_screen_v2.dart";
import "package:al_furkan/src/screen/learning/learning_hub_screen.dart";
import "package:al_furkan/src/screen/prayer_time/sunnah_wudu_page.dart";
import "package:al_furkan/src/theme/app_theme.dart";
import "package:al_furkan/src/theme/controller/theme_cubit.dart";
import "package:al_furkan/src/theme/functions/theme_functions.dart";
import "package:al_furkan/src/utils/ui_l10n.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_screenutil/flutter_screenutil.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  final originalZh = UiL10n.zhEnabled;

  setUp(() async {
    UiL10n.zhEnabled = true;
    SharedPreferences.setMockInitialValues({});
    await ThemeFunctions.initThemeFunction();
  });

  tearDown(() {
    UiL10n.zhEnabled = originalZh;
  });

  testWidgets("LearningHubScreen orders segments 赞词-圣训-圣行 and navigates L1->L2",
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ThemeCubit(),
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const LearningHubScreen(
              embeddedInShell: true,
              bottomNavInset: 64,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    expect(find.text("学习"), findsOneWidget);
    final azkarDx = tester.getTopLeft(find.text("赞词")).dx;
    final hadithDx = tester.getTopLeft(find.text("圣训")).dx;
    final sunnahDx = tester.getTopLeft(find.text("圣行")).dx;
    expect(azkarDx, lessThan(hadithDx));
    expect(hadithDx, lessThan(sunnahDx));

    // Switch to 圣训 (Tab 1)
    await tester.tap(find.text("圣训"));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text("精选圣训"), findsOneWidget);
    expect(find.text("离线内置"), findsNothing);
    expect(find.text("已缓存"), findsWidgets);
    expect(find.text("尊贵的《古兰经》及其知识"), findsOneWidget);
    expect(find.text("生平和历史"), findsOneWidget);

    // Switch to 圣行 (Tab 2)
    await tester.tap(find.text("圣行"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text("拜功圣行"), findsOneWidget);
    expect(find.text("小净圣行"), findsOneWidget);

    // Open standalone Level-2 拜功圣行 page (no nested TabBar, no share icons)
    await tester.tap(find.text("拜功圣行"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SunnahPrayerScreenV2), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byIcon(Icons.share_outlined), findsNothing);
    expect(find.byIcon(Icons.share_rounded), findsNothing);
    expect(find.text("拜功是宗教的支柱"), findsOneWidget);

    // Back to 圣行 L1 and open 小净圣行 L2 (no share icons)
    await tester.tap(find.byIcon(Icons.arrow_back_ios_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text("小净圣行"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SunnahWuduPage), findsOneWidget);
    expect(find.byIcon(Icons.share_outlined), findsNothing);
    expect(find.byIcon(Icons.share_rounded), findsNothing);
  });
}

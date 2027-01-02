import 'package:al_furkan/src/screen/main_shell/main_shell_screen.dart';
import 'package:al_furkan/src/screen/settings/settings_hub_screen.dart';
import 'package:al_furkan/src/theme/app_theme.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final originalZh = UiL10n.zhEnabled;

  setUp(() {
    UiL10n.zhEnabled = true;
  });

  tearDown(() {
    UiL10n.zhEnabled = originalZh;
  });

  group('MainShellBottomNav (4-Tab architecture)', () {
    testWidgets('renders 诵读 / 礼拜 / 学习 / 设置, switches index, and hides smoothly',
        (tester) async {
      int selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: MainShellBottomNav(
                        currentIndex: selected,
                        visible: true,
                        onTap: (i) => setState(() => selected = i),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('诵读'), findsOneWidget);
      expect(find.text('礼拜'), findsOneWidget);
      expect(find.text('学习'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);

      await tester.tap(find.text('礼拜'));
      await tester.pumpAndSettle();
      expect(selected, equals(1));

      await tester.tap(find.text('学习'));
      await tester.pumpAndSettle();
      expect(selected, equals(2));

      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      expect(selected, equals(3));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MainShellBottomNav(
                    currentIndex: 0,
                    visible: false,
                    onTap: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('SettingsHubScreen (3 thematic groups, 8 entries)', () {
    testWidgets('groups all 8 rows cleanly and excludes removed entries',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const SettingsHubScreen(
            embeddedInShell: true,
            bottomNavInset: 64,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final orderedLabels = <String>[
        '阅读与外观',
        '经书与外观设置',
        '桌面小组件工坊',
        '阅读统计',
        '工具与资源',
        '朝向指南针',
        '古兰经资源库',
        '离线诵读下载',
        '通用',
        '语言',
        '关于古兰经诵读',
      ];

      double lastY = -1;
      for (final label in orderedLabels) {
        final finder = find.text(label);
        expect(finder, findsOneWidget, reason: 'Missing label: $label');
        final dy = tester.getTopLeft(finder).dy;
        expect(
          dy,
          greaterThan(lastY),
          reason: '$label should appear below previous item',
        );
        lastY = dy;
      }

      // Removed entries & playlist icon
      expect(find.text('通读计划'), findsNothing);
      expect(find.text('礼拜计算与提醒'), findsNothing);
      expect(find.text('日常提醒与通知'), findsNothing);
      expect(find.text('外观与阅读偏好'), findsNothing);
      expect(find.text('经书与字体设置'), findsNothing);
      expect(find.text('书签与笔记'), findsNothing);
      expect(find.byIcon(Icons.queue_music_rounded), findsNothing);
      // Moved into 学习 → 圣行
      expect(find.text('圣行拜功指南'), findsNothing);
    });

    testWidgets('renders cleanly in dark obsidian theme', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: const SettingsHubScreen(embeddedInShell: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('设置'), findsOneWidget);
    });
  });
}

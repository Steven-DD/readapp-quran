import 'dart:convert';

import 'package:al_furkan/src/core/constants/wahy_assets.dart';
import 'package:al_furkan/src/screen/azkar/azkar_list_screen.dart';
import 'package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart';
import 'package:al_furkan/src/theme/app_colors.dart';
import 'package:al_furkan/src/theme/controller/theme_cubit.dart';
import 'package:al_furkan/src/utils/ui_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';

class AzkarCategoriesScreen extends StatefulWidget {
  final String? initialCategory;
  final bool embeddedInShell;
  final bool showAppBar;
  final double bottomNavInset;

  const AzkarCategoriesScreen({
    super.key,
    this.initialCategory,
    this.embeddedInShell = false,
    this.showAppBar = true,
    this.bottomNavInset = 0,
  });

  @override
  State<AzkarCategoriesScreen> createState() => _AzkarCategoriesScreenState();
}

class _AzkarCategoriesScreenState extends State<AzkarCategoriesScreen> {
  static const List<String> _dailyPriority = <String>[
    "أذكار الصباح",
    "أذكار المساء",
    "أذكار النوم",
  ];

  bool _isLoading = true;
  List<Map<String, dynamic>> _allAzkar = [];
  List<String> _categories = [];
  bool _hasAutoOpened = false;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadAzkarData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> _orderedCategories(List<String> cats) {
    final top = _dailyPriority.where(cats.contains).toList();
    final rest = cats.where((c) => !_dailyPriority.contains(c)).toList();
    return [...top, ...rest];
  }

  List<String> _filteredCategories(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();
    final ordered = _orderedCategories(_categories);
    if (query.isEmpty) return ordered;
    return ordered.where((cat) {
      final localized = UiL10n.t(context, cat).toLowerCase();
      if (localized.contains(query) || cat.toLowerCase().contains(query)) {
        return true;
      }
      return _allAzkar.any((e) {
        if (e['category'] != cat) return false;
        final zh = e['translation_zh']?.toString().toLowerCase() ?? '';
        final descZh = e['description_zh']?.toString().toLowerCase() ?? '';
        final ar = e['zekr']?.toString().toLowerCase() ?? '';
        return zh.contains(query) || descZh.contains(query) || ar.contains(query);
      });
    }).toList();
  }

  Future<void> _loadAzkarData() async {
    try {
      final raw = await rootBundle.loadString(WahyAssets.jsonAzkar);
      final decoded = json.decode(raw);
      final list = List<Map<String, dynamic>>.from(decoded['data']);

      final Set<String> cats = {};
      for (var item in list) {
        if (item['category'] != null) {
          cats.add(item['category'].toString());
        }
      }

      if (mounted) {
        setState(() {
          _allAzkar = list;
          _categories = cats.toList();
          _isLoading = false;
          _errorMessage = _categories.isEmpty
              ? UiL10n.t(context, "لا توجد أذكار متاحة حالياً")
              : null;
        });

        if (widget.initialCategory != null && !_hasAutoOpened) {
          final target = widget.initialCategory!;
          if (_categories.contains(target)) {
            _hasAutoOpened = true;
            final filteredList =
                _allAzkar.where((e) => e['category'] == target).toList();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AzkarListScreen(
                    categoryName: target,
                    azkarList: filteredList,
                    primary: context.read<ThemeCubit>().state.primary,
                  ),
                ),
              );
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading azkar: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = UiL10n.fmtStatic(
            "حصل خطأ أثناء تحميل الأذكار: {e}",
            {"e": e},
          );
        });
      }
    }
  }

  IconData _categoryIcon(String category) {
    if (category.contains("الصباح")) { // ui_l10n:skip
      return Icons.wb_sunny_outlined;
    } else if (category.contains("المساء")) { // ui_l10n:skip
      return Icons.nights_stay_outlined;
    } else if (category.contains("النوم")) { // ui_l10n:skip
      return Icons.bedtime_outlined;
    } else if (category.contains("الصلاة") || category.contains("المسجد")) { // ui_l10n:skip
      return Icons.mosque_outlined;
    } else if (category.contains("الأذان")) { // ui_l10n:skip
      return Icons.wb_twilight_outlined;
    } else if (category.contains("الوضوء") || category.contains("الطهارة")) { // ui_l10n:skip
      return Icons.water_drop_outlined;
    } else if (category.contains("المنزل") || category.contains("البيت")) { // ui_l10n:skip
      return Icons.home_outlined;
    } else if (category.contains("السفر") || category.contains("الركوب")) { // ui_l10n:skip
      return Icons.directions_outlined;
    }
    return Icons.menu_book_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final themeState = context.read<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = themeState.primary;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final textColor = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Directionality(
      textDirection: UiL10n.rtl(context),
      child: Scaffold(
        backgroundColor: bg,
        appBar: widget.showAppBar
            ? learningSubPageAppBar(
                context,
                title: UiL10n.zhEnabled ? "赞词" : UiL10n.t(context, "أذكار المسلم"),
              )
            : null,
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: primary))
            : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: primary,
                          size: 60,
                        ),
                        const Gap(16),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: textColor, fontSize: 16),
                        ),
                        const Gap(20),
                        ElevatedButton(
                          onPressed: () {
                            setState(() => _isLoading = true);
                            _loadAzkarData();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                          ),
                          child: Text(
                            UiL10n.t(context, "إعادة المحاولة"),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  )
                : Builder(
                    builder: (context) {
                      final filteredCategories = _filteredCategories(context);
                      final bottomPad = widget.embeddedInShell
                          ? (widget.bottomNavInset + 24)
                          : 32.0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          children: [
                            const Gap(2),
                            LearningSearchBar(
                              controller: _searchController,
                              query: _searchQuery,
                              hintText: UiL10n.zhEnabled
                                  ? "搜索赞词分类或中文内容..."
                                  : "ابحث في الأذكار...",
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val),
                            ),
                            const Gap(14),
                            Expanded(
                              child: filteredCategories.isEmpty
                                  ? Center(
                                      child: Text(
                                        UiL10n.zhEnabled
                                            ? "未找到匹配的赞词"
                                            : "لا توجد نتائج.",
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 14.5,
                                          color: textSub,
                                        ),
                                      ),
                                    )
                                  : ListView(
                                      physics: const BouncingScrollPhysics(),
                                      padding: EdgeInsets.only(
                                        bottom: bottomPad,
                                      ),
                                      children: [
                                        LearningFlatGroupCard(
                                          children: [
                                            for (final category
                                                in filteredCategories)
                                              LearningFlatRow(
                                                icon: _categoryIcon(category),
                                                title:
                                                    UiL10n.t(context, category),
                                                subtitle: UiL10n.fmt(
                                                  context,
                                                  "{count} ذكر",
                                                  {
                                                    "count": _allAzkar
                                                        .where(
                                                          (e) =>
                                                              e['category'] ==
                                                              category,
                                                        )
                                                        .length,
                                                  },
                                                ),
                                                onTap: () {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  final filteredList = _allAzkar
                                                      .where(
                                                        (e) =>
                                                            e['category'] ==
                                                            category,
                                                      )
                                                      .toList();
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) =>
                                                          AzkarListScreen(
                                                        categoryName: category,
                                                        azkarList: filteredList,
                                                        primary: primary,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

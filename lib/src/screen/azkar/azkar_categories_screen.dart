import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:al_furkan/src/core/constants/wahy_assets.dart';
import 'package:al_furkan/src/theme/controller/theme_cubit.dart';
import 'package:al_furkan/src/screen/azkar/azkar_detail_screen.dart';
import 'package:gap/gap.dart';
import "package:al_furkan/src/utils/ui_l10n.dart";

class AzkarCategoriesScreen extends StatefulWidget {
  final String? initialCategory;
  const AzkarCategoriesScreen({super.key, this.initialCategory});

  @override
  State<AzkarCategoriesScreen> createState() => _AzkarCategoriesScreenState();
}

class _AzkarCategoriesScreenState extends State<AzkarCategoriesScreen> {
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

  List<String> _filteredCategories(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _categories;
    return _categories.where((cat) {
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

        // Auto-open logic
        if (widget.initialCategory != null && !_hasAutoOpened) {
          final target = widget.initialCategory;
          if (_categories.contains(target)) {
            _hasAutoOpened = true;
            final filteredList = _allAzkar.where((e) => e['category'] == target).toList();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AzkarDetailScreen(
                    categoryName: target!,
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

  @override
  Widget build(BuildContext context) {
    final themeState = context.read<ThemeCubit>().state;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = themeState.primary;
    
    final bg = isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF7F1E6);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1B1B1B);

    return Directionality(
      textDirection: UiL10n.rtl(context),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            UiL10n.t(context, "أذكار المسلم"),
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          centerTitle: true,
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: primary))
            : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline_rounded, color: primary, size: 60),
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
                          style: ElevatedButton.styleFrom(backgroundColor: primary),
                          child: Text(
                            UiL10n.t(context, "إعادة المحاولة"),
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  )
                : Builder(
                    builder: (context) {
                      final filteredCategories = _filteredCategories(context);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          children: [
                            const Gap(4),
                            Container(
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (val) =>
                                    setState(() => _searchQuery = val),
                                style: TextStyle(
                                  fontFamily: "NotoSans",
                                  color: textColor,
                                  fontSize: 15,
                                ),
                                decoration: InputDecoration(
                                  hintText: UiL10n.zhEnabled
                                      ? "搜索赞词分类或中文内容..."
                                      : "ابحث في الأذكار...",
                                  hintStyle: TextStyle(
                                    fontFamily: "NotoSans",
                                    color: textColor.withValues(alpha: 0.45),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: primary,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Icons.close_rounded,
                                            color: textColor.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                        )
                                      : null,
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                ),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: filteredCategories.isEmpty
                                  ? Center(
                                      child: Text(
                                        UiL10n.zhEnabled
                                            ? "未找到匹配的赞词"
                                            : "لا توجد نتائج.",
                                        style: TextStyle(
                                          fontFamily: "NotoSans",
                                          fontSize: 15,
                                          color: textColor.withValues(
                                            alpha: 0.6,
                                          ),
                                        ),
                                      ),
                                    )
                                  : ListView.separated(
                                      physics: const BouncingScrollPhysics(),
                                      padding: const EdgeInsets.only(
                                        top: 2,
                                        bottom: 40,
                                      ),
                                      itemCount: filteredCategories.length,
                                      separatorBuilder: (context, index) =>
                                          const Gap(12),
                                      itemBuilder: (context, index) {
                                        final category =
                                            filteredCategories[index];
                                        final count = _allAzkar
                                            .where(
                                              (e) => e['category'] == category,
                                            )
                                            .length;

                                        return _buildCategoryCard(
                                          category: category,
                                          count: count,
                                          primary: primary,
                                          cardColor: cardColor,
                                          textColor: textColor,
                                          onTap: () {
                                            final filteredList = _allAzkar
                                                .where(
                                                  (e) =>
                                                      e['category'] == category,
                                                )
                                                .toList();
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    AzkarDetailScreen(
                                                  categoryName: category,
                                                  azkarList: filteredList,
                                                  primary: primary,
                                                ),
                                              ),
                                            );
                                          },
                                        );
                                      },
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

  Widget _buildCategoryCard({
    required String category,
    required int count,
    required Color primary,
    required Color cardColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    // Generate icons dynamically based on raw Arabic category names
    IconData iconData = Icons.book_rounded;
    if (category.contains("الصباح")) { // ui_l10n:skip
      iconData = Icons.wb_sunny_rounded;
    } else if (category.contains("المساء")) { // ui_l10n:skip
      iconData = Icons.nights_stay_rounded;
    } else if (category.contains("النوم")) { // ui_l10n:skip
      iconData = Icons.bedtime_rounded;
    } else if (category.contains("الصلاة")) { // ui_l10n:skip
      iconData = Icons.mosque_rounded;
    } else if (category.contains("الأذان")) { // ui_l10n:skip
      iconData = Icons.wb_twilight_rounded;
    } else if (category.contains("الوضوء") || category.contains("الطهارة")) { // ui_l10n:skip
      iconData = Icons.water_drop_rounded;
    } else if (category.contains("المنزل") || category.contains("البيت")) { // ui_l10n:skip
      iconData = Icons.home_rounded;
    } else if (category.contains("الخروج") || category.contains("السفر")) { // ui_l10n:skip
      iconData = Icons.pan_tool_rounded;
    }

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(iconData, color: primary, size: 28),
                ),
                const Gap(16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        UiL10n.t(context, category),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        UiL10n.fmt(context, "{count} ذكر", {"count": count}),
                        style: TextStyle(
                          fontFamily: "NotoSans",
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primary.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: textColor.withValues(alpha: 0.3),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

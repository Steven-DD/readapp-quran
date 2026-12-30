import "package:al_furkan/src/screen/hadith/hadith_detail_screen.dart";
import "package:al_furkan/src/screen/hadith/hadith_list_screen.dart";
import "package:al_furkan/src/screen/hadith/models/hadith_models.dart";
import "package:al_furkan/src/screen/hadith/services/hadith_repository.dart";
import "package:al_furkan/src/screen/learning/widgets/learning_list_widgets.dart";
import "package:al_furkan/src/theme/app_colors.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:gap/gap.dart";

/// Level-1 Hadith hub embedded inside `LearningHubScreen` (Sub-tab 1).
/// Flat search bar + flat category list (精选圣训 + 7 authoritative categories).
/// Tapping any category opens Level-2 `HadithListScreen`, then Level-3 `HadithDetailScreen`.
class HadithHubScreen extends StatefulWidget {
  final bool embeddedInShell;
  final double bottomNavInset;
  final HadithRepository? repository;

  const HadithHubScreen({
    super.key,
    this.embeddedInShell = false,
    this.bottomNavInset = 0,
    this.repository,
  });

  @override
  State<HadithHubScreen> createState() => _HadithHubScreenState();
}

class _HadithHubScreenState extends State<HadithHubScreen> {
  late final HadithRepository _repo;
  final TextEditingController _searchCtrl = TextEditingController();

  List<HadithCategory> _categories = HadithRepository.defaultCategories;
  List<HadithEntry> _starter = const <HadithEntry>[];
  List<HadithEntry> _searchResults = const <HadithEntry>[];
  final Map<String, bool> _cachedMap = <String, bool>{};
  String? _loadingCategoryId;
  String _query = "";

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? HadithRepository();
    _initData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final cats = await _repo.loadCategories(allowRemote: false);
      final starter = await _repo.loadStarterPack();
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _starter = starter;
      });
    } catch (_) {
      if (!mounted) return;
    }

    try {
      final cacheState = <String, bool>{};
      for (final c in _categories) {
        cacheState[c.id] = await _repo.isCategoryCached(c.id);
      }
      if (!mounted) return;
      setState(() {
        _cachedMap
          ..clear()
          ..addAll(cacheState);
      });
    } catch (_) {}
  }

  Future<void> _onSearchChanged(String val) async {
    setState(() => _query = val);
    if (val.trim().isEmpty) {
      setState(() => _searchResults = const <HadithEntry>[]);
      return;
    }
    final hits = await _repo.searchLocalHadiths(val);
    if (!mounted || _query != val) return;
    setState(() => _searchResults = hits);
  }

  Future<void> _openStarter() async {
    if (_starter.isEmpty) return;
    HapticFeedback.selectionClick();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HadithListScreen(
          title: "精选圣训",
          hadiths: _starter,
        ),
      ),
    );
  }

  Future<void> _openCategory(HadithCategory cat) async {
    if (_loadingCategoryId != null) return;
    HapticFeedback.selectionClick();
    setState(() => _loadingCategoryId = cat.id);
    try {
      final list = await _repo.loadCategoryHadiths(cat);
      if (!mounted) return;
      setState(() {
        _cachedMap[cat.id] = true;
        _loadingCategoryId = null;
      });
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HadithListScreen(
            title: cat.title,
            hadiths: list,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCategoryId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "圣训分类包加载失败，请检查网络后重试",
            style: TextStyle(fontFamily: "NotoSans", fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  IconData _categoryIcon(String id) {
    switch (id) {
      case "1":
        return Icons.menu_book_outlined;
      case "2":
        return Icons.history_edu_outlined;
      case "3":
        return Icons.verified_outlined;
      case "4":
        return Icons.balance_outlined;
      case "5":
        return Icons.volunteer_activism_outlined;
      case "6":
        return Icons.handshake_outlined;
      case "7":
        return Icons.timeline_rounded;
      default:
        return Icons.article_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final textMain = isDark ? AppColors.darkTextMain : AppColors.lightTextMain;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bottomPad = widget.embeddedInShell ? (widget.bottomNavInset + 24) : 28.0;
    final q = _query.trim().toLowerCase();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const Gap(2),
          LearningSearchBar(
            controller: _searchCtrl,
            query: _query,
            hintText: "搜索圣训分类、内容或出处...",
            onChanged: _onSearchChanged,
          ),
          const Gap(14),
          Expanded(
            child: q.isNotEmpty
                ? _buildSearchResults(
                    query: q,
                    card: card,
                    border: border,
                    primary: primary,
                    textMain: textMain,
                    textSub: textSub,
                    bottomPad: bottomPad,
                  )
                : ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.only(bottom: bottomPad),
                    children: [
                      LearningFlatGroupCard(
                        children: [
                          _buildStarterRow(primary: primary),
                          for (final cat in _categories)
                            _buildCategoryRow(cat: cat, primary: primary),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarterRow({required Color primary}) {
    final count = _starter.length;
    return LearningFlatRow(
      icon: Icons.auto_stories_outlined,
      title: "精选圣训",
      subtitle: count > 0
          ? "$count 段圣训 · 圣训百科"
          : "圣训百科 HadeethEnc.com",
      badgeText: "已缓存",
      badgeColor: const Color(0xFF16A34A),
      onTap: _starter.isEmpty ? null : _openStarter,
    );
  }

  Widget _buildCategoryRow({
    required HadithCategory cat,
    required Color primary,
  }) {
    final isCached = _cachedMap[cat.id] ?? false;
    final isLoading = _loadingCategoryId == cat.id;
    return LearningFlatRow(
      icon: _categoryIcon(cat.id),
      title: cat.title,
      subtitle: "${cat.count} 段圣训 · ${cat.titleAr}",
      badgeText: isCached ? "已缓存" : "在线",
      badgeColor: isCached ? const Color(0xFF16A34A) : primary,
      isLoading: isLoading,
      onTap: () => _openCategory(cat),
    );
  }

  Widget _buildSearchResults({
    required String query,
    required Color card,
    required Color border,
    required Color primary,
    required Color textMain,
    required Color textSub,
    required double bottomPad,
  }) {
    final matchStarter = "精选圣训".contains(query) ||
        "精选".contains(query) ||
        "hadeethenc".contains(query);
    final matchedCats = _categories.where((c) {
      return c.title.toLowerCase().contains(query) ||
          c.titleAr.toLowerCase().contains(query);
    }).toList();

    if (!matchStarter && matchedCats.isEmpty && _searchResults.isEmpty) {
      return Center(
        child: Text(
          "在本地圣训与分类中未找到匹配内容\n可点击分类下载更多权威圣训",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: "NotoSans",
            fontSize: 13.5,
            height: 1.6,
            color: textSub,
          ),
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomPad),
      children: [
        if (matchStarter || matchedCats.isNotEmpty) ...[
          LearningFlatGroupCard(
            children: [
              if (matchStarter) _buildStarterRow(primary: primary),
              for (final cat in matchedCats)
                _buildCategoryRow(cat: cat, primary: primary),
            ],
          ),
          if (_searchResults.isNotEmpty) const Gap(12),
        ],
        for (int index = 0; index < _searchResults.length; index++) ...[
          if (index > 0) const Gap(10),
          _buildHadithHitCard(
            h: _searchResults[index],
            index: index,
            card: card,
            border: border,
            primary: primary,
            textMain: textMain,
          ),
        ],
      ],
    );
  }

  Widget _buildHadithHitCard({
    required HadithEntry h,
    required int index,
    required Color card,
    required Color border,
    required Color primary,
    required Color textMain,
  }) {
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HadithDetailScreen(
                categoryTitle: "搜索结果",
                hadiths: _searchResults,
                initialIndex: index,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                h.title.isNotEmpty ? h.title : h.hadeeth,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              const Gap(4),
              Text(
                h.attribution,
                style: TextStyle(
                  fontFamily: "NotoSans",
                  fontSize: 12,
                  color: primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

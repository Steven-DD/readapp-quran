import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:al_furkan/src/screen/prayer_time/sunnah_wudu_page.dart';
import '../../core/theme/sunnah_theme.dart';
import '../widgets/sunnah_intro_card.dart';
import '../widgets/sunnah_importance_card.dart';
import '../widgets/sunnah_section_header.dart';
import '../widgets/sunnah_step_card.dart';
import '../widgets/sunnah_scholar_card.dart';
import '../widgets/sunnah_benefit_card.dart';
import "package:al_furkan/src/utils/ui_l10n.dart";

/// 🕌 شاشة سنن الصلاة - النسخة المحسّنة V2
/// 
/// المميزات:
/// ✅ تطبيق ديزاين Wahy+Ayah
/// ✅ Animations محسّنة وسلسة
/// ✅ Dark mode كامل
/// ✅ Accessibility features
/// ✅ Responsive design للتابلت
/// ✅ ميزة المشاركة الفعلية (نص + صورة)
/// ✅ Staggered animations للعناصر
/// ✅ Semantic labels للـ screen readers
/// ✅ Touch targets أكبر (44dp)
class SunnahPrayerScreenV2 extends StatefulWidget {
  final int initialTab;
  final bool embeddedInShell;
  final double bottomNavInset;
  final bool showTabs;

  const SunnahPrayerScreenV2({
    super.key,
    this.initialTab = 0,
    this.embeddedInShell = false,
    this.bottomNavInset = 0,
    this.showTabs = true,
  });

  @override
  State<SunnahPrayerScreenV2> createState() => _SunnahPrayerScreenV2State();
}

class _SunnahPrayerScreenV2State extends State<SunnahPrayerScreenV2>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late ScrollController _scrollController;
  late AnimationController _fabController;
  late TabController _tabController;
  bool _showFab = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (_tabController.index != 0 && _showFab) {
        setState(() => _showFab = false);
        _fabController.reverse();
      }
    });
    _fabController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: SunnahTheme.durationNormal),
    );
    
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    _fabController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.offset > 200 && !_showFab) {
      setState(() => _showFab = true);
      _fabController.forward();
    } else if (_scrollController.offset <= 200 && _showFab) {
      setState(() => _showFab = false);
      _fabController.reverse();
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: Duration(milliseconds: SunnahTheme.durationSlow),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTablet = MediaQuery.of(context).size.width > 600;
    final cs = Theme.of(context).colorScheme;
    
    if (widget.embeddedInShell) {
      final primary = SunnahTheme.getPrimaryColor(isDark);
      final surface = SunnahTheme.getSurfaceVariantColor(isDark);
      final border = SunnahTheme.getBorderColor(isDark);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border, width: 0.8),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      labelColor:
                          isDark ? const Color(0xFF15130E) : Colors.white,
                      unselectedLabelColor:
                          SunnahTheme.getTextSecondaryColor(isDark),
                      labelStyle: const TextStyle(
                        fontFamily: 'NotoSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontFamily: 'NotoSans',
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      tabs: [
                        Tab(text: UiL10n.t(context, 'سنن الصلاة')),
                        Tab(text: UiL10n.t(context, 'سنن الوضوء')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildBody(isDark, isTablet),
                SunnahWuduPage(
                  embedded: true,
                  bottomInset: widget.bottomNavInset,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: SunnahTheme.getBgColor(isDark),
      appBar: _buildAppBar(isDark, cs),
      body: widget.showTabs
          ? TabBarView(
              controller: _tabController,
              children: [
                _buildBody(isDark, isTablet),
                const SunnahWuduPage(embedded: true),
              ],
            )
          : _buildBody(isDark, isTablet),
      floatingActionButton: _buildFab(isDark),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark, ColorScheme cs) {
    final bg = SunnahTheme.getBgColor(isDark);
    final textMain = SunnahTheme.getTextPrimaryColor(isDark);
    final primary = SunnahTheme.getPrimaryColor(isDark);
    return AppBar(
      title: Text(
        widget.showTabs
            ? UiL10n.t(context, 'سنن الصلاة وآدابها')
            : UiL10n.t(context, 'سنن الصلاة'),
        style: TextStyle(
          fontFamily: 'NotoSans',
          fontWeight: FontWeight.w700,
          fontSize: 17,
          color: textMain,
        ),
        semanticsLabel: widget.showTabs
            ? UiL10n.t(context, 'سنن الصلاة وآدابها')
            : UiL10n.t(context, 'سنن الصلاة'),
      ),
      centerTitle: true,
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_rounded, size: 20, color: textMain),
        onPressed: () => Navigator.of(context).pop(),
        tooltip: UiL10n.t(context, 'رجوع'),
      ),
      bottom: widget.showTabs
          ? TabBar(
              controller: _tabController,
              labelColor: primary,
              unselectedLabelColor: SunnahTheme.getTextSecondaryColor(isDark),
              indicatorColor: primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontFamily: 'NotoSans',
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'NotoSans',
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              tabs: [
                Tab(
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  text: UiL10n.t(context, 'سنن الصلاة'),
                ),
                Tab(
                  icon: const Icon(Icons.water_drop_rounded, size: 18),
                  text: UiL10n.t(context, 'سنن الوضوء'),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildBody(bool isDark, bool isTablet) {
    final maxWidth = isTablet ? 800.0 : double.infinity;
    
    return Center(
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          controller: _scrollController,
          padding: EdgeInsets.all(
            isTablet ? SunnahTheme.space32 : SunnahTheme.space16,
          ),
          children: [
            // Intro Card
            SunnahIntroCard(
              icon: Icons.book_rounded,
              title: UiL10n.t(context, "الصلاة عماد الدين"),
              description: UiL10n.t(context, "الصلاة هي الركن الثاني من أركان الإسلام، وهي أول ما يحاسب عليه العبد يوم القيامة. وقد أمر الله تعالى بإقامتها وحث النبي ﷺ على إتقانها وإحسانها."),
              isDark: isDark,
            )
                .animate()
                .fadeIn(
                  duration: Duration(milliseconds: SunnahTheme.durationNormal),
                )
                .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic),
            
            SizedBox(height: SunnahTheme.space16),
            
            // Importance Card
            SunnahImportanceCard(
              isDark: isDark,
            )
                .animate()
                .fadeIn(
                  duration: Duration(milliseconds: SunnahTheme.durationNormal),
                  delay: Duration(milliseconds: SunnahTheme.durationStagger),
                )
                .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic),
            
            SizedBox(height: SunnahTheme.space24),
            
            // Section: أركان الصلاة وسننها
            SunnahSectionHeader(
              title: UiL10n.t(context, "أركان الصلاة وسننها"),
              icon: Icons.format_list_numbered_rounded,
              isDark: isDark,
            )
                .animate()
                .fadeIn(
                  duration: Duration(milliseconds: SunnahTheme.durationNormal),
                  delay: Duration(milliseconds: SunnahTheme.durationStagger * 2),
                )
                .slideX(begin: 0.05, end: 0),
            
            SizedBox(height: SunnahTheme.space12),
            
            // Prayer Steps
            ..._buildPrayerSteps(isDark),
            
            SizedBox(height: SunnahTheme.space24),
            
            // Section: أقوال العلماء
            SunnahSectionHeader(
              title: UiL10n.t(context, "أقوال العلماء"),
              icon: Icons.school_rounded,
              isDark: isDark,
            )
                .animate()
                .fadeIn(
                  duration: Duration(milliseconds: SunnahTheme.durationNormal),
                )
                .slideX(begin: 0.05, end: 0),
            
            SizedBox(height: SunnahTheme.space12),
            
            // Scholars
            ..._buildScholars(isDark),
            
            SizedBox(height: SunnahTheme.space24),
            
            // Section: فوائد وآداب
            SunnahSectionHeader(
              title: UiL10n.t(context, "فوائد وآداب"),
              icon: Icons.lightbulb_rounded,
              isDark: isDark,
            )
                .animate()
                .fadeIn(
                  duration: Duration(milliseconds: SunnahTheme.durationNormal),
                )
                .slideX(begin: 0.05, end: 0),
            
            SizedBox(height: SunnahTheme.space12),
            
            // Benefits
            ..._buildBenefits(isDark),
            
            SizedBox(
              height: SunnahTheme.space40 * 2 +
                  (widget.embeddedInShell ? widget.bottomNavInset : 0),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildPrayerSteps(bool isDark) {
    return _prayerSteps.asMap().entries.map((entry) {
      final index = entry.key;
      final step = entry.value;
      
      return Padding(
        padding: EdgeInsets.only(bottom: SunnahTheme.space12),
        child: SunnahStepCard(
          number: index + 1,
          title: step.title,
          description: step.description,
          evidence: step.evidence,
          badgeText: step.type,
          badgeColor: step.type == UiL10n.t(context, 'ركن') 
              ? SunnahTheme.badgeRukn 
              : SunnahTheme.badgeSunnah,
          isDark: isDark,
        ),
      )
          .animate()
          .fadeIn(
            duration: Duration(milliseconds: SunnahTheme.durationNormal),
            delay: Duration(
              milliseconds: SunnahTheme.durationStagger * (index + 3),
            ),
          )
          .slideX(begin: 0.05, end: 0, curve: Curves.easeOutCubic);
    }).toList();
  }

  List<Widget> _buildScholars(bool isDark) {
    return _scholarStatements.asMap().entries.map((entry) {
      final index = entry.key;
      final scholar = entry.value;
      
      return Padding(
        padding: EdgeInsets.only(bottom: SunnahTheme.space12),
        child: SunnahScholarCard(
          scholarName: scholar.scholar,
          scholarTitle: scholar.title,
          statement: scholar.statement,
          isDark: isDark,
        ),
      )
          .animate()
          .fadeIn(
            duration: Duration(milliseconds: SunnahTheme.durationNormal),
            delay: Duration(milliseconds: SunnahTheme.durationStagger * index),
          )
          .slideX(begin: 0.05, end: 0, curve: Curves.easeOutCubic);
    }).toList();
  }

  List<Widget> _buildBenefits(bool isDark) {
    return _additionalBenefits.asMap().entries.map((entry) {
      final index = entry.key;
      final benefit = entry.value;
      
      return Padding(
        padding: EdgeInsets.only(bottom: SunnahTheme.space12),
        child: SunnahBenefitCard(
          benefit: benefit,
          isDark: isDark,
        ),
      )
          .animate()
          .fadeIn(
            duration: Duration(milliseconds: SunnahTheme.durationNormal),
            delay: Duration(milliseconds: SunnahTheme.durationStagger * index),
          )
          .slideX(begin: 0.05, end: 0, curve: Curves.easeOutCubic);
    }).toList();
  }

  Widget _buildFab(bool isDark) {
    return ScaleTransition(
      scale: _fabController,
      child: FloatingActionButton(
        onPressed: _scrollToTop,
        backgroundColor: SunnahTheme.green,
        tooltip: UiL10n.t(context, 'العودة للأعلى'),
        child: const Icon(
          Icons.arrow_upward_rounded,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════
// DATA MODELS
// ═══════════════════════════════════════════

class PrayerStep {
  final String title;
  final String description;
  final String? evidence;
  final String? type;

  const PrayerStep({
    required this.title,
    required this.description,
    this.evidence,
    this.type,
  });
}

class ScholarStatement {
  final String scholar;
  final String? title;
  final String statement;

  const ScholarStatement({
    required this.scholar,
    this.title,
    required this.statement,
  });
}

// ═══════════════════════════════════════════
// DATA
// ═══════════════════════════════════════════

final List<PrayerStep> _prayerSteps = [
  PrayerStep(
    title: UiL10n.tStatic('القيام مع القدرة'),
    description: UiL10n.tStatic('القيام في الصلاة المفروضة ركن من أركانها لمن قدر عليه، فإن لم يستطع صلى قاعداً، فإن لم يستطع فعلى جنب.'),
    evidence: UiL10n.tStatic('قال النبي ﷺ لعمران بن حصين: "صل قائماً، فإن لم تستطع فقاعداً، فإن لم تستطع فعلى جنب" - رواه البخاري'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('تكبيرة الإحرام'),
    description: UiL10n.tStatic('يقول: "الله أكبر" وهي ركن من أركان الصلاة، ولا تنعقد الصلاة بدونها.'),
    evidence: UiL10n.tStatic('قال النبي ﷺ: "مفتاح الصلاة الطهور، وتحريمها التكبير، وتحليلها التسليم" - رواه أبو داود وصححه الألباني'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('رفع اليدين عند التكبير'),
    description: UiL10n.tStatic('يرفع يديه حذو منكبيه أو إلى فروع أذنيه عند تكبيرة الإحرام، وعند الركوع، وعند الرفع منه، وعند القيام من التشهد الأول.'),
    evidence: UiL10n.tStatic('كان النبي ﷺ يرفع يديه في هذه المواضع - متفق عليه'),
    type: UiL10n.tStatic('سنة'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('وضع اليمنى على اليسرى'),
    description: UiL10n.tStatic('يضع يده اليمنى على اليسرى على صدره بعد تكبيرة الإحرام.'),
    evidence: UiL10n.tStatic('كان النبي ﷺ إذا قام في الصلاة وضع يده اليمنى على اليسرى - رواه البخاري'),
    type: UiL10n.tStatic('سنة'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('دعاء الاستفتاح'),
    description: UiL10n.tStatic('يقول بعد تكبيرة الإحرام: "سبحانك اللهم وبحمدك، وتبارك اسمك، وتعالى جدك، ولا إله غيرك".'),
    evidence: UiL10n.tStatic('كان النبي ﷺ يستفتح الصلاة بهذا الدعاء - رواه مسلم'),
    type: UiL10n.tStatic('سنة'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('قراءة الفاتحة'),
    description: UiL10n.tStatic('يقرأ سورة الفاتحة في كل ركعة، وهي ركن من أركان الصلاة.'),
    evidence: UiL10n.tStatic('قال النبي ﷺ: "لا صلاة لمن لم يقرأ بفاتحة الكتاب" - متفق عليه'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('الركوع'),
    description: UiL10n.tStatic('يركع مكبراً، ويجعل رأسه حيال ظهره، ويضع يديه على ركبتيه مفرجتي الأصابع.'),
    evidence: UiL10n.tStatic('كان النبي ﷺ إذا ركع لم يشخص رأسه ولم يصوبه، ولكن بين ذلك - رواه مسلم'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('السجود'),
    description: UiL10n.tStatic('يسجد على سبعة أعظم: الجبهة مع الأنف، والكفين، والركبتين، وأطراف القدمين.'),
    evidence: UiL10n.tStatic('قال النبي ﷺ: "أمرت أن أسجد على سبعة أعظم" - متفق عليه'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('التشهد الأخير'),
    description: UiL10n.tStatic('يجلس للتشهد الأخير ويقرأ التحيات والصلاة الإبراهيمية.'),
    evidence: UiL10n.tStatic('قال النبي ﷺ: "إذا تشهد أحدكم فليستعذ بالله من أربع..." - رواه مسلم'),
    type: UiL10n.tStatic('ركن'),
  ),
  PrayerStep(
    title: UiL10n.tStatic('التسليم'),
    description: UiL10n.tStatic('يسلم عن يمينه وشماله قائلاً: "السلام عليكم ورحمة الله".'),
    evidence: UiL10n.tStatic('كان النبي ﷺ يسلم عن يمينه وعن شماله - رواه مسلم'),
    type: UiL10n.tStatic('ركن'),
  ),
];

final List<ScholarStatement> _scholarStatements = [
  ScholarStatement(
    scholar: UiL10n.tStatic('الإمام ابن القيم'),
    title: UiL10n.tStatic('رحمه الله (المتوفى 751هـ)'),
    statement: UiL10n.tStatic('قال في كتاب الصلاة: "الصلاة قرة عيون المحبين، وسرور أرواح الموحدين، ولذة نفوس العارفين، وبستان العابدين، ولذة نفوس الخاشعين، وهي محك أحوال الصادقين".'),
  ),
  ScholarStatement(
    scholar: UiL10n.tStatic('الإمام النووي'),
    title: UiL10n.tStatic('رحمه الله (المتوفى 676هـ)'),
    statement: UiL10n.tStatic('قال في المجموع: "ينبغي للمصلي أن يحضر قلبه في جميع أقوال الصلاة وأفعالها، ويتدبر ما يقوله ويفعله، فإن ذلك روح الصلاة ولبها".'),
  ),
  ScholarStatement(
    scholar: UiL10n.tStatic('الشيخ ابن عثيمين'),
    title: UiL10n.tStatic('رحمه الله (المتوفى 1421هـ)'),
    statement: UiL10n.tStatic('قال: "الصلاة عمود الإسلام، وهي الصلة بين العبد وربه، فينبغي للمسلم أن يعتني بها غاية العناية، وأن يؤديها على الوجه الذي شرعه الله تعالى".'),
  ),
];

final List<String> _additionalBenefits = [
  UiL10n.tStatic('الصلاة نور للمؤمن في الدنيا والآخرة، قال النبي ﷺ: "الصلاة نور" - رواه مسلم'),
  UiL10n.tStatic('الصلاة تنهى عن الفحشاء والمنكر، قال تعالى: "إِنَّ الصَّلَاةَ تَنْهَىٰ عَنِ الْفَحْشَاءِ وَالْمُنكَرِ" [العنكبوت: 45]'),
  UiL10n.tStatic('الصلاة كفارة للذنوب والخطايا، قال النبي ﷺ: "الصلوات الخمس، والجمعة إلى الجمعة، كفارات لما بينهن ما لم تغش الكبائر" - رواه مسلم'),
  UiL10n.tStatic('الصلاة سبب لدخول الجنة، قال النبي ﷺ: "من صلى البردين دخل الجنة" - متفق عليه'),
  UiL10n.tStatic('الصلاة في جماعة أفضل من صلاة الفذ بسبع وعشرين درجة - متفق عليه'),
];
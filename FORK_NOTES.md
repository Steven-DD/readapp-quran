# 本 Fork 改动说明（readapp）

基于 [al-furkan-quran-flutter-app](https://github.com/IDRISIUMCorp/al-furkan-quran-flutter-app)（MIT + Apache-2.0）。
目标：**古兰经原文 + 马坚译本（麦地那校审版）逐节/段落对照阅读，全中文界面，完全离线可用。**

## 0b. 首启完全离线（Offline-first Setup）

首启联网的唯一强制链路是 setup 向导的三步下载（译文/经注/分段数据）。处理：

- **在线资源盘点**（`ApisUrls.base` = Render/Vercel 后端）：
  - 译文 bzip2 包（setup 下载）→ 中文已由预装译本覆盖；
  - 经注 bzip2 包（setup 下载）→ 已打包 QUL 中文《古兰经简明注解》（425KB）至 `assets/wahy/preinstalled/tafsir_zh_abridged.json.txt`；
  - 分段诵读数据（逐词高亮用，setup 下载默认诵读者 Abdul Basit Murattal）→ 已打包至 `assets/wahy/preinstalled/segments_abdul_basit_murattal.json.txt`（331KB）；
  - surah_info：仅译文下载成功后拉取，且 zh 不在其语言列表（章名走内置 `surah_name_localization.json`），无影响；
  - 按需/死代码：音频（用户触发）、worldcities.json（城市选择器）、mutashabihat/transliteration fallback、`UpdateCheckCubit` 与 `remote_font_loader`（无引用死代码）、Firebase（离线时静默降级）。
- **实施**：
  - `PreinstalledTranslations` 扩展：中文经注模型 + `ensureTafsirInstalled()`（首启 seed）+ `bookForLanguage()` / `substituteTafsir()`（中文→预装译文/中文经注；阿语萨阿迪→内置经注副本）；
  - `SegmentedResourcesManager.downloadResources` 增加内置资产分支（`bundledSegments` 映射），命中时零网络安装；
  - `setup_page.downloadResources` 在调用下载前做上述替换——飞行模式下 setup 三步全部短路径成功。
- 重新安装 App 后首次打开（含飞行模式）：译文、中文经注、逐词高亮分段数据全部来自 APK 内置资产。
- **启动阻塞修复**：`FirebaseService.init()` 原本在 runApp 之前 `await subscribeToTopic('all')`（FCM 网络调用），离线时挂起导致卡首屏。已改为：init 只做本地初始化（Firebase.initializeApp + timeago），FCM 权限弹窗/主题订阅/前台展示配置全部 fire-and-forget 并带 10s 超时，`getToken` 也加超时。启动路径现已 100% 本地化。
- **默认语言 = 简体中文**：`applyFirstRunDefaults` 首次写入 "zh"；`LanguageCubit` 两处回退与 `languages.dart` 的 `defaultAppLocalization` 均指向 zh_CN。
- **语言切换热重启**：`RestartWidget`（`lib/src/utils/restart_widget.dart`）包装应用，`main()` 重构为幂等的 `buildConfiguredApp()`；语言设置页切换后弹窗询问"立即重启"，确认后重建整棵树并从偏好重读语言（未重启前已失效的静态缓存也已改为 getter：`defaultTafsirSaadi`、诵读者筛选标签）。

## 0c. 全本音频 + 中文资源离线打包

- **文库中文资源清单与状态**：译文=马坚（预装✓）+ 马金（后端两个实例均 404，文件缺失，跳过——马坚已全覆盖 6236 节）；经注=古兰经简明注解（预装✓）；逐词语法/转写/相似经文均为阿语内容，无中文版本，不涉及。
- **全本音频（逐句逐词朗读用）**：分段时间轴经 ffprobe 实测与 **verses.quran.foundation 的 AbdulBaset/Murattal（192kbps）** 精确对齐（1:1：4368ms vs 分段 4360ms），everyayah 与 tarteel CDN 在当前网络不可达。全本 6236 文件已从 quran.foundation 下载。
- **体积优化**：ffmpeg 统一转码 64kbps（时间轴不变），按章分 114 个 zip（STORED）打包进 `assets/audio_bundled/SSS.zip`，总体积约 550-700MB。
- **运行时**：`AudioBundleService.ensureExtracted()`（后台 unawaited）按章解包到 `OfflineAudioService` 的目录结构（`recitations/Abdul Basit Abdus Samad/Murattal/SSS/NNN.mp3`），逐章幂等跳过；同时静默安装内置分段数据 box。解包完成后下载管理器显示全章已下载，飞行模式下逐词朗读可用。用户删除章节后不会自动重建（flag 已置位），可清数据恢复。
- **工具链**：`tools/gen_audio_urls.dart`（清单）、`tools/pack_audio_zips.dart`（分章打包）、`tools/segments_check.dart`（分段时间轴校验）、`dl_audio.sh`/`post_audio.sh`（下载/转码流水线）。

## 0d. 预装资源身份统一（真机反馈修复）
### 第三轮收尾打磨（插值汉化 / 署名合规 / 模拟器兼容收口）：
- 新增模板格式化 API `UiL10n.fmt` / `UiL10n.fmtStatic` 与 `tools/ui_l10n_zh/part17.tsv`，清零 `ui_l10n_manual_todo.json` 中全部 54 条带变量插值阿语文案及 5 处相邻文案（2 处数字正则加 `ui_l10n:skip`）。
- 「关于」页（`about_the_app.dart`）：修复功能列表硬编码右对齐为 LTR/RTL 自适应；补充使命声明汉化及开源致谢与内容来源卡片（al-furkan / qcf_quran / al_quran_v3 / KFGQPC / 马坚译本 / QUL / Quran.foundation / Tanzil）。
- 桌面小组件（`ayah_of_the_day_service.dart`）：`appGroupId` 统一为 `com.readapp.quran`；修复 `buildWidgetSurahName` 与赞词次数插值丢失 bug；清理双重 `UiL10n.tStatic` 包裹；中文模式下时间/序号使用阿拉伯数字；恢复 `main.dart` 启动刷新并在服务内部通过 `isPhysicalDevice` 自动跳过安卓模拟器以防软件光栅化 SIGSEGV。
- Impeller 配置改为 Gradle manifest placeholder（默认 `false` 保单包兼容，真机专项包可传 `-PenableImpeller=true`）。

### 第二轮漏网补齐（真机反馈 v1.3.7）：
- 全库漏网扫描（`tools/check_key.dart`）：333 处未包裹字面量。part16 补译约 240 条（通读全部方案/对话框/统计、拜功与小净圣训页说明、离线播放器、搜索、罗盘、设置页、资源页对话框、圣训页等）。
- **有意保留阿语**：古兰经文与字体预览、阿拉伯-印度数字、正则与归一化映射、太加维德 HTML 示例、诵读者数据、日期格式模板。
- `ui_l10n:skip` 行级豁免注释约定 + apply 枚举值/构造默认参数永久豁免（防复发）。
- 计划卡片副标题上游源码本身转义损坏（显示 `${localizedNumber(...)}` 原始代码），已手工改为正确插值 + 中文文案。

### 资源列表排序修复（真机反馈 v1.3.5）：
- 经注/译文资源管理页按语言分组时**硬编码把 "Arabic" 组置顶**（上游阿语优先逻辑），导致萨阿德经注永远显示在最前、中文资源被埋在后面。改为：**含激活资源的组最优先 → 含已下载资源的组次之 → 其余按名称排序**。经注与译文两个管理页共用此组件，一处修复两处生效。
- zh 默认经注迁移 v2 增加语言门槛（读取持久化的 selectedLanguageCode），只对中文用户生效，不影响其他语言用户。

### 经注专项（真机反馈 v1.3.4）：
- **默认经注仍是萨阿德**：老设备上 `selected_tafsir_list` 已存在（早期自动写入萨阿德），"key 不存在才自动选择"的逻辑不会覆盖。新增迁移 v2（flag `preinstalled_zh_tafsir_default_v2`）：中文界面且选中列表含萨阿德默认、不含中文注解时，将《古兰经简明注解》插到首位（萨阿德保留可选）。
- **经注丢失/标点错乱**：QUL 中文经注值结构为 `{"text": ...}`，而 mushaf 内嵌经注面板读 `["t"]`（全屏阅读器读 `["text"]`）→ 内嵌面板为空。清洗工具 `tools/clean_zh_tafsir.dart`：转双键格式 `{"t":..., "text":...}`；去除每节开头的分句残留顿号；孤立引号清理；半角标点邻接中文时转全角（数字间的半角逗号保留）。6236 节全覆盖，可疑标记清零。

## 0i. 真机反馈专项修复（虚拟翻页 / 离线词级资料 / 注解与文库 / 朝向与拜功 / 赞词）

针对 7 项真机反馈完成修复并在 Android 17（`test37`，`1080×2400 @ 420dpi`，`font_scale = 2.0`）模拟器上逐项截图复核：

1. **字号上限提升**：`quran_settings_bottom_sheet.dart` 经书字号滑块上限由 `34` 提升至 `52`（`min: 18, max: 52, divisions: 34`），`qcf_page.dart` 对应字号钳制上限同步由 `60.0` 提升至 `84.0`。
2. **超大字号水平虚拟翻页（替代页内纵向滚动）**：
   - `packages/qcf_quran_with_update/lib/src/qcf_page.dart` 新增 `QcfPageOverflow.virtualPage`、`QcfPageSlice`、`_groupLineMetricsIntoSlices`、`computeQcfPageSlices`，按完整排版行切分并在右下/左下角显示 `i/N` 子页角标；
   - `packages/qcf_quran_with_update/lib/src/quran_pageview.dart` 实现虚拟索引映射、`jumpToMushafPage`、字号/尺寸变更重锚定；
   - `lib/src/screen/mushaf/mushaf_screen.dart` 接入 `GlobalKey<PageviewQuranState>`；
   - **切片裁切精度修复**：移除 `fitScale` 上的 `math.min(1.0, ...)` 钳制以与 `FittedBox(fit: BoxFit.fitWidth)` 1:1 对齐；`_groupLineMetricsIntoSlices` 改为累加完整行高 `m.height`；虚拟翻页下固定 `HeaderWidget` 宽高与 `PlaceholderDimensions` 一致并直接基于自身 `rootSpan` + `MediaQuery.textScalerOf(context)` 测量切片。模拟器字号 `52` 实测第 2 页 `1/2`、`2/2` 与第 3 页 `1/7`、`2/7` 衔接完整、无行首残影截断（隐藏浮动工具栏后）。
3. **注解/经注页经文字号放大**：`ayah_by_ayah_card.dart` 与 `tafsir_view.dart` 经文字号随统一字号设置联动放大（`clamp(24.0, 52.0)` / `clamp(24.0, 48.0)`）并锁定 `TextDirection.rtl`。
4. **词级语法/词法/诵读离线内置与乱码修复**：
   - 新增离线包 `assets/wahy/preinstalled/word_eerab.zip`、`word_tasreef.zip`、`word_qeraat.zip`（合计约 5.97 MB，均通过 ZIP 校验）；
   - `word_info_repository.dart` 增加内置资产自动解压安装（含并发去重守卫），`default_offline_resources.dart` 首启静默触发；
   - `word_info_resources_view.dart` 汉化描述文案；
   - `tafsir_view.dart` 修复 `tajweed` `<rule>` 标签裸露、硬编码阿语标题、损坏正则与中文 `{...}` 误套阿语字体问题（中文包裹 `Directionality.ltr` + `NotoSans`），同时修复 `padLeft(8, '')` → `'0'`。
5. **文库弹窗选项顺序与大字号防重叠**：
   - `library_sheet_view.dart` 将 `_buildMinimalTabs` 中 `AnimatedPositioned(right: ...)` 改为 `AnimatedPositionedDirectional(start: ...)`，滑块顺序与左→右标签（`译文` / `语法解析` / `词法形态` / `诵读读法`）一致；
   - 新增 `Flexible` + `FittedBox(fit: BoxFit.scaleDown)` + `maxLines: 1`，消除 `font_scale = 2.0` 下的横向文字重叠；实测 3 项词级资料均离线秒开无下载提示。
6. **拜功时间与朝向核验修复**：
   - 按确认保留现有清真寺地图占位与城市选择 UI 不动；
   - `qibla_guidance.dart` 新增纯 Dart WMM2025 四阶磁偏角估算函数 `estimateMagneticDeclination()`（已增补 5 条单元测试），`qibla_direction.dart` 修复 `359°↔0°` 连续航向解缠绕、Android 磁偏角修正与 `AnimatedRotation` 反向旋转符号 bug；
   - 默认礼拜时间计算法由 `egyptian` 调整为 `muslimWorldLeague`（覆盖 `location_data_qibla_data_cubit.dart`、`time_list_of_prayers.dart`、`ayah_of_the_day_service.dart`）。
7. **赞词经文花括号与计数乱码修复**：
   - `assets/wahy/json/azkar.json` 将 8 条经文中的 ASCII `{`/`}` 统一替换为标准古兰经花括号 `﴿`/`﴾`（`U+FD3F`/`U+FD3E`，共 22 对，0 残留）；
   - `azkar_detail_screen.dart` 锁定赞词阿语 `TextDirection.rtl`，修复计数乱码 `"┘à┘å $originalCount"` → `"共 $originalCount 次"`（中文模式）。
   - 赞词中文译注与诵读资源调研结论：本阶段暂不纳入，留待后续规划。

- **验证结果**：`flutter analyze --no-pub` **0 error**（16 条既有 warning）；`flutter test --no-pub` **67 通过 / 0 失败**；`test37` 模拟器多页截图复核通过，logcat 零 `FATAL`/`Exception`/`Error`/`Unhandled`。

## 0h. Android 桌面小组件导出修复与中文化预览

- **根因定位**：`AndroidManifest.xml` 中 3 个 `AppWidgetProvider` `<receiver>`（`AyahWidgetProvider`、`WordWidgetProvider`、`PrayerWidgetProvider`）均误设 `android:exported="false"`，导致系统 `AppWidgetService` 与桌面选择器完全无法发现小组件。
- **Android 端修复**：
  - `AndroidManifest.xml`：全部 3 个小组件 `<receiver>` 改为 `android:exported="true"`，并补充中文 `android:label`。
  - `res/values/strings.xml`：更新 `app_name` 为「古兰经诵读」，补齐「每日经文」「每日赞词（精简）」「礼拜时间」及对应描述文案。
  - 新增 `res/drawable/widget_preview_bg.xml` 与 3 套 RemoteViews 预览布局（`ayah_widget_preview.xml`、`word_widget_preview.xml`、`prayer_widget_preview.xml`），更新 `res/xml/*_widget_provider.xml` 与 `res/layout/*_widget.xml`（`scaleType="fitCenter"` 防圆角/边缘裁切，收紧赞词与礼拜时间预览字号与边距，防止系统大字号下换行截断）。
  - 更新 3 个 Kotlin `*WidgetProvider.kt`：增加 `inSampleSize` 安全降采样（上限 1200px，避免 `RemoteViews` Binder 超限）、无渲染图时回退到对应中文预览卡片、`WordWidgetProvider` 补齐 `word_url` 深链跳转。
- **Flutter 端修复**：
  - `ayah_of_the_day_service.dart`：移除模拟器跳过渲染守卫；在 `updateWidget()` 开头从 `SharedPreferences` 同步 `UiL10n.zhEnabled` 并调用 `loadMetaSurah()`（修复 WorkManager 后台 isolate 默认阿语且章名表为空导致显示 `سورة سورة 84` 的问题）；修复 `_getRandomZekr()` 阿语分类匹配 bug；中文拜功时间改为 24h `HH:mm`；`isDarkTheme` 改取 `themeById().isDark`；安全下调离屏渲染 `pixelRatio`（1.0/1.0/1.5）并传 `qualifiedAndroidName`。
  - `main.dart`：将启动刷新移入首帧后延迟 2s 执行，确保引擎与表面已就绪。
  - `premium_widget_design.dart` / `zekr_mini_widget_design.dart`：经文与赞词阿语原文锁定 `TextDirection.rtl`（清理未用导入）；`prayer_widget_design.dart` 在未定位时展示中文提示而非空白卡片。
- **验证结果**：`flutter analyze --no-pub` **0 error**（16 条既有 warning）；`flutter test --no-pub` **62 通过 / 0 失败**；Android 17（`test37`）`dumpsys appwidget` 成功注册 3 个 provider；桌面微件选择器可见「古兰经诵读 · 3 个微件」且 3 张预览卡片完整清晰；添加「每日经文」到桌面后实测显示中文标题（如 `火焰 · 第 1 节`）与阿语经文，logcat 无崩溃或异常。

## 0g. 全可见区域精细化中文本地化与风格统一

对全部一级/二级页面、弹窗、系统通知栏、音频媒体栏与桌面小组件进行全面扫尾排查与风格统一：

- **通知栏、音频栏与小组件**：
  - `main.dart`：`JustAudioBackground` 通知渠道名由 `"Audio playback"` 改为「古兰经诵读音频」。
  - `audio_player_ui_bridge.dart` / `audio_player_manager.dart` / `offline_audio_service.dart`：本地化 `"Audio Player Error"` / `"Ok"` / `"Something went wrong"` / 3 条播放错误文案，媒体通知栏 `MediaItem` 与离线章名统一使用新封装的静态 helper `getSurahNameLocalized(int)`（`meaning_of_surah.dart`）。
  - `khatma_notification_service.dart` / `wahy_notification_service.dart`：通知渠道名/描述由 `"Khatma Reminders"` 改为动态本地化 getter，正文模板与每日经文通知全部接入 `UiL10n.fmtStatic` / `tStatic`。
  - `ayah_of_the_day_service.dart` / `home_widget_studio_screen.dart`：小组件章名改用 `getSurahNameLocalized`，中文模式下预览时间改用 24 小时制数字（`04:30` 等），修正「嘉仪赞词」→「优选赞词」、「法赫德国王 complex」→「法赫德国王印经局字体」。
- **弹窗、二级页面与损坏插值修复**：
  - `smart_khatma_page.dart`：修复全部 6 处 `\${...}` 转义损坏的字符串模板与 RTL 返回箭头（同时消除 4 条既有未使用变量警告）。
  - 统一 `ayah_options_sheet.dart`、`library_sheet_view.dart`、`listen_range_sheet.dart`、`mushaf_pronunciation_extension.dart`、`mushaf_screen.dart`（页眉）、`aya_index_page.dart`、`collection_content_view.dart`、`offline_player_screen.dart`、`search_screen.dart`（支持中文名检索）、`tafsir_view.dart`、`unified_share_bottom_sheet.dart`（章名下拉）为中文/本地化章名与数字，并清理冲突的 `qcf_quran` 导入和死 `_toArabicDigits` helper。
  - 包裹 `search_screen.dart`（提示框 3 条）、`quran_settings_bottom_sheet.dart`（2 条副标题）、`library_sheet_view.dart`、`azkar_detail_screen.dart`、`azkar_share_screen.dart`、`azkar_share_design.dart`（`"AL-FURKAN APP"`→「古兰经诵读」）、`location_aquire.dart`、`reading_stats_screen.dart`、`ar_qibla_screen.dart`、`qibla_direction.dart`、`custom_playlist_screen.dart`、`sunnah_share_service.dart`、`time_list_of_prayers.dart` 中的漏翻阿语文案。
  - 新增 `tools/ui_l10n_zh/part19.tsv` 与 `part20_azkar_cats.tsv`（翻译 `azkar.json` 全部 128 个未译赞词分类，**133/133 全中文**），重生成 `lib/src/utils/ui_l10n.dart`（3,056 条 / 2,971 唯一，**0 缺失键**）。
  - **重要修复**：`tools/ui_l10n_gen.dart` 原本只反转义 TSV key 中的 `\n` 未反转义 value，导致多行中文文案原样显示 `\n`；现已统一反转义，搜索提示框、通读范围、朝向信息等全部正确换行。
- **UI 风格与排版统一**：
  - `quran_settings_bottom_sheet.dart` 背景卡片横向列表 `reverse: true` 改为随语言方向（修复中文 LTR 下左侧「米色」卡片被裁切问题），清理 2 处 `CrossAxisAlignment.end`。
  - `quran_resources_view.dart` 调整 `SliverAppBar.expandedHeight`（`120.h → 155.h`），修复副标题与 TabBar 重叠。
  - 9 个文件共 12 处不对称 `EdgeInsets` 统一为 `EdgeInsetsDirectional`；收紧 `about_the_app.dart` 与 `wahy_side_drawer.dart` 标题字间距。
- **验证结果**：`flutter analyze --no-pub` **0 error**（warning 由 20 条降至 **16 条**）；`flutter test --no-pub` **62 通过 / 0 失败**；`v1.4.1` release APK 构建成功并在 Android 17（`test37`）模拟器完成搜索/通读/经书设置/文库/离线播放器/拜功/赞词分类/小组件工作台多页截图验收，logcat 无崩溃或异常。

## 0f. 中文 LTR 排版全面适配、重复功能收敛与字体统一

按用户确认的范围（全模块保留、重复功能收敛、抄本翻页保留传统阿语 RTL、UI 字体统一为 NotoSans）完成全面改造：

- **重复功能收敛**：
  - 圣训页合并为单一双 Tab 页面：[sunnah_prayer_screen_v2.dart](lib/features/sunnah/presentation/screens/sunnah_prayer_screen_v2.dart)（`拜功圣行` / `小净圣行`，`initialTab: 0/1`），为 [sunnah_wudu_page.dart](lib/src/screen/prayer_time/sunnah_wudu_page.dart) 增加 `embedded` 参数嵌入第二 Tab，删除重复的 `lib/src/screen/prayer_time/sunnah_prayer_page.dart`；同步更新 `main.dart` 深链与 `time_list_of_prayers.dart` 入口。
  - 主导航统一：在 [mushaf_screen.dart](lib/src/screen/mushaf/mushaf_screen.dart) 挂载 [wahy_side_drawer.dart](lib/src/screen/mushaf/widgets/wahy_side_drawer.dart)，移除重复的 `WahyMushafMoreMenuButton` 弹出菜单，顶部栏改放左侧菜单按钮（`[菜单, 索引, 搜索, 显示方式, 通读]`）；抽屉新增「经书设置」入口、`AyaIndexPage` 回退跳转、并将副标题 `"IDRISIUM STANDARD"` 替换为「诵读与参悟」。
- **双轨 LTR/RTL 排版修复**：
  - 界面骨架、导航、提示文字、中文译文/经注跟随语言方向（中文 LTR / 阿语 RTL）；**抄本 `PageView` 翻页方向保留传统阿语 RTL**，古兰经文/逐词词条/赞词原文锁定 `TextDirection.rtl`。
  - 修复 `library_sheet_view.dart` 逐词阿语 `Row` 被误翻导致语序反转的 bug；为 `ayah_by_ayah_card.dart` 与 `library_sheet_view.dart` 增加按内容语言判定的方向 helper（中文经注 LTR 左对齐，阿语经注 RTL 右对齐）。
  - 修复 `mushaf_screen.dart` 索引浮层随语言方向滑出（中文自左侧）；`khatma_sheet.dart`、`ayah_by_ayah_card.dart` 译文标题改为 `AlignmentDirectional.centerStart`；抽屉滑入偏移、分组标签内边距与右向箭头均改为方向自适应。
  - 批量修正 `time_list_of_prayers.dart`、`quran_settings_bottom_sheet.dart`、`ar_qibla_screen.dart`、5 个资源管理页、`search_screen.dart`、`unified_share_bottom_sheet.dart`、`sunnah_share_service.dart`、`image_customization_model.dart` 中的 `TextAlign.right` 为 `TextAlign.start`（阿语检索片段锁定 `TextDirection.rtl`）。
- **乱码、漏翻与细节修复**：
  - 修复 `ayah_by_ayah_card.dart` 全部 16 处 mojibake 乱码字符串并补齐 `ui_l10n.dart` 导入。
  - 新增 `tools/ui_l10n_zh/part18.tsv` 并重生成 `lib/src/utils/ui_l10n.dart`（2,873 TSV 条目 / 2,788 唯一），补齐顶栏 Unicode 转义 tooltip、抽屉、设置、拜功调整弹窗、AR 朝向、圣训引文与学者语录等漏翻文案。
  - 移除 `settings_page.dart` 非阿语时弹出的「建议切回阿语」横幅；修正 `quran_resources_view.dart` 双重 `UiL10n.t` 嵌套；将 `about_the_app.dart` 标题改为居中「古兰经诵读」并加水平内边距。
- **全局字体统一（`Cairo` → `NotoSans`）**：
  - 11 个活跃文件中的 **183 处 `GoogleFonts.cairo(...)`** 全部替换为 `TextStyle(fontFamily: 'NotoSans', ...)` 并清理未用 `google_fonts` 导入（保留拜功/朝向页数字等宽字体 `dmMono`）。
  - 4 个桌面小组件文件与圣训分享默认字体由 `'Cairo*'` 统一为 `'NotoSans'`（保留全部古兰经阿语字体与可选分享卡片字体列表）。
- **验证结果**：`flutter analyze --no-pub` **0 error**；`flutter test --no-pub` **62 通过 / 0 失败**；Android 17（`test37`）release APK 构建成功（`v1.4.0`），首屏/抽屉/索引/逐节经注/圣训双 Tab/设置/关于截图验收通过，logcat 无崩溃或异常。
- **收尾精修**：
  - 「关于」页（`about_the_app.dart`）：按要求移除「应用特色」及以下全部内容（致谢/开发者卡片/页脚），仅保留应用图标、居中标题「古兰经诵读」、版本号、「应用寄语」与「开源代码」入口，并清理未使用的 `l10n` 引用。
  - 114 章中文名统一为简体（`surah_name_localization.json` 与 `surah_meaning_localization.json`）：修正「开端章→开端」「百震→地震」「竞赛富遮→竞赛富庶」3 处笔误，并将繁体主标题全部替换为简体；`surah_list_view.dart` 在副标题与主标题相同时隐藏重复副标题。

## 0e. 乱码修复 + 界面方向 LTR（真机反馈）

- **通读模块乱码**：`smart_khatma_page.dart` 的阿语字符串在上游就是双重编码损坏（UTF-8→CP1252→再存 UTF-8）。`tools/fix_mojibake.dart` 循环反向解码还原阿语原文后走汉化管道，46 条字符串全部恢复并翻译（含通读删除确认、推荐方案、每日功课页数等）。
- **界面方向**：上游把 RTL 硬编码进各 widget（196 处 `textDirection: TextDirection.rtl`）。`tools/rtl_flip.dart` 将 UI 骨架文件（45 个文件 146 处）翻转为 `UiL10n.rtl(context)`（阿语界面仍 RTL，中文等其他语言 LTR）；**保留 RTL 不动**：经文渲染（quran_script/mushaf 经文视图/ayah 卡片/段落卡片）、分享图片生成器（阿语内容）、经文翻页方向。`UiL10n.rtl/rtlStatic` 由生成器模板输出，无 context 站点自动转 `rtlStatic()`。


真机反馈：译文/经注"没下载对"、经注显示的是列表第一项。根因：预装资源使用自造 fullPath（`preinstalled/...`、`bundled/...`），与在线目录条目身份不一致——资源页按目录身份查"已下载"状态对不上；阅读面板的经注默认落到目录第一项（萨阿迪），其 box 同样不存在。

修复（身份统一到目录条目）：
- 预装马坚译本采用目录身份（file_name/full_path = `.../Chinese/Chinese_Translation_(Simplified)_-_Ma_Jain.simple.json.txt`），Hive box 名随之与目录一致 → 资源页正确显示"已下载"，阅读面板正确显示；目录显示名改为"马坚译本（麦地那校审版）"以反映实际内置内容（数据源=用户校审版数据）。
- 内置中文经注、内置萨阿迪经注同样对齐目录 fullPath；三处萨阿迪身份副本统一收口到 `QuranTafsirFunction.defaultSaadiTafsir/zhTafsir`（canonical getters）。
- 中文 UI 默认经注 = 中文注解（`UiL10n.zhEnabled` 分支，init/ensureInstalled 双处）。
- 一次性迁移（`_migrateIdentities`，flag `preinstalled_identity_migration_v1`）：改写 user box 中旧身份注册表（下载列表/选中列表），删除孤儿 box。升级安装无需清数据。
- 马金译本：经代理（127.0.0.1:7890）验证 Render=404、Vercel=HTML 404，后端确实缺失该文件（上游目录坏条目），跳过。中文译文覆盖由马坚承担（6236 节全）。

## 0a. 全量汉化（UiL10n 体系）


上游 arb 层本就有完整中文（345/345 词条），缺口在**硬编码在 Dart 代码里的 UI 文案**（作者阿语/波斯/普什图多语硬编码，约 2335 处/117 文件）。解决方案：

- **翻译表**：`tools/ui_l10n_zh/part1~13.tsv`（2532 条，键=原字符串，值=中文；术语按马坚译本体系：安拉/拜功/宣礼/晨礼/晌礼/晡礼/昏礼/宵礼/经注/赞词/莱麦丹/朝觐…）。
- **运行时层**：`lib/src/utils/ui_l10n.dart`（由 `tools/ui_l10n_gen.dart` 生成，勿手改）：
  - `UiL10n.t(context, s)`：widget 内使用，按当前 locale 判定；
  - `UiL10n.tStatic(s)`：无 context 场景（通知、后台任务），由 `LanguageCubit` 同步 `zhEnabled` 开关。
- **批量替换**：`tools/ui_l10n_apply.dart`（幂等，含枚举行豁免）+ `apply2.dart`（插值串按文本段包裹）+ `ui_l10n_fix.dart`（context→tStatic、const 级联自动修复）+ `ui_l10n_enum_fix.dart`（enum 常量上下文豁免）。
- **校对/审查**：`tools/glossary_check.dart`（术语一致性，0 缺失）、`hardcoded_scan.dart`/`literal_extract.dart`/`literal_bucket.dart`（残留扫描，注意 Windows 路径需归一化）。
- **有意保留阿语的内容**：古兰经经文与字体预览、azkar/祷词正文（念词属性）、诵经者专名（数据层）、正则/归一化映射/日期模板等功能字符串。
- 圣训/功修说明文字（sunnah 各页 description/evidence）已全部译为中文，圣训引文按马坚译本风格译出并保留出处标注。

## 1. 预装汉译（数据零网络依赖）

- 数据源：`D:\quran_arabic_chinese_authoritative.json`（114 章 / 6236 节，已校验完整）。
- 转换脚本：`tools/convert_translation.dart`
  运行：`dart run tools/convert_translation.dart <input.json>` → 生成
  `assets/preinstalled_translations/Chinese_Madinah_Reviewed_MaJian.simple.json`
  （格式 `{"章:节": {"t": "译文"}}`，与 App 译文存储一致）。
- 首启动预装：`lib/src/utils/quran_resources/preinstalled_translations.dart`
  → 在 `main.dart` 中 `PreinstalledTranslations.seed()` 调用；把资产解包进
  Hive box（`translation_Chinese_Chinese_Madinah_Reviewed_MaJian.simple.json`），
  注册为"已下载译本"，无选中译本时自动选中。
- 在线译文目录未动，仍可下载其他译本对照。

## 2. 段落阅读模式

- `lib/src/widget/ayah_paragraph/ayah_paragraph_card.dart`：新组件，把连续多节
  阿语合并为一段（乌斯曼体 + ﴿N﴾ 标记，点词弹出经文选项），所选译本各合并成一段
  译文（带节号）。
- `AyahByAyahInScrollInfoState.paragraphMergeCount`：1=逐节（默认）、5/10/20=按 N 节合并、
  -1=按 mushaf 页合并；持久化于 user box `ayahParagraphMergeCount`。
- 设置入口：经文阅读页右上角设置 → "段落阅读"（循环切换粒度）；横滑模式不受影响。
- 跟随朗诵滚动已适配（ayah→chunk 映射）。

## 3. 裁剪（按"必须联网才能用才裁"标准）

删除：
- `lib/features/content_feed` + `content_repository.dart` + `content_post.dart`（Firestore 在线信息流，原本就无入口）
- `lib/features/analytics` + `analytics_repository.dart` + `analytics_data.dart` + main.dart 中 AnalyticsTracker 调用
- `lib/src/features/prayer`（Aladhan 在线 API 版祈祷数据源，死代码；对应 test 一并删除）
- pubspec 依赖：`google_sign_in`（零引用）

### 3b. 第二轮死代码瘦身（全库可达性图清理）

基于 `lib/main.dart` 做支持条件导入（conditional import/export/part）的 BFS 可达性分析后，批量移除完全不可达的遗留代码与未用依赖：

- **代码文件**：`lib/` 下 Dart 文件 **408 → 255**（删除 **153 个不可达文件 / 36,514 行**，清理 **83 个空目录**），全部 3 个 `@pragma('vm:entry-point')` 入口文件与 `src/platform_services_io.dart` 均确认可达并保留。
- **主要移除模块**：
  - 未接线的 Clean-Arch 重写：`src/features/{quran,audio,azkar,hifz,tafsir,qibla}`（68 个文件）
  - 未接线功能目录：`features/prayer_times`（11）、`features/update_dialog`（4）、`features/notifications`（1）、`features/sunnah` 内 1 个遗留页
  - 遗留页面/组件：`src/screen/{mushaf,surah_list_view,settings,onboarding,quran_reader,setup,collections,prayer_time}`（27）、`src/widget/{quran_script,jump_to_ayah,preview_quran_script,bug_report,canvas,components}`（14）、`src/shared`（5）
  - 遗留核心/元数据：`src/resources`（3 个大文件）、`core/{models,constants,repositories}`（7）、`src/core/{error,network,audio,notifications,services}`（8）、`src/constants`（2）、`src/utils`（1）
- **测试文件**：删除 `test/src/features/` 下 5 个仅引用死代码的 bloc 测试（**15 → 10** 个测试文件）。
- **依赖精简（`pubspec.yaml`）**：共移除 **17 个直接依赖**（`pub get` 净减 **46 个**直接/传递包）：
  - `dependencies`（13 个）：`injectable`、`retrofit`、`json_annotation`、`freezed_annotation`、`dartz`、`go_router`、`connectivity_plus`、`rxdart`、`wakelock_plus`、`shimmer`、`sensors_plus`、`cloud_firestore`、`googleapis_auth`
  - `dev_dependencies`（4 个）：`build_runner`、`freezed`、`json_serializable`、`mockito`
  - 保留 `cupertino_icons`、`html`（含 `dependency_overrides: html: 0.15.5` 适配 `flutter_html` 3.0.0）、`firebase_core`、`firebase_messaging`、`firebase_auth`。
- **验证结果**：`flutter pub get` 退出码 0；全库 `flutter analyze --no-pub` **0 error**（20 条既有 warning）；对齐 2 处既有过时测试断言（默认语言 `'ar'→'zh'` 与 `AppColors` 浅/深色 `primary` 容器断言）后 `flutter test --no-pub` **62 通过 / 0 失败**。

保留（离线可用）：azkar（内置 JSON）、祈祷时间（adhan_dart 本地计算）、朝向罗盘（传感器）、
sunnah（内置内容）、通知/桌面小组件、经注/译文/音频下载、Firebase（auth/firestore/messaging）、
背诵模式、书签笔记等。

## 4. 身份与构建

- 包名：`com.readapp.quran`（原 `com.idrisium.alfurkan`，含 manifest 组件名、
  google-services.json 主 client、proguard、appGroupId 已同步）
- 应用名：`古兰经诵读`（AndroidManifest android:label；翻译表中 الفُرقان 及各处应用名引用同步改为"古兰经诵读"）
- 依赖适配 Flutter 3.47.5：Kotlin 2.1.21→2.2.20（settings.gradle.kts）、
  `dependency_overrides: html 0.15.5`（flutter_html 3.0.0 兼容）、simple_icons ^16.23.0
- 补建了上游缺失的 `lib/core/constants/service_account_key.dart`（空 stub，
  FCM 发送会优雅降级，本地通知不受影响）
- 构建：`flutter build apk --release`（无 keystore 时自动用 debug 签名；上架需自建 keystore 并在
  `android/key.properties` 配置）
- 国内构建环境：`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`、
  `PUB_HOSTED_URL=https://pub.flutter-io.cn`；Gradle 用腾讯镜像（gradle-wrapper.properties）

## 5. 后续可选

- 逐字（词级）中文对照：需词级对齐数据（QUL 无中文逐词）；现有译文 JSON 的阿语部分
  可作分词基础，接入方案 = 自定义词级数据源 + 点词面板替换。
- 全文搜索：`arabic_normalized`（转换脚本暂未输出，可扩展）建索引。
- 中文 UI 补全：l10n 缺词条回退英文，可逐步补 `lib/l10n/app_zh.arb`。

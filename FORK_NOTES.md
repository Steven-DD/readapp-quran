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

## 0t. 响应式多尺寸桌面小组件、4-Tab 主架构与 Stitch 美学升级（阶段 1 + 阶段 2）

依据 Stitch 项目（`古兰经诵读 — 整体美学升级与响应式小组件`）`DESIGN.md` 完成零新增依赖改造：

- **轻量动效与可视化原语**：新增 `lib/src/theme/app_motion.dart`（`Spatial / Effects` 物理弹簧令牌与 `disableAnimations` 无障碍自动降级）、`lib/src/widget/components/solar_arc_painter.dart`（270° 圆环与 180° 天穹太阳时光弧，供 App 拜功页与桌面小组件共用）及 `lib/src/widget/components/rolling_number_text.dart`（等宽数字纵向滚轮）。
- **多尺寸响应式桌面小组件（阶段 1）**：
  - `widget_design_tokens.dart` 新增 `浅色宣纸` (`warm_paper`) / `深色曜石` (`obsidian_gold`) / `跟随系统` (`auto_system`)（保留原 12 套经典配色）、`fullBleed` 无双层圆角渲染、`半透明通透`、`随礼拜时段微变光晕` 与同心圆角计算。
  - 新增 `responsive_prayer_widget_design.dart`（`1×1 / 2×2 / 4×2 / 4×4`）、`responsive_ayah_widget_design.dart`（`2×1 / 2×2 / 4×2 / 4×4`，底部 `换一节 / 打开诵读` 双热区）及 `responsive_zekr_widget_design.dart`（`1×1 / 2×1 / 2×2`）。
  - `ayah_of_the_day_service.dart` 支持多桶位图渲染、`auto_system` 双套昼夜图、朝向角度/开斋时刻计算及 `refresh_ayah` 后台回调（`HomeWidget.registerInteractivityCallback`）。
  - Android 侧升级 `WidgetBitmapHelper.kt` 与全部 5 个 `*WidgetProvider.kt`，接入 Android 12+ `RemoteViews(Map<SizeF, RemoteViews>)`（低版本 `onAppWidgetOptionsChanged` 兜底 + 紧 IPC 机型回退）、`@android:dimen/system_app_widget_background_radius` 系统圆角剪裁、`widget_image_dual_action.xml` 双热区及 `HomeWidgetBackgroundReceiver`。
  - 重构 `home_widget_studio_screen.dart` 为带实时壁纸预览台与平滑断点形变预览的小组件工坊。
- **4-Tab 主架构与整体美学升级（阶段 2）**：
  - `app_colors.dart` 升级为暖宣纸 `#FFF9EF` + 静谧鼠尾草绿 `#244636`（浅色）与深暖曜石 `#15130E` + 柔鼠尾草 `#A9CFB9` + 暖金 `#E9C17B`（深色）。
  - 新增 `main_shell_screen.dart`（`诵读 / 礼拜 / 赞词 / 设置`，`IndexedStack` 状态保活 + 抄本沉浸时顶/浮/底三栏同步收起）及扁平细线按频排序的 `settings_hub_screen.dart`（收拢原侧边抽屉全部 13 项功能 + 播放列表快捷入口），`main.dart` 默认入口切换至 `MainShellScreen`。
  - `time_list_of_prayers.dart` 顶部卡片升级为 `SolarArcWidget` + `RollingNumberText` 倒计时；`azkar_categories_screen.dart` 与 `azkar_detail_screen.dart` 对齐新色板与紧凑计数条动效。
- **审阅修复**：
  - `WidgetBitmapHelper.kt` 启动意图改为 `HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION`（含 API 34+ 后台启动选项），确保点击小组件能准确触发 `home_widget` 深链。
  - 移除 `main.dart` 中重复的 `_setupHomeWidgetDeepLinks()`，统一收口至 `MainShellScreen`（先 `popUntil(isFirst)` 再切 Tab / 跳经文）。
  - 移除 `settings_hub_screen.dart` 硬编码版本号并透传 `PrayerTimePage.bottomNavInset` 至 `TimeListOfPrayers`。

## 0s. 全量资源镜像上 Hugging Face 与 APK 瘦身

- **公开资源仓库统一收口**（[DingAI/readapp-quran-assets](https://huggingface.co/datasets/DingAI/readapp-quran-assets)，CN 镜像 [hf-mirror.com](https://hf-mirror.com/datasets/DingAI/readapp-quran-assets)）：
  - 检索 Hugging Face 公开库后确认无与本 App BZip2 `.json.txt` 目录结构及 `word_eerab`/`word_tasreef`/`word_qeraat` JSON ZIP 兼容的现成仓库。
  - 将全部上游可达资源按原路径镜像上传（`commit/b4ff936a`，合计 **252 个文件 / `132.74 MB`**，清单见 `resources_manifest.json`）：
    - **186 / 187** 本古兰经译文（含马坚译本、马金译本）
    - **39** 本古兰经经注（含中文《古兰经简明注解》）
    - **15 / 15** 套逐词高亮分段时间轴
    - **5** 语种章节简介 + 城市数据库 `worldcities.json.txt`
    - `fallbacks/mutashabiha_data.json`（相似经文纯 JSON 回退源）
    - `word_info/`：**`word_eerab.zip`、`word_tasreef.zip`、`word_qeraat.zip`**（语法 / 词法 / 诵读读法词级包）
  - 经 `hf-mirror.com` 逐条实测，8 类关键直链全部返回 **`HTTP 200`**。
  - （注：上游 `quran-backend` 原本 404 的 1 本荷兰语译文与部分 `tafsir_api/*` 条目，以及 GitHub 404 的 `risan/quran-json` `quran_transliteration.json` 自动跳过。）
- **全端多镜像直连改造**：
  - [apis_urls.dart](lib/src/api/apis_urls.dart)：新增 `hf-mirror.com` → `huggingface.co` → `vercel` → `render` 多镜像列表与黏性回退请求工具（自动跳过非 200 与 HTML 错误页，`connectTimeout: 12s` / `receiveTimeout: 45s`），并新增 `wordInfoZipUrls` 与 `candidateFallback*Urls`。
  - 全量接入 6 个资源下载器与词级仓库：[quran_translation_function.dart](lib/src/utils/quran_resources/quran_translation_function.dart)（含章节简介）、[quran_tafsir_function.dart](lib/src/utils/quran_resources/quran_tafsir_function.dart)、[quran_mutashabihat_function.dart](lib/src/utils/quran_resources/quran_mutashabihat_function.dart)、[quran_transliteration_function.dart](lib/src/utils/quran_resources/quran_transliteration_function.dart)、[segmented_resources_manager.dart](lib/src/utils/quran_resources/segmented_resources_manager.dart)、[address_selection.dart](lib/src/screen/location_handler/manual_selection/address_selection.dart)、[word_info_repository.dart](lib/src/utils/quran_resources/word_info_repository.dart)。
- **APK 瘦身（保留 ~2.1 MB 核心中文离线阅读）**：
  - `pubspec.yaml` 移除 `- assets/audio_bundled/`（省 **`855.7 MB`**；本地 `assets/audio_bundled/` 保留作备份且仍在 `.gitignore`）；[audio_bundle_service.dart](lib/src/core/audio/audio_bundle_service.dart) 增加首包探测以在瘦身包中静默跳过解压。
  - 移除 `assets/wahy/preinstalled/word_{eerab,tasreef,qeraat}.zip`（省 **`6.0 MB`**），改为需要时从 `hf-mirror.com` 一键下载解压。
  - **均衡瘦身补充（方案 1）**：
    - 移除内置阿语萨阿迪经注 `assets/wahy/json/Tafseer_Al_Saddi.json`（**`6.11 MB`**，已确认 `hf-mirror.com` 在线返回 `HTTP 200`）；同步更新 [default_offline_resources.dart](lib/src/utils/quran_resources/default_offline_resources.dart)、[quran_tafsir_function.dart](lib/src/utils/quran_resources/quran_tafsir_function.dart)、[preinstalled_translations.dart](lib/src/utils/quran_resources/preinstalled_translations.dart) 为按需从 HF 下载，避免空 box / 误标已下载。
    - 移除未用的 5 个 `Cairo-*.ttf` 字体（约 `0.84 MB`）及 `assets/dev/dev image.jpg`、`99122172.jpg`（`1.51 MB`），将 [azkar_share_screen.dart](lib/src/screen/azkar/azkar_share_screen.dart) 字体列表中 5 个 `Cairo-*` 项收敛为 `NotoSans`。
    - 清理仓库内 0 引用的冗余大文件：`taher.jpg`（`3.19 MB`）、`wdee3.jpg`（`1.97 MB`）、`qader.jpg`（`0.74 MB`）、`qpc-hafs-word-by-word.json.gz`（`1.59 MB`）、`qpc-v4.json.gz`（`1.28 MB`）。
  - 保留开箱即用核心中文离线资产：`Chinese_Madinah_Reviewed_MaJian.simple.json`（880 KB）、`tafsir_zh_abridged.json.txt`（557 KB）、`segments_abdul_basit_murattal.json.txt`（331 KB）、`azkar.json`（311 KB，293/293 全量中文译注）及 `qcf4.zip` 抄本字体。
- **验证结果**：
  - 新增单元测试 [apis_urls_mirror_test.dart](test/src/api/apis_urls_mirror_test.dart)。
  - `flutter analyze --no-pub`：**`No issues found!`**（`0 error / 0 warning`）；`flutter test --no-pub`：**`120/120 passed`**。

## 0r. Hugging Face Dataset 音频托管与 CN 镜像直连（方案 A）

- **自建公开 Dataset 仓库**（[DingAI/readapp-quran-assets](https://huggingface.co/datasets/DingAI/readapp-quran-assets)）：
  - 上传默认诵读者 `Abdul Basit Abdus Samad (Murattal)` 全本 **114 章 64kbps 整章 ZIP**（`audio/abdul_basit_murattal/001.zip`–`114.zip`，合计 `855.7 MB`，与内置逐词高亮分段时间轴毫秒对齐）。
  - 同步上传 `manifest.json`（114 章文件大小、SHA-256 与节数清单）与 `README.md`。
- **新增镜像路由层** [hf_audio_mirror.dart](lib/src/core/audio/services/hf_audio_mirror.dart)：
  - 默认诵读者整章 ZIP：`hf-mirror.com` → `huggingface.co`（`DingAI/readapp-quran-assets`）。
  - 全列表 **71/88** 位诵读者（68 条 EveryAyah 目录 + 3 条非 EveryAyah 源：`AbdulBaset/Mujawwad`、`Minshawi/Mujawwad`、`Mohammad_al_Tablaway_128kbps`）直连已核验的 `maqra-project/*` 镜像：`hf-mirror.com` → `huggingface.co` → 原上游地址。
- **下载与在线播放升级**：
  - [offline_audio_service.dart](lib/src/core/audio/services/offline_audio_service.dart)：为 `_dio` 增加 `15s` 连接超时；默认诵读者新增单请求整章 ZIP 下载与后台 isolate 解压快路径（带进度预估、临时文件清理与失败回退逐节下载）；逐节下载支持多镜像黏性回退（记录当前可用镜像下标，减少重复超时）。
  - [audio_player_manager.dart](lib/src/core/audio/player/audio_player_manager.dart)：`getUrlOfAudioFromAyahKey` 统一委托给 `HfAudioMirror.preferredAyahUrl`，在线流式播放同步走 `hf-mirror.com` CN 直连。
- **验证结果**：
  - 新增单元测试 [hf_audio_mirror_test.dart](test/src/core/audio/hf_audio_mirror_test.dart)。
  - `flutter analyze --no-pub`：**`No issues found!`**（`0 error / 0 warning`）；`flutter test --no-pub`：**`117/117 passed`**。

## 0q. 第二批：赞词（Azkar）全量中文译注、分类检索与双语阅读增强

- **数据层全量汉化**（[azkar.json](assets/wahy/json/azkar.json)，318,971 B，保留全部阿语原字段不动）：
  - **293/293** 条赞词新增 `translation_zh`（简体中文译文）；全部 **23** 种非空 `description` 与 **267** 种非空 `reference` 完整译为 `description_zh` 与 `reference_zh`。
  - **古兰经经文严格对齐内置马坚译本**（`Chinese_Madinah_Reviewed_MaJian.simple.json`）：覆盖 `2:255`（库尔西经文）、`112`/`113`/`114`（求护三章）、`3:190-200`、`2:285-286`、`57:3`、`2:201`（共 16 条条目）。
  - **先知祷词**：77 条手工精校/补译（涵盖全部古兰经条目、清晨/傍晚赞词、21 条未匹配条目、模糊匹配拆分与 OCR 勘误，严格区分清晨/傍晚语境及 `113`/`114` 独立措辞）+ 216 条基于 `azaan-hisn`（`zh/*.json`）清洗后的精确匹配（清除 `①-⑳`、`※`、`ﷺ`、`•`、繁体异体字、错别字与尾部重复圣训出处/遍数）。
  - 自动化校验 **0 缺陷**：0 缺失、0 阿语字符残留、0 乱码符号/残余英文字母、引号与括号全平衡。
- **赞词详情页双语阅读升级**（[azkar_detail_screen.dart](lib/src/screen/azkar/azkar_detail_screen.dart)）：
  - 卡片顶部新增 `Icons.translate_rounded` 中译显隐开关（持久化于 `Hive.box("user")` 键 `azkar_show_translation`）。
  - 中文模式下在阿语正文下方展示优雅分隔线与 `NotoSans` 中文译文、LTR `功德与说明` 提示框及 `出处：` 引用；阿语模式下保持原 RTL 布局不受影响。
  - 升级文本分享（`_shareCurrentZekr`）：中文模式附带译文、功德说明与出处。
- **分类检索、分享图与小组件联动**：
  - [azkar_categories_screen.dart](lib/src/screen/azkar/azkar_categories_screen.dart)：修复中文模式下分类图标因比对译文而非阿语原键导致失效的 bug；新增顶部圆角搜索栏（支持检索中文分类名、阿语分类名、`translation_zh`、`description_zh` 与阿语正文）及空状态提示，统一 `NotoSans` 字体。
  - [azkar_share_screen.dart](lib/src/screen/azkar/azkar_share_screen.dart)：中文模式下向 `AzkarShareDesign` 传递中文化分类名、`description_zh` 与 `reference_zh`。
  - [ayah_of_the_day_service.dart](lib/src/core/services/ayah_of_the_day_service.dart)：`_getRandomZekr` 在中文模式下优先使用 `description_zh` 并附带返回 `translation`。
- **测试与验证**：
  - 新增 [azkar_data_test.dart](test/src/screen/azkar/azkar_data_test.dart)（校验 293/293 字段完整、零非法字符与关键语义抽检）。
  - 扩展 [azkar_detail_screen_test.dart](test/src/screen/azkar/azkar_detail_screen_test.dart)（覆盖中文译注渲染、译文开关持久化、阿语模式回退及 `font_scale = 2.0` 无溢出）。
  - `flutter analyze --no-pub`：**`No issues found!`**（`0 error / 0 warning`）；`flutter test --no-pub`：**`112/112 passed`**。

## 0p. 第一批工程收尾（零 Warning / 去 DMMono / `.gitignore` / 中文全文检索）

- **`.gitignore` 清理**：补充忽略 `android/.kotlin/` 构建缓存目录。
- **彻底移除 `GoogleFonts.dmMono` 离线告警**：[time_list_of_prayers.dart](lib/src/screen/prayer_time/time_list_of_prayers.dart)（6 处）与 [qibla_direction.dart](lib/src/screen/qibla/qibla_direction.dart)（4 处）全部替换为 `NotoSans` + `FontFeature.tabularFigures()`，并移除 `google_fonts` 导入。
- **清空全部 13 条既有 `flutter analyze` warning**：修复 `image_customization_model.dart`（自定义尺寸损坏字符串 `'x)'`）、`azkar_share_screen.dart`、`wahy_feedback_dialog.dart`、`quran_script_view.dart`（移除未用 `_paragraphChunks`）、`app_language_settings.dart`（消除嵌套 `UiL10n.t` 与 `context` 遮蔽）、`notification_settings_page_enhanced.dart`、`quran_tafsir_function.dart`、`quran_translation_function.dart`、`segmented_resources_manager.dart`、`reciter_overview.dart`（移除未用 `translatedStyle`）。全库现为 **0 error / 0 warning**。
- **离线中文译文全文检索（马坚译本 6,236 节）**：
  - [quran_search_engine.dart](lib/src/utils/quran_search_engine.dart) 新增 `containsChineseQuery`、`normalizeChineseSearchQuery`、`isSearchableQuranQuery`（支持单字中文检索如「忍」「孝」「光」）以及懒加载缓存的马坚译本全文索引（支持精确短语与空格多词匹配、章内筛选，并返回阿语原文 + 中文译文）。
  - [search_screen.dart](lib/src/screen/search/search_screen.dart) 接入中文检索提示、空历史快捷示例词（`忍耐` / `孝敬父母` / `天堂` / `光明`）、中文匹配次数统计、`ChineseSearchHighlightedText` 高亮卡片、深色模式可读性及复制含译文，点击仍精准跳转抄本对应节。
  - 新增单元测试与组件测试 [quran_search_engine_test.dart](test/src/utils/quran_search_engine_test.dart)。

## 0o. 赞词详情页（`AzkarDetailScreen`）计数器与卡片重构

重设计 [azkar_detail_screen.dart](lib/src/screen/azkar/azkar_detail_screen.dart)，替换卡片内突兀的超大圆形计数球：

- **阅读卡片精简**：移除暗色模式右上角被裁切的大圆背景与卡片内 `120×120` 计数球；顶部增加轻量化工具条（`念诵 N 遍` / `已完成` 胶囊 + 制图/分享按钮），正文居中舒展排布并保留说明框与出处标注。
- **底部人体工学电子念珠栏（Tasbih Dock）**：固定于底部 `SafeArea` 内，包含「重置」按钮 + 主胶囊计数按钮（左侧 `36×36` 动态环形进度条显示 `剩余/总遍数`，右侧清晰文案 `点击计数 · 剩余 X / N` / `点击完成（1 遍）` / `已完成`，带按压微缩反馈与完成绿态）+「下一条」按钮。
- **细节与健壮性**：修复分享文案遗漏 `reference` 的既有 bug；自动翻页延迟回调增加 `_currentIndex == tappedIndex && _counts[tappedIndex] == 0` 守卫防止手动切页/重置后误跳；字号弹窗补齐 `pt` 数值徽章；`azkar_detail_font_size` 改用 `num.toDouble()` 防转换异常。
- **验证结果**：新增 [azkar_detail_screen_test.dart](test/src/screen/azkar/azkar_detail_screen_test.dart)（覆盖倒数、重置、完成自动翻页及浅色 `font_scale = 2.0` 无溢出）。

## 0n. 资源详情页（`TafsirView`）UI 重构与精简

将注解页「更多」进入的资源详情页 [tafsir_view.dart](lib/src/screen/tafsir_view/tafsir_view.dart) 统一为全应用标准的 **「顶栏（详情）→ TabBar → 内容」** 结构：

- **移除冗余交互**：彻底移除顶部的「编辑」「排序」按钮、关闭按钮、拖拽重排底部弹窗、长按固定面板状态与提示条，以及切换 Tab 时闪屏的独立加载 `Scaffold`。
- **标准顶栏与导航**：`AppBar` 居左返回箭头、居中标题 **`详情`**（新增 `tools/ui_l10n_zh/part22_widgets.tsv` 中 `التفاصيل → 详情`），下方直挂 5 个等宽风格 Tab（经注 / 语法解析 / 词法形态 / 诵读读法 / 相似经文），并新增 `initialTab` 参数以在点击「上一节 / 下一节」时保持当前 Tab。
- **卡片样式与细节修复**：
  - 经文卡片顶部增加章节编号胶囊，底部导航栏取消 `extendBody: true` 防止遮挡末张卡片。
  - `_sectionCard` / `_wordInfoCard` / `_mutashabihatCard` 统一为「左侧标题/词条徽章 + 右侧分享按钮 + 细分隔线 + 正文」。
  - 修复 `_wordInfoCard` 阿语语法/词法/诵读内容方向误套 LTR 的问题（改为按文本语言动态判定中文 LTR / 阿语 RTL）。
  - 修复 `_mutashabihatCard` 关联经文键误渲染空字符串 `Text('')` 的问题（改为 `mutsDisplay.join(" · ")`）。
  - 同步消除 3 条既有 `flutter analyze` warning（2 条 `_loadSections` 跨异步 `BuildContext` 与 1 条已废弃 `onReorder`）。

## 0m. 桌面小组件全面升级（iOS WidgetKit / Google M3 Glance 风格与 5 款独立组件）

参考 Apple WidgetKit HIG 与 Google Material 3 Glance 设计规范，重构共享设计令牌与小组件渲染架构，扩展为 **5 款独立可添加的 Android 桌面小组件**（含 3 套可切换视觉风格 × 12 套精选主题）：

- **共享设计系统**：新增 [widget_design_tokens.dart](lib/src/screen/settings/widgets/widget_design_tokens.dart)（`WidgetVisualStyle`：`iOS 极简` / `Google M3` / `经典抄本`；`WidgetThemePreset` 动态本地化名称与双色渐变/容器/柔光色；`WidgetCardShell`；`widgetPrayerPhaseIcon`；`formatWidgetRemainingTime`）。
- **5 款小组件视图（均零 `BuildContext` 本地化依赖，后台 isolate 安全）**：
  1. **每日经文**（[premium_widget_design.dart](lib/src/screen/settings/widgets/premium_widget_design.dart)，4×2）：顶栏类型徽章与章节点标签、居中阿语主视觉、底部伊历日期饰条。
  2. **每日经文 · 译注**（新增 [ayah_study_widget_design.dart](lib/src/screen/settings/widgets/ayah_study_widget_design.dart)，4×3）：上方阿语经文 + 下方嵌套译注卡片，支持 `仅译文` / `仅简注` / `译文 + 简注` 三种模式。
  3. **礼拜时间**（[prayer_widget_design.dart](lib/src/screen/settings/widgets/prayer_widget_design.dart)，4×2）：顶栏伊历日期与下一拜倒计时徽章 + 底部 6 格等宽时刻表（已过拜功降透，下一拜胶囊高亮，等宽表格数字 `tabularFigures`）。
  4. **下次礼拜**（新增 [next_prayer_widget_design.dart](lib/src/screen/settings/widgets/next_prayer_widget_design.dart)，2×2 方形）：聚焦展示下一拜名称、大号时刻、倒计时胶囊、时间段进度条与起止标签。
  5. **每日赞词（精简）**（[zekr_mini_widget_design.dart](lib/src/screen/settings/widgets/zekr_mini_widget_design.dart)，2×1）：接入统一主题/风格外壳与侧边饰条。
- **数据与渲染服务升级**：[ayah_of_the_day_service.dart](lib/src/core/services/ayah_of_the_day_service.dart) 新增 `cleanStudyText` 与 `loadAyahStudyData`（读取当前选中或预装马坚译本与《古兰经简明注解》，支持关联经文跳转解析）；升级 `_calculatePrayerTimes` 输出已过拜功、进度比例、剩余分钟与伊历日期；独立 `try/catch` 渲染并推送全部 5 个 Provider。
- **Android 原生接入**：抽取 [WidgetBitmapHelper.kt](android/app/src/main/kotlin/com/readapp/quran/WidgetBitmapHelper.kt)；新增 `AyahStudyWidgetProvider.kt`、`NextPrayerWidgetProvider.kt` 及对应布局/中文预览/provider XML，更新 `prayer_widget_provider.xml`、`strings.xml` 与 `AndroidManifest.xml`。
- **小组件工作台升级**：[home_widget_studio_screen.dart](lib/src/screen/settings/widgets/home_widget_studio_screen.dart) 扩展为 4 个 Tab（每日经文 / 经文译注 / 礼拜时间 / 下次礼拜），新增 3 风格切换器、译注显示模式切换、顶部一键刷新按钮与 `font_scale = 2.0` 防溢出适配。
- **本地化与测试**：新增 `tools/ui_l10n_zh/part22_widgets.tsv`（25 条，0 新增冲突）并重生成 `lib/src/utils/ui_l10n.dart`；新增 `test/src/screen/settings/widgets/home_widgets_design_test.dart`（覆盖工具函数与 5 款小组件 × 3 风格 × 深浅双主题无溢出渲染）。

## 0l. 拜功计算设置中文化与时区同步修复

修复拜功时间页计算设置文案不一致（阿文/英文混杂）及底部额外时间/禁用时间未转本地时区的问题：

- **教法学派外显与弹窗统一中文**：[time_list_of_prayers.dart](lib/src/screen/prayer_time/time_list_of_prayers.dart) 外层卡片原直接硬编码 `"شافعي"` / `"حنفي"` 未经 `UiL10n.t`，已统一改为 `UiL10n.t(context, (state.madhab ?? Madhab.shafi) == Madhab.shafi ? "المذهب الشافعي" : "المذهب الحنفي")`，同步修正选择器内默认选中判断。
- **全部 12 种计算方法汉化与默认回退对齐**：
  - 新增 `tools/ui_l10n_zh/part21_prayer_calc.tsv`，补齐全部 12 项计算方法中文译名及提醒提前量模板 `قبل {mins} د` → `提前 {mins} 分钟`，并运行 `tools/ui_l10n_gen.dart` 重新生成 `lib/src/utils/ui_l10n.dart`。
  - [calculation_method_enum.dart](lib/src/screen/prayer_time/models/calculation_method_enum.dart) 新增 `localizedName(BuildContext context)`；[time_list_of_prayers.dart](lib/src/screen/prayer_time/time_list_of_prayers.dart) 外层卡片与选择列表统一调用 `localizedName(context)`，并将两处遗留的 `CalculationMethod.egyptian` 回退对齐为 `CalculationMethod.muslimWorldLeague`。
  - 提醒提前量胶囊文案改为 `UiL10n.fmt(context, "قبل {mins} د", {"mins": minutes})`。
- **UTC → 本地时区同步修复**：
  - `adhan_dart` 返回的 `PrayerTimes` 原始时间字段为 UTC；[time_list_of_prayers.dart](lib/src/screen/prayer_time/time_list_of_prayers.dart) 中 `_buildExtraTimes`（封斋饭结束 `fajrLocal - 1m`、开斋时间 `maghribLocal`）与 `_buildForbiddenCard`（日出/正午/日落）全部改用本地化 getter，并在 `_forbiddenRow` / `_extraTile` 内增加 `isUtc ? toLocal() : time` 兜底转换。
  - [ayah_of_the_day_service.dart](lib/src/core/services/ayah_of_the_day_service.dart) 桌面拜功时间小组件 `formatTime` 同步补充 `isUtc ? toLocal() : time`。
- **验证结果**：新增单元测试 `test/src/screen/prayer_time/prayer_time_localization_and_tz_test.dart`。

## 0k. 高德地图附近清真寺 POI 列表（内联卡片、本地缓存与内置 Key）

将拜功时间页原附近清真寺功能模块（及其占位弹窗/模拟数据）重构为页面内联的 **最近 5 座清真寺 POI 列表卡片**，点击可拉起设备端已安装的地图应用导航；高德 Web 服务 Key 改为构建期注入内置，应用内不再提供 Key 配置界面：

- **URI Scheme 声明**：[AndroidManifest.xml](android/app/src/main/AndroidManifest.xml) `<queries>` 新增 `androidamap`、`baidumap`、`qqmap`、`geo`；[Info.plist](ios/Runner/Info.plist) `LSApplicationQueriesSchemes` 新增 `iosamap`、`baidumap`、`qqmap`。
- **Key 构建期注入（零明文入库）**：
  - [build.gradle.kts](android/app/build.gradle.kts)：读取 `android/key.properties` 中的 `aMap` 字段 → `manifestPlaceholders["amapWebKey"]`。
  - [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)：新增 `<meta-data android:name="com.readapp.quran.AMAP_WEB_KEY" android:value="${amapWebKey}" />`。
  - [MainActivity.kt](android/app/src/main/kotlin/com/readapp/quran/MainActivity.kt)：新增 `MethodChannel("com.readapp.quran/config")` 处理 `getAmapWebKey`。
  - [release.yml](.github/workflows/release.yml)：在 Android universal、Android arm64 与 iOS 构建步骤透传 `--dart-define=AMAP_WEB_KEY="${AMAP_WEB_KEY}"`（来自 `secrets.AMAP_WEB_KEY`）。
- **检索与缓存服务**：新增 `lib/src/screen/prayer_time/services/nearby_mosques_service.dart`：
  - 纯 Dart 坐标转换：`wgs84ToGcj02`、`gcj02ToWgs84`（两步不动点反解，西安往返误差 `< 1m`，境外原样透传）、`gcj02ToBd09`、`haversineDistanceMeters`。
  - 调用高德 v3 周边搜索（`https://restapi.amap.com/v3/place/around`，`keywords=清真寺`、`radius=20000`、`sortrule=distance`、`offset=5`），兼容高德 `address: []` / `tel: []` 空数组返回，常见 `infocode`（`10001`/`10003`/`10009` 等）友好中文提示。
  - Hive 本地缓存（键 `nearby_mosques_cache_v1`）：**24 小时内且移动 ≤ 500 米直接命中缓存（0 网络请求）**；网络异常或接口失败时，**10 公里内旧缓存自动降级展示**并附带提示条。
  - `resolveApiKey()` 读取顺序：编译期 `--dart-define=AMAP_WEB_KEY=...` → Android 原生 `MethodChannel("com.readapp.quran/config")`（`getAmapWebKey`）。
- **外部地图拉起**：新增 `lib/src/screen/prayer_time/services/map_app_launcher.dart`，自动检测本机已安装的高德 / 百度（转 BD-09）/ 腾讯地图，并始终提供系统默认地图（Android `geo:` / Apple 地图）与高德网页版兜底；无 Key 或接口异常时亦支持「用本机地图搜附近清真寺」。
- **UI 内联重构与瘦身**：
  - 新增 `lib/src/screen/prayer_time/widgets/nearby_mosques_card.dart`（内联卡片，无底部弹窗、无 Key 配置 UI）：直接展示距离最近的最多 5 座清真寺、缓存状态副标题、刷新按钮、过期缓存降级提示条以及「用本机地图搜附近清真寺」兜底按钮。
  - 删除已废弃的 `lib/src/screen/prayer_time/widgets/nearby_mosques_sheet.dart`。
  - 更新 `lib/src/screen/prayer_time/time_list_of_prayers.dart`：用 `NearbyMosquesCard(latLon: state.latLon, isDark: isDark)` 替换原 `_buildFeaturesCard`，并清理 785 行旧模拟弹窗代码（`_buildFeaturesCard`、`_showAddMosqueSheet`、`_showMyMosquesSheet`、`_buildMosqueCard`、`_showRateMosqueDialog`、`_showMosquesMapSheet`）。
- **验证结果**：
  - 单元测试 `test/src/screen/prayer_time/nearby_mosques_service_test.dart`（覆盖坐标往返、境外透传、BD-09 偏移、高德 JSON 解析与错误诊断、`resolveApiKey`、缓存命中/过期降级与地图 URI 构建）。
  - `flutter analyze --no-pub`：**0 error**（16 条既有 warning，0 新增）；`flutter test --no-pub`：**85/85 通过**。
  - `test37`（`1080×2400`，`font_scale = 2.0`，西安模拟定位）真机截图复核：内联卡片排版清晰、无溢出、无 Key 配置界面；替换为高德「Web服务」类型 Key 后已实测拉回真实西安最近 5 座清真寺（如西安化觉巷清真大寺 578 米），并验证 Hive 本地缓存命中（「本地缓存」）。

## 0j. 虚拟分页诵读自动翻页与全库高亮/自动定位排查修复

- **虚拟子页自动翻页（单页模式）**：
  - `packages/qcf_quran_with_update/lib/src/qcf_page.dart`：新增 `QcfPageVirtualLayout`、`computeQcfPageLayout`、`reportVirtualLayout` / `onVirtualLayoutComputed`，在排版阶段计算每节每个词所在的 `0-based` 虚拟子页索引。
  - **QCF 字形对齐根因修复**：KFGQPC QCF v1 字体中行内停顿/叩头符（`ۖ ۗ ۘ ۙ ۚ ۛ ۩`）和 `۞` 均占用独立字形（如 `2:7` 共 12 个朗读词、14 个字形），此前导致停顿符后的高亮词向后漂移且 `2:7` 末两词误落在 `1/7`。新增 `mapSpokenWordsToQcfGlyphIndices`（6236 节中 6206 节精确匹配，其余 30 节比例兜底）并跳过换行/零宽间隔符/空白符，同时修正两处 QCF 高亮循环与子页偏移映射。
  - `packages/qcf_quran_with_update/lib/src/quran_pageview.dart`：新增 `jumpToAyah(surah, verse, {wordIndex, animate})`，以 `_exactLayoutPages` + `_pendingTarget` 避免预估切片覆盖精确布局，在未达跨子页时保持无抖动不回弹。
- **全库高亮与自动定位排查修复**：
  - `lib/src/screen/mushaf/mushaf_screen.dart`：接入 `GlobalKey` 管理三种布局；统一 `_navigateToMushafLocation`（移除 `_openSearchScreen` 误拦虚拟分页的 `!_mushafPageController.hasClients` 守卫，补齐搜索/索引跳转临时高亮自动清理计时器）；移除冗余 `PlayerPositionCubit` 监听，改由 `AudioAyahHighlightCubit` 驱动 `_locateForAudio`；修复 `effectiveWordKey.startsWith("$key:")` 前缀误匹配（防 `1:10` 命中 `1:1`）及 `1-based → 0-based` 词索引换算；尊重 `wahy_auto_scroll_enabled` 开关。
  - `lib/src/screen/mushaf/widgets/mushaf_layout_widgets.dart`：公开 `DoublePageMushafState` / `ContinuousScrollMushafState`；修复 `DoublePageMushaf` 在 `build` 内重复创建 `PageController` 的泄漏/重置问题并锁定抄本 `RTL` 翻页方向；为双页与连续滚动模式补齐 `jumpToMushafPage` 及基于累计实测行高的偏移计算。
  - `lib/src/screen/search/search_screen.dart`：跳转返回前安全捕获 `AyahToHighlight`，避免 `pop` 后回调因 `context.mounted == false` 失效。
  - `lib/src/screen/settings/settings_page.dart`：持久化 `wahy_auto_scroll_enabled` 至 `Hive.box("user")` 并与抄本/逐节自动跟随联动。
  - `lib/src/screen/quran_script_view/quran_script_view.dart`：修复横向逐节模式 `reverse: true` 导致 `initialPage` 与 `_animateToAyahPage` 索引反转的问题（改用 `Directionality.rtl` + `reverse: false`），播放期间不反向抢占 `AyahKeyCubit`，并补充 `mounted` 保护。
  - `lib/src/widget/ayah_paragraph/ayah_paragraph_card.dart`：为段落阅读模式补齐 `AudioAyahHighlightCubit` 与 `AyahToHighlight` 经文高亮。
- **验证结果**：
  - 新增单元测试 `test/src/screen/mushaf/virtual_pagination_locate_test.dart`（覆盖子页定位、双页映射、前缀防撞、`2:7`/`2:26` 与比例兜底）。
  - `flutter analyze --no-pub`：**0 error**（16 条既有 warning，0 新增）；`flutter test --no-pub`：**75/75 通过**。
  - `test37`（`1080×2400`，字号 `52`）实测：索引跳至第 2 章准确落到 `2 | 1/2`；播放 `2:7` 时 `ٱللَّهُ`（2s）、`سَمْعِهِمْ`（6s）、`أَبْصَارِهِمْ`（10s）逐词高亮精准无偏移，朗诵至 `عَذَابٌ عَظِيمٌ`（14.5–15.5s）时**自动从 `1/7` 翻至 `2/7`** 并高亮 `عَظِيمٌ`；logcat 零 `FATAL`/`Exception`/`Error`/`Unhandled`。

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
- 全文搜索：已实现阿语归一化 + 离线马坚译本中文全文检索（`0p`）。
- 中文 UI 补全：`app_zh.arb` 与 `app_en.arb` 已对齐（345 / 345，缺失 0 条）。

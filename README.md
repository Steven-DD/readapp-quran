# 古兰经诵读（readapp-quran）

免费、无广告、离线优先的中文《古兰经》学习与诵读应用，基于 Flutter 构建。

## 主要特性

- **604 页 QCF 抄本排版**：保留传统阿拉伯语右翻页习惯，支持经文高亮、页码索引与书签笔记。
- **全中文本地化界面**：UI、导航、弹窗、通知栏、媒体控制栏与桌面小组件均已适配简体中文 LTR 排版；经文、逐词词条与赞词原文保持阿语 RTL 显示。
- **离线优先核心数据**：内置全本阿语经文、马坚译本（麦地那校审版）、《古兰经简明注解》中文经注、604 页 QCF 字体、赞词集、拜功圣行与小净圣行。
- **日常实用工具**：拜功时间本地计算（`adhan_dart`）、朝向罗盘与 AR 朝向、通读（Khatma）计划与提醒、每日经文/赞词/礼拜时间 Android 桌面小组件。
- **音频诵读**：支持多诵读者与离线章节管理（标准发布版按需下载音频）。

## 下载与安装（Releases）

前往本仓库 [Releases](https://github.com/Steven-DD/readapp-quran/releases) 页面下载对应安装包（附 `SHA256SUMS.txt` 校验文件）：

| 平台 | 文件名格式 | 说明 |
| --- | --- | --- |
| Android（通用） | `readapp-quran-<tag>-android-universal.apk` | 包含全部 ABI，兼容绝大多数安卓设备 |
| Android（ARM64） | `readapp-quran-<tag>-android-arm64-v8a.apk` | 体积更小，推荐现代 64 位安卓手机安装 |
| iOS（未签名） | `readapp-quran-<tag>-ios-unsigned.ipa` | 供 AltStore / SideStore / Sideloadly / TrollStore 等侧载工具自签安装 |

> **说明**：GitHub Actions 自动发布的均为**标准版**（内置全本经文、中文译本、中文经注、QCF 字体、赞词、圣行与拜功算法，诵读音频按需下载）。如需全本离线音频整合版，可自行运行 `tools/` 脚本打包或关注后续单独附件。

## 本地构建

环境要求：Flutter（stable，Dart >= 3.10）、JDK 17、Android SDK（构建 Android）；macOS + Xcode + CocoaPods（构建 iOS）。

```bash
mkdir -p assets/audio_bundled
flutter pub get
flutter analyze --no-fatal-warnings
flutter test

# Android
flutter build apk --release

# iOS（无签名）
flutter build ios --release --no-codesign
```

> 本仓库不包含私有 Firebase 密钥与签名证书；Android 构建会在缺少 `android/app/google-services.json` 时自动跳过 `google-services` 插件，iOS 亦已移除对 `GoogleService-Info.plist` 的硬依赖，核心离线功能均可正常构建运行。

## 开源协议与致谢

本项目沿用并完整保留原仓库 [LICENSE](LICENSE)（MIT + Apache-2.0）。

感谢以下上游项目与公开数据源：

- [IDRISIUMCorp/al-furkan-quran-flutter-app](https://github.com/IDRISIUMCorp/al-furkan-quran-flutter-app) — 本项目最初基于该开源底座进行中文本地化改造与精简。
- KFGQPC（法赫德国王印经局）— QCF 古兰经字体与乌斯曼体文本。
- 马坚译本（麦地那校审版）— 简体中文译文。
- Quranic Universal Library (QUL) — 中文《古兰经简明注解》及逐词分段数据。
- Tanzil / Quran.foundation — 经文数据与诵读音频资源。

import "dart:io";

import "package:al_furkan/src/screen/prayer_time/services/nearby_mosques_service.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";
import "package:url_launcher/url_launcher.dart";

/// Builds and launches external map app URIs for a mosque or nearby search.
class MapAppLauncher {
  static Uri buildAmapUri(NearbyMosque m, {required bool isIOS}) {
    final scheme = isIOS ? "iosamap" : "androidamap";
    return Uri(
      scheme: scheme,
      host: "viewMap",
      queryParameters: {
        "sourceApplication": "ReadApp",
        "poiname": m.name,
        "lat": m.gcjLat.toStringAsFixed(6),
        "lon": m.gcjLon.toStringAsFixed(6),
        "dev": "0",
      },
    );
  }

  static Uri buildBaiduMapUri(NearbyMosque m) {
    final bd = gcj02ToBd09(m.gcjLat, m.gcjLon);
    return Uri(
      scheme: "baidumap",
      host: "map",
      path: "/marker",
      queryParameters: {
        "location":
            "${bd.lat.toStringAsFixed(6)},${bd.lon.toStringAsFixed(6)}",
        "title": m.name,
        "content": m.address.isNotEmpty ? m.address : m.name,
        "coord_type": "bd09ll",
        "src": "com.readapp.quran",
      },
    );
  }

  static Uri buildTencentMapUri(NearbyMosque m) {
    final markerValue =
        "coord:${m.gcjLat.toStringAsFixed(6)},${m.gcjLon.toStringAsFixed(6)};title:${m.name};addr:${m.address.isNotEmpty ? m.address : m.name}";
    return Uri(
      scheme: "qqmap",
      host: "map",
      path: "/marker",
      queryParameters: {"marker": markerValue, "referer": "readapp"},
    );
  }

  static Uri buildSystemGeoUri(NearbyMosque m, {required bool isIOS}) {
    if (isIOS) {
      return Uri.https("maps.apple.com", "/", {
        "ll": "${m.wgsLat.toStringAsFixed(6)},${m.wgsLon.toStringAsFixed(6)}",
        "q": m.name,
      });
    }
    return Uri(
      scheme: "geo",
      path: "${m.wgsLat.toStringAsFixed(6)},${m.wgsLon.toStringAsFixed(6)}",
      queryParameters: {
        "q":
            "${m.wgsLat.toStringAsFixed(6)},${m.wgsLon.toStringAsFixed(6)}(${m.name})",
      },
    );
  }

  static Uri buildAmapWebFallbackUri(NearbyMosque m) {
    return Uri.https("uri.amap.com", "/marker", {
      "position":
          "${m.gcjLon.toStringAsFixed(6)},${m.gcjLat.toStringAsFixed(6)}",
      "name": m.name,
      "coordinate": "gaode",
      "callnative": "1",
    });
  }

  static Uri buildNearbySearchFallbackUri(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    return Uri.https("uri.amap.com", "/search", {
      "keyword": "清真寺",
      "center": "${gcj.lon.toStringAsFixed(6)},${gcj.lat.toStringAsFixed(6)}",
      "callnative": "1",
    });
  }

  static Uri _buildAmapAroundSearchUri(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    final scheme = isIOS ? "iosamap" : "androidamap";
    return Uri(
      scheme: scheme,
      host: "arroundpoi",
      queryParameters: {
        "sourceApplication": "ReadApp",
        "keywords": "清真寺",
        "lat": gcj.lat.toStringAsFixed(6),
        "lon": gcj.lon.toStringAsFixed(6),
        "dev": "0",
      },
    );
  }

  static Uri _buildSystemNearbySearchUri(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    if (isIOS) {
      return Uri.https("maps.apple.com", "/", {
        "ll": "${wgsLat.toStringAsFixed(6)},${wgsLon.toStringAsFixed(6)}",
        "q": "清真寺",
      });
    }
    return Uri(
      scheme: "geo",
      path: "${wgsLat.toStringAsFixed(6)},${wgsLon.toStringAsFixed(6)}",
      queryParameters: {"q": "清真寺"},
    );
  }

  static Future<bool> _safeCanLaunch(Uri uri) async {
    try {
      return await canLaunchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _launch(BuildContext context, Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("未能打开目标地图应用，请尝试其他选项。")),
        );
      }
      return ok;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("未能打开目标地图应用，请尝试其他选项。")),
        );
      }
      return false;
    }
  }

  /// Displays installed map apps (AMap, Baidu, Tencent) plus system/web fallbacks.
  static Future<void> openMosque(
    BuildContext context,
    NearbyMosque mosque,
  ) async {
    final isIOS = Platform.isIOS;
    final candidates = <({String label, String subtitle, IconData icon, Color color, Uri uri})>[];

    final amapUri = buildAmapUri(mosque, isIOS: isIOS);
    if (await _safeCanLaunch(amapUri)) {
      candidates.add((
        label: "高德地图",
        subtitle: "精准 GCJ-02 坐标",
        icon: Icons.navigation_rounded,
        color: const Color(0xFF2563EB),
        uri: amapUri,
      ));
    }

    final baiduUri = buildBaiduMapUri(mosque);
    if (await _safeCanLaunch(baiduUri)) {
      candidates.add((
        label: "百度地图",
        subtitle: "已转换为 BD-09 坐标",
        icon: Icons.map_rounded,
        color: const Color(0xFF3B82F6),
        uri: baiduUri,
      ));
    }

    final tencentUri = buildTencentMapUri(mosque);
    if (await _safeCanLaunch(tencentUri)) {
      candidates.add((
        label: "腾讯地图",
        subtitle: "精准 GCJ-02 坐标",
        icon: Icons.location_on_rounded,
        color: const Color(0xFF0EA5E9),
        uri: tencentUri,
      ));
    }

    final systemUri = buildSystemGeoUri(mosque, isIOS: isIOS);
    candidates.add((
      label: isIOS ? "Apple 地图" : "系统默认地图",
      subtitle: "使用系统定位导航",
      icon: Icons.explore_rounded,
      color: const Color(0xFF10B981),
      uri: systemUri,
    ));

    final webUri = buildAmapWebFallbackUri(mosque);
    candidates.add((
      label: "高德网页版",
      subtitle: "无需安装客户端",
      icon: Icons.public_rounded,
      color: const Color(0xFF64748B),
      uri: webUri,
    ));

    if (!context.mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF181C1B) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF111827);
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Gap(14),
                Text(
                  "打开地图导航",
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const Gap(4),
                Text(
                  mosque.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: "NotoSans",
                    fontSize: 13,
                    color: textSecondary,
                  ),
                ),
                const Gap(12),
                ...candidates.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _launch(context, item.uri);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: item.color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                item.icon,
                                size: 20,
                                color: item.color,
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.label,
                                    style: TextStyle(
                                      fontFamily: "NotoSans",
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                  Text(
                                    item.subtitle,
                                    style: TextStyle(
                                      fontFamily: "NotoSans",
                                      fontSize: 12,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Directly opens device map app to search nearby mosques around `(wgsLat, wgsLon)`.
  static Future<void> openNearbyMosquesSearch(
    BuildContext context, {
    required double wgsLat,
    required double wgsLon,
  }) async {
    final isIOS = Platform.isIOS;
    final candidates = <Uri>[
      _buildAmapAroundSearchUri(wgsLat, wgsLon, isIOS: isIOS),
      _buildSystemNearbySearchUri(wgsLat, wgsLon, isIOS: isIOS),
      buildNearbySearchFallbackUri(wgsLat, wgsLon, isIOS: isIOS),
    ];
    for (final uri in candidates) {
      if (await _safeCanLaunch(uri)) {
        if (!context.mounted) return;
        final ok = await _launch(context, uri);
        if (ok) return;
      }
    }
    if (context.mounted) {
      await _launch(
        context,
        buildNearbySearchFallbackUri(wgsLat, wgsLon, isIOS: isIOS),
      );
    }
  }
}

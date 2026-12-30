import "dart:io";

import "package:al_furkan/src/screen/prayer_time/services/nearby_mosques_service.dart";
import "package:flutter/material.dart";
import "package:gap/gap.dart";
import "package:url_launcher/url_launcher.dart";

/// Builds and launches external map app URIs for a mosque or nearby search.
class MapAppLauncher {
  /// Encodes query parameters with `%20` (never `+`) so OEM/AMap scheme
  /// parsers display names and spaces faithfully.
  static String _encodeQuery(Map<String, String> params) {
    return params.entries
        .map(
          (e) =>
              "${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}",
        )
        .join("&");
  }

  /// Primary modern AMap route planning URI (`amapuri://route/plan/` on
  /// Android, `iosamap://path` on iOS).
  static Uri buildAmapRouteUri(NearbyMosque m, {required bool isIOS}) {
    if (isIOS) {
      final query = _encodeQuery({
        "sourceApplication": "ReadApp",
        "dlat": m.gcjLat.toStringAsFixed(6),
        "dlon": m.gcjLon.toStringAsFixed(6),
        "dname": m.name,
        "dev": "0",
        "t": "0",
      });
      return Uri.parse("iosamap://path?$query");
    }
    final query = _encodeQuery({
      "sourceApplication": "ReadApp",
      "dlat": m.gcjLat.toStringAsFixed(6),
      "dlon": m.gcjLon.toStringAsFixed(6),
      "dname": m.name,
      "dev": "0",
      "t": "0",
    });
    return Uri.parse("amapuri://route/plan/?$query");
  }

  /// Classic AMap route planning URI (`androidamap://route/plan/` on Android,
  /// `iosamap://path` on iOS).
  static Uri buildAmapUri(NearbyMosque m, {required bool isIOS}) {
    if (isIOS) {
      return buildAmapRouteUri(m, isIOS: true);
    }
    final query = _encodeQuery({
      "sourceApplication": "ReadApp",
      "dlat": m.gcjLat.toStringAsFixed(6),
      "dlon": m.gcjLon.toStringAsFixed(6),
      "dname": m.name,
      "dev": "0",
      "t": "0",
    });
    return Uri.parse("androidamap://route/plan/?$query");
  }

  /// Direct AMap turn-by-turn navigation fallback URI.
  static Uri buildAmapNaviUri(NearbyMosque m, {required bool isIOS}) {
    final scheme = isIOS ? "iosamap" : "androidamap";
    final query = _encodeQuery({
      "sourceApplication": "ReadApp",
      "poiname": m.name,
      "lat": m.gcjLat.toStringAsFixed(6),
      "lon": m.gcjLon.toStringAsFixed(6),
      "dev": "0",
      "style": "2",
    });
    return Uri.parse("$scheme://navi?$query");
  }

  static Uri buildBaiduMapUri(NearbyMosque m) {
    final bd = gcj02ToBd09(m.gcjLat, m.gcjLon);
    final query = _encodeQuery({
      "location": "${bd.lat.toStringAsFixed(6)},${bd.lon.toStringAsFixed(6)}",
      "title": m.name,
      "content": m.address.isNotEmpty ? m.address : m.name,
      "coord_type": "bd09ll",
      "src": "com.readapp.quran",
    });
    return Uri.parse("baidumap://map/marker?$query");
  }

  static Uri buildTencentMapUri(NearbyMosque m) {
    final markerValue =
        "coord:${m.gcjLat.toStringAsFixed(6)},${m.gcjLon.toStringAsFixed(6)};title:${m.name};addr:${m.address.isNotEmpty ? m.address : m.name}";
    final query = _encodeQuery({
      "marker": markerValue,
      "referer": "readapp",
    });
    return Uri.parse("qqmap://map/marker?$query");
  }

  static Uri buildSystemGeoUri(NearbyMosque m, {required bool isIOS}) {
    if (isIOS) {
      final query = _encodeQuery({
        "ll": "${m.wgsLat.toStringAsFixed(6)},${m.wgsLon.toStringAsFixed(6)}",
        "q": m.name,
      });
      return Uri.parse("https://maps.apple.com/?$query");
    }
    final coords =
        "${m.wgsLat.toStringAsFixed(6)},${m.wgsLon.toStringAsFixed(6)}";
    final q = Uri.encodeComponent("$coords(${m.name})");
    return Uri.parse("geo:$coords?q=$q");
  }

  static Uri buildAmapWebNavigationUri(NearbyMosque m) {
    final to =
        "${m.gcjLon.toStringAsFixed(6)},${m.gcjLat.toStringAsFixed(6)},${m.name}";
    final query = _encodeQuery({
      "to": to,
      "mode": "car",
      "coordinate": "gaode",
      "callnative": "1",
    });
    return Uri.parse("https://uri.amap.com/navigation?$query");
  }

  static Uri buildAmapWebFallbackUri(NearbyMosque m) {
    final query = _encodeQuery({
      "position":
          "${m.gcjLon.toStringAsFixed(6)},${m.gcjLat.toStringAsFixed(6)}",
      "name": m.name,
      "coordinate": "gaode",
      "callnative": "1",
    });
    return Uri.parse("https://uri.amap.com/marker?$query");
  }

  static Uri buildNearbySearchFallbackUri(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    final query = _encodeQuery({
      "keyword": "清真寺",
      "center": "${gcj.lon.toStringAsFixed(6)},${gcj.lat.toStringAsFixed(6)}",
      "callnative": "1",
    });
    return Uri.parse("https://uri.amap.com/search?$query");
  }

  static List<Uri> _buildAmapAroundSearchUris(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    if (isIOS) {
      final query = _encodeQuery({
        "sourceApplication": "ReadApp",
        "keywords": "清真寺",
        "lat": gcj.lat.toStringAsFixed(6),
        "lon": gcj.lon.toStringAsFixed(6),
        "dev": "0",
      });
      return [Uri.parse("iosamap://arroundpoi?$query")];
    }
    final modernQuery = _encodeQuery({
      "sourceApplication": "ReadApp",
      "keywords": "清真寺",
      "lat": gcj.lat.toStringAsFixed(6),
      "lon": gcj.lon.toStringAsFixed(6),
      "dev": "0",
    });
    return [
      Uri.parse("amapuri://poi?$modernQuery"),
      Uri.parse("androidamap://arroundpoi?$modernQuery"),
    ];
  }

  static Uri _buildSystemNearbySearchUri(
    double wgsLat,
    double wgsLon, {
    required bool isIOS,
  }) {
    if (isIOS) {
      final query = _encodeQuery({
        "ll": "${wgsLat.toStringAsFixed(6)},${wgsLon.toStringAsFixed(6)}",
        "q": "清真寺",
      });
      return Uri.parse("https://maps.apple.com/?$query");
    }
    final coords = "${wgsLat.toStringAsFixed(6)},${wgsLon.toStringAsFixed(6)}";
    return Uri.parse("geo:$coords?q=${Uri.encodeComponent('清真寺')}");
  }

  static Future<bool> _safeCanLaunch(Uri uri) async {
    try {
      return await canLaunchUrl(uri);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _launchFirstWorking(
    ScaffoldMessengerState? messenger,
    List<Uri> uris,
  ) async {
    for (final uri in uris) {
      try {
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (ok) return true;
      } catch (_) {
        // Continue to the next fallback URI in chain.
      }
    }
    messenger?.showSnackBar(
      const SnackBar(content: Text("未能打开目标地图应用，请尝试其他选项。")),
    );
    return false;
  }

  /// Displays installed map apps (AMap always included with multi-URI fallback
  /// chain, plus Baidu/Tencent if detected) and system/web fallbacks.
  static Future<void> openMosque(
    BuildContext context,
    NearbyMosque mosque,
  ) async {
    final isIOS = Platform.isIOS;
    final candidates = <({
      String label,
      String subtitle,
      IconData icon,
      Color color,
      List<Uri> uris,
    })>[
      // Always include AMap so OEM ROMs where `canLaunchUrl` under-reports
      // still launch directly via native scheme -> navi -> web fallback chain.
      (
        label: "高德地图",
        subtitle: "精准 GCJ-02 路线导航",
        icon: Icons.navigation_rounded,
        color: const Color(0xFF2563EB),
        uris: [
          buildAmapRouteUri(mosque, isIOS: isIOS),
          buildAmapUri(mosque, isIOS: isIOS),
          buildAmapNaviUri(mosque, isIOS: isIOS),
          buildAmapWebNavigationUri(mosque),
        ],
      ),
    ];

    final baiduUri = buildBaiduMapUri(mosque);
    if (await _safeCanLaunch(baiduUri)) {
      candidates.add((
        label: "百度地图",
        subtitle: "已转换为 BD-09 坐标",
        icon: Icons.map_rounded,
        color: const Color(0xFF3B82F6),
        uris: [baiduUri],
      ));
    }

    final tencentUri = buildTencentMapUri(mosque);
    if (await _safeCanLaunch(tencentUri)) {
      candidates.add((
        label: "腾讯地图",
        subtitle: "精准 GCJ-02 坐标",
        icon: Icons.location_on_rounded,
        color: const Color(0xFF0EA5E9),
        uris: [tencentUri],
      ));
    }

    candidates.add((
      label: isIOS ? "Apple 地图" : "系统默认地图",
      subtitle: "使用系统定位导航",
      icon: Icons.explore_rounded,
      color: const Color(0xFF10B981),
      uris: [buildSystemGeoUri(mosque, isIOS: isIOS)],
    ));

    candidates.add((
      label: "高德网页版",
      subtitle: "无需安装客户端",
      icon: Icons.public_rounded,
      color: const Color(0xFF64748B),
      uris: [
        buildAmapWebNavigationUri(mosque),
        buildAmapWebFallbackUri(mosque),
      ],
    ));

    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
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
                        _launchFirstWorking(messenger, item.uris);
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
    final messenger = ScaffoldMessenger.maybeOf(context);
    final candidates = <Uri>[
      ..._buildAmapAroundSearchUris(wgsLat, wgsLon, isIOS: isIOS),
      _buildSystemNearbySearchUri(wgsLat, wgsLon, isIOS: isIOS),
      buildNearbySearchFallbackUri(wgsLat, wgsLon, isIOS: isIOS),
    ];
    await _launchFirstWorking(messenger, candidates);
  }
}

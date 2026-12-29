import "dart:async";
import "dart:convert";
import "dart:math" as math;

import "package:flutter/services.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:http/http.dart" as http;

const double _kPi = math.pi;
const double _kAxis = 6378245.0;
const double _kEe = 0.00669342162296594323;
const double _kEarthRadiusMeters = 6371000.0;
const double _kXPi = _kPi * 3000.0 / 180.0;

/// Returns true when the coordinate falls outside mainland China's GCJ-02 box.
bool isOutOfChina(double lat, double lon) =>
    lon < 72.004 || lon > 137.8347 || lat < 0.8293 || lat > 55.8271;

double _transformLat(double x, double y) {
  double ret =
      -100.0 +
      2.0 * x +
      3.0 * y +
      0.2 * y * y +
      0.1 * x * y +
      0.2 * math.sqrt(x.abs());
  ret +=
      (20.0 * math.sin(6.0 * x * _kPi) + 20.0 * math.sin(2.0 * x * _kPi)) *
      2.0 /
      3.0;
  ret +=
      (20.0 * math.sin(y * _kPi) + 40.0 * math.sin(y / 3.0 * _kPi)) * 2.0 / 3.0;
  ret +=
      (160.0 * math.sin(y / 12.0 * _kPi) + 320.0 * math.sin(y * _kPi / 30.0)) *
      2.0 /
      3.0;
  return ret;
}

double _transformLon(double x, double y) {
  double ret =
      300.0 +
      x +
      2.0 * y +
      0.1 * x * x +
      0.1 * x * y +
      0.1 * math.sqrt(x.abs());
  ret +=
      (20.0 * math.sin(6.0 * x * _kPi) + 20.0 * math.sin(2.0 * x * _kPi)) *
      2.0 /
      3.0;
  ret +=
      (20.0 * math.sin(x * _kPi) + 40.0 * math.sin(x / 3.0 * _kPi)) * 2.0 / 3.0;
  ret +=
      (150.0 * math.sin(x / 12.0 * _kPi) + 300.0 * math.sin(x / 30.0 * _kPi)) *
      2.0 /
      3.0;
  return ret;
}

({double lat, double lon}) _gcjDelta(double lat, double lon) {
  double dLat = _transformLat(lon - 105.0, lat - 35.0);
  double dLon = _transformLon(lon - 105.0, lat - 35.0);
  final double radLat = lat / 180.0 * _kPi;
  double magic = math.sin(radLat);
  magic = 1 - _kEe * magic * magic;
  final double sqrtMagic = math.sqrt(magic);
  dLat = (dLat * 180.0) / ((_kAxis * (1 - _kEe)) / (magic * sqrtMagic) * _kPi);
  dLon = (dLon * 180.0) / (_kAxis / sqrtMagic * math.cos(radLat) * _kPi);
  return (lat: dLat, lon: dLon);
}

/// Converts WGS-84 GPS coordinates to GCJ-02 (AMap / Tencent coordinates).
({double lat, double lon}) wgs84ToGcj02(double lat, double lon) {
  if (isOutOfChina(lat, lon)) return (lat: lat, lon: lon);
  final delta = _gcjDelta(lat, lon);
  return (lat: lat + delta.lat, lon: lon + delta.lon);
}

/// Converts GCJ-02 coordinates back to WGS-84 via two-iteration fixed-point inversion.
({double lat, double lon}) gcj02ToWgs84(double lat, double lon) {
  if (isOutOfChina(lat, lon)) return (lat: lat, lon: lon);
  double wgsLat = lat;
  double wgsLon = lon;
  for (int i = 0; i < 2; i++) {
    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    wgsLat += lat - gcj.lat;
    wgsLon += lon - gcj.lon;
  }
  return (lat: wgsLat, lon: wgsLon);
}

/// Converts GCJ-02 coordinates to BD-09 (Baidu Maps coordinates).
({double lat, double lon}) gcj02ToBd09(double lat, double lon) {
  final double z = math.sqrt(lon * lon + lat * lat) + 0.00002 * math.sin(lat * _kXPi);
  final double theta = math.atan2(lat, lon) + 0.000003 * math.cos(lon * _kXPi);
  final double bdLon = z * math.cos(theta) + 0.0065;
  final double bdLat = z * math.sin(theta) + 0.006;
  return (lat: bdLat, lon: bdLon);
}

/// Great-circle distance between two coordinates in meters.
double haversineDistanceMeters(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  final double dLat = (lat2 - lat1) * _kPi / 180.0;
  final double dLon = (lon2 - lon1) * _kPi / 180.0;
  final double rLat1 = lat1 * _kPi / 180.0;
  final double rLat2 = lat2 * _kPi / 180.0;
  final double sinLat = math.sin(dLat / 2.0);
  final double sinLon = math.sin(dLon / 2.0);
  final double a =
      sinLat * sinLat + math.cos(rLat1) * math.cos(rLat2) * sinLon * sinLon;
  final double c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));
  return _kEarthRadiusMeters * c;
}

class NearbyMosque {
  final String id;
  final String name;
  final String address;
  final int distanceMeters;
  final double gcjLat;
  final double gcjLon;
  final double wgsLat;
  final double wgsLon;
  final String? tel;

  const NearbyMosque({
    required this.id,
    required this.name,
    required this.address,
    required this.distanceMeters,
    required this.gcjLat,
    required this.gcjLon,
    required this.wgsLat,
    required this.wgsLon,
    this.tel,
  });

  String formattedDistance({bool zh = true}) {
    if (distanceMeters < 1000) {
      return zh ? "$distanceMeters 米" : "${distanceMeters}m";
    }
    final km = (distanceMeters / 1000.0).toStringAsFixed(1);
    return zh ? "$km 公里" : "${km}km";
  }

  Map<String, dynamic> toJson() => {
    "id": id,
    "name": name,
    "address": address,
    "distanceMeters": distanceMeters,
    "gcjLat": gcjLat,
    "gcjLon": gcjLon,
    "wgsLat": wgsLat,
    "wgsLon": wgsLon,
    if (tel != null && tel!.isNotEmpty) "tel": tel,
  };

  factory NearbyMosque.fromJson(Map<String, dynamic> json) => NearbyMosque(
    id: json["id"]?.toString() ?? "",
    name: json["name"]?.toString() ?? "",
    address: json["address"]?.toString() ?? "",
    distanceMeters: (json["distanceMeters"] as num?)?.round() ?? 0,
    gcjLat: (json["gcjLat"] as num?)?.toDouble() ?? 0.0,
    gcjLon: (json["gcjLon"] as num?)?.toDouble() ?? 0.0,
    wgsLat: (json["wgsLat"] as num?)?.toDouble() ?? 0.0,
    wgsLon: (json["wgsLon"] as num?)?.toDouble() ?? 0.0,
    tel: json["tel"]?.toString(),
  );
}

class NearbyMosquesResult {
  final List<NearbyMosque> mosques;
  final bool fromCache;
  final DateTime? fetchedAt;
  final String? warningMessage;
  final bool missingApiKey;

  const NearbyMosquesResult({
    required this.mosques,
    required this.fromCache,
    this.fetchedAt,
    this.warningMessage,
    this.missingApiKey = false,
  });
}

class NearbyMosquesException implements Exception {
  final String message;
  final String? code;

  const NearbyMosquesException(this.message, {this.code});

  @override
  String toString() => message;
}

class _CachedMosquesEntry {
  final double lat;
  final double lon;
  final DateTime fetchedAt;
  final List<NearbyMosque> mosques;

  const _CachedMosquesEntry({
    required this.lat,
    required this.lon,
    required this.fetchedAt,
    required this.mosques,
  });
}

/// Fetches and caches the 5 closest mosques via the AMap v3 Around POI Web API.
class NearbyMosquesService {
  static const String _envAmapWebKey = String.fromEnvironment(
    "AMAP_WEB_KEY",
    defaultValue: "",
  );
  static const MethodChannel _configChannel = MethodChannel(
    "com.readapp.quran/config",
  );
  static const String kCacheKey = "nearby_mosques_cache_v1";
  static String? _cachedNativeKey;

  static const Duration cacheTtl = Duration(hours: 24);
  static const double freshCacheRadiusMeters = 500.0;
  static const double staleFallbackRadiusMeters = 10000.0;
  static const int maxResults = 5;
  static const int searchRadiusMeters = 20000;

  static Box _userBox([Box? override]) => override ?? Hive.box("user");

  /// Resolves the bundled AMap Web Service key from `--dart-define=AMAP_WEB_KEY`
  /// or Android native metadata (`android/key.properties` `aMap`).
  static Future<String> resolveApiKey({
    Future<String?> Function()? nativeKeyLoader,
  }) async {
    final envKey = _envAmapWebKey.trim();
    if (envKey.isNotEmpty) return envKey;

    if (nativeKeyLoader != null) {
      return (await nativeKeyLoader())?.trim() ?? "";
    }

    if (_cachedNativeKey != null) return _cachedNativeKey!;
    try {
      final key =
          (await _configChannel.invokeMethod<String>("getAmapWebKey"))?.trim() ??
          "";
      _cachedNativeKey = key;
      return key;
    } catch (_) {
      return "";
    }
  }

  static String _safeAmapString(dynamic value) {
    if (value == null) return "";
    if (value is String) return value.trim();
    if (value is List) return "";
    return value.toString().trim();
  }

  static String _friendlyAmapError(String? infoCode, String? info) {
    switch (infoCode) {
      case "10001":
        return "高德 Key 无效，请检查是否填写正确。";
      case "10003":
        return "高德 API 今日调用配额已用尽，请明日再试。";
      case "10004":
        return "请求过于频繁，请稍后再试。";
      case "10009":
        return "Key 类型不匹配，请在开放平台申请「Web服务」类型的 Key。";
      case "10010":
        return "当前 IP 无权访问该 Key，请检查白名单配置。";
      case "10012":
        return "该 Key 已被禁用或权限不足。";
      default:
        final suffix = (info != null && info.isNotEmpty) ? "（$info）" : "";
        return "高德地图检索失败$suffix";
    }
  }

  /// Parses an AMap `/v3/place/around` JSON response into at most 5 closest mosques.
  static List<NearbyMosque> parseAmapAroundResponse(
    String body, {
    required double userWgsLat,
    required double userWgsLon,
  }) {
    final dynamic decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const NearbyMosquesException("高德接口返回格式异常。");
    }

    final status = decoded["status"]?.toString();
    if (status != "1") {
      final infoCode = decoded["infocode"]?.toString();
      final info = decoded["info"]?.toString();
      throw NearbyMosquesException(
        _friendlyAmapError(infoCode, info),
        code: infoCode,
      );
    }

    final rawPois = decoded["pois"];
    if (rawPois is! List) return const [];

    final parsed = <NearbyMosque>[];
    for (final raw in rawPois) {
      if (raw is! Map) continue;
      final name = _safeAmapString(raw["name"]);
      final location = _safeAmapString(raw["location"]);
      if (name.isEmpty || location.isEmpty) continue;

      final parts = location.split(",");
      if (parts.length != 2) continue;
      final gcjLon = double.tryParse(parts[0].trim());
      final gcjLat = double.tryParse(parts[1].trim());
      if (gcjLat == null || gcjLon == null) continue;

      final wgs = gcj02ToWgs84(gcjLat, gcjLon);
      final rawDist = _safeAmapString(raw["distance"]);
      final distDouble = double.tryParse(rawDist);
      final int distanceMeters = distDouble != null && distDouble.isFinite
          ? distDouble.round()
          : haversineDistanceMeters(
              userWgsLat,
              userWgsLon,
              wgs.lat,
              wgs.lon,
            ).round();

      final city = _safeAmapString(raw["cityname"]);
      final adname = _safeAmapString(raw["adname"]);
      final rawAddr = _safeAmapString(raw["address"]);
      final address = rawAddr.isNotEmpty
          ? rawAddr
          : [city, adname].where((s) => s.isNotEmpty).join(" · ");
      final tel = _safeAmapString(raw["tel"]);

      parsed.add(
        NearbyMosque(
          id: _safeAmapString(raw["id"]).isNotEmpty
              ? _safeAmapString(raw["id"])
              : "$name@$gcjLat,$gcjLon",
          name: name,
          address: address,
          distanceMeters: math.max(0, distanceMeters),
          gcjLat: gcjLat,
          gcjLon: gcjLon,
          wgsLat: wgs.lat,
          wgsLon: wgs.lon,
          tel: tel.isEmpty ? null : tel,
        ),
      );
    }

    parsed.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    if (parsed.length > maxResults) {
      return parsed.sublist(0, maxResults);
    }
    return parsed;
  }

  static _CachedMosquesEntry? _readCache(Box? box) {
    try {
      final raw = _userBox(box).get(kCacheKey);
      if (raw is! String || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final lat = (decoded["lat"] as num?)?.toDouble();
      final lon = (decoded["lon"] as num?)?.toDouble();
      final fetchedAtMs = (decoded["fetchedAtMs"] as num?)?.toInt();
      final rawMosques = decoded["mosques"];
      if (lat == null ||
          lon == null ||
          fetchedAtMs == null ||
          rawMosques is! List) {
        return null;
      }
      final mosques = rawMosques
          .whereType<Map>()
          .map((m) => NearbyMosque.fromJson(Map<String, dynamic>.from(m)))
          .where((m) => m.name.isNotEmpty)
          .toList();
      return _CachedMosquesEntry(
        lat: lat,
        lon: lon,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(fetchedAtMs),
        mosques: mosques,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeCache({
    required double lat,
    required double lon,
    required DateTime fetchedAt,
    required List<NearbyMosque> mosques,
    Box? box,
  }) async {
    try {
      final payload = jsonEncode({
        "lat": lat,
        "lon": lon,
        "fetchedAtMs": fetchedAt.millisecondsSinceEpoch,
        "mosques": mosques.map((m) => m.toJson()).toList(),
      });
      await _userBox(box).put(kCacheKey, payload);
    } catch (_) {}
  }

  /// Fetches up to 5 nearest mosques, using local Hive cache when fresh and nearby.
  static Future<NearbyMosquesResult> fetchNearbyMosques({
    required double wgsLat,
    required double wgsLon,
    bool forceRefresh = false,
    String? apiKeyOverride,
    http.Client? client,
    Box? cacheBox,
    DateTime Function()? nowProvider,
  }) async {
    final now = (nowProvider ?? DateTime.now)();
    final cached = _readCache(cacheBox);

    if (!forceRefresh && cached != null) {
      final age = now.difference(cached.fetchedAt);
      final movedMeters = haversineDistanceMeters(
        cached.lat,
        cached.lon,
        wgsLat,
        wgsLon,
      );
      if (age < cacheTtl && movedMeters <= freshCacheRadiusMeters) {
        return NearbyMosquesResult(
          mosques: cached.mosques,
          fromCache: true,
          fetchedAt: cached.fetchedAt,
        );
      }
    }

    final apiKey = (apiKeyOverride ?? await resolveApiKey()).trim();
    if (apiKey.isEmpty) {
      if (cached != null &&
          haversineDistanceMeters(cached.lat, cached.lon, wgsLat, wgsLon) <=
              staleFallbackRadiusMeters) {
        return NearbyMosquesResult(
          mosques: cached.mosques,
          fromCache: true,
          fetchedAt: cached.fetchedAt,
          missingApiKey: true,
        );
      }
      return const NearbyMosquesResult(
        mosques: [],
        fromCache: false,
        missingApiKey: true,
      );
    }

    final gcj = wgs84ToGcj02(wgsLat, wgsLon);
    final uri = Uri.https("restapi.amap.com", "/v3/place/around", {
      "key": apiKey,
      "location":
          "${gcj.lon.toStringAsFixed(6)},${gcj.lat.toStringAsFixed(6)}",
      "keywords": "清真寺",
      "radius": "$searchRadiusMeters",
      "sortrule": "distance",
      "offset": "$maxResults",
      "page": "1",
      "extensions": "base",
    });

    final httpClient = client ?? http.Client();
    final bool ownsClient = client == null;

    try {
      final response = await httpClient
          .get(uri)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw NearbyMosquesException(
          "网络响应异常（HTTP ${response.statusCode}）。",
          code: "${response.statusCode}",
        );
      }
      final mosques = parseAmapAroundResponse(
        utf8.decode(response.bodyBytes),
        userWgsLat: wgsLat,
        userWgsLon: wgsLon,
      );
      await _writeCache(
        lat: wgsLat,
        lon: wgsLon,
        fetchedAt: now,
        mosques: mosques,
        box: cacheBox,
      );
      return NearbyMosquesResult(
        mosques: mosques,
        fromCache: false,
        fetchedAt: now,
      );
    } on TimeoutException {
      return _fallbackOrThrow(
        cached: cached,
        wgsLat: wgsLat,
        wgsLon: wgsLon,
        error: const NearbyMosquesException("请求超时，请检查网络连接。"),
      );
    } on NearbyMosquesException catch (e) {
      return _fallbackOrThrow(
        cached: cached,
        wgsLat: wgsLat,
        wgsLon: wgsLon,
        error: e,
      );
    } catch (e) {
      return _fallbackOrThrow(
        cached: cached,
        wgsLat: wgsLat,
        wgsLon: wgsLon,
        error: NearbyMosquesException("网络请求失败：$e"),
      );
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static NearbyMosquesResult _fallbackOrThrow({
    required _CachedMosquesEntry? cached,
    required double wgsLat,
    required double wgsLon,
    required NearbyMosquesException error,
  }) {
    if (cached != null &&
        haversineDistanceMeters(cached.lat, cached.lon, wgsLat, wgsLon) <=
            staleFallbackRadiusMeters) {
      return NearbyMosquesResult(
        mosques: cached.mosques,
        fromCache: true,
        fetchedAt: cached.fetchedAt,
        warningMessage: "实时更新失败，已展示上次缓存（${error.message}）",
      );
    }
    throw error;
  }
}

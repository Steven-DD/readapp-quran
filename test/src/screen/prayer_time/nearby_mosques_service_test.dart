import "dart:convert";
import "dart:io";

import "package:al_furkan/src/screen/prayer_time/services/map_app_launcher.dart";
import "package:al_furkan/src/screen/prayer_time/services/nearby_mosques_service.dart";
import "package:flutter_test/flutter_test.dart";
import "package:hive_ce/hive.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";

void main() {
  group("coordinate conversions", () {
    test("wgs84ToGcj02 and gcj02ToWgs84 round-trip within 1m in Xi'an", () {
      const wgsLat = 34.265;
      const wgsLon = 108.954;
      final gcj = wgs84ToGcj02(wgsLat, wgsLon);
      expect((gcj.lat - wgsLat).abs(), greaterThan(0.0005));
      expect((gcj.lon - wgsLon).abs(), greaterThan(0.001));

      final back = gcj02ToWgs84(gcj.lat, gcj.lon);
      final errMeters = haversineDistanceMeters(
        wgsLat,
        wgsLon,
        back.lat,
        back.lon,
      );
      expect(errMeters, lessThan(1.0));
    });

    test("passes through coordinates outside China unchanged", () {
      const makkahLat = 21.4225;
      const makkahLon = 39.8262;
      final gcj = wgs84ToGcj02(makkahLat, makkahLon);
      expect(gcj.lat, makkahLat);
      expect(gcj.lon, makkahLon);
      final wgs = gcj02ToWgs84(makkahLat, makkahLon);
      expect(wgs.lat, makkahLat);
      expect(wgs.lon, makkahLon);
    });

    test("gcj02ToBd09 applies expected Baidu offset", () {
      final bd = gcj02ToBd09(34.265, 108.954);
      expect(bd.lat, greaterThan(34.265));
      expect(bd.lon, greaterThan(108.954));
    });
  });

  group("NearbyMosquesService.parseAmapAroundResponse", () {
    test("handles empty array quirks, sorts by distance, and caps at 5", () {
      final sampleJson = jsonEncode({
        "status": "1",
        "pois": List.generate(7, (i) {
          return {
            "id": "poi_$i",
            "name": "清真寺 $i",
            "address": i.isEven ? [] : "西安市莲湖区化觉巷 $i 号",
            "cityname": "西安市",
            "adname": "莲湖区",
            "tel": i == 1 ? "029-12345678" : [],
            "distance": "${(7 - i) * 200}",
            "location": "108.94${i}000,34.26${i}000",
          };
        }),
      });

      final list = NearbyMosquesService.parseAmapAroundResponse(
        sampleJson,
        userWgsLat: 34.265,
        userWgsLon: 108.954,
      );

      expect(list.length, 5);
      expect(list.first.distanceMeters, 200);
      expect(list.first.name, "清真寺 6");
      expect(list.first.address, "西安市 · 莲湖区");
      expect(list.first.tel, isNull);
    });

    test("throws friendly diagnostic on invalid key infocode", () {
      final errJson = jsonEncode({
        "status": "0",
        "info": "USERKEY_PLAT_NOMATCH",
        "infocode": "10009",
      });
      expect(
        () => NearbyMosquesService.parseAmapAroundResponse(
          errJson,
          userWgsLat: 34.265,
          userWgsLon: 108.954,
        ),
        throwsA(
          isA<NearbyMosquesException>().having(
            (e) => e.message,
            "message",
            contains("Web服务"),
          ),
        ),
      );
    });
  });

  group("NearbyMosquesService caching", () {
    late Directory tempDir;
    late Box box;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp("nearby_mosques_test_");
      Hive.init(tempDir.path);
      box = await Hive.openBox("user_test");
    });

    tearDown(() async {
      await box.close();
      await tempDir.delete(recursive: true);
    });

    String makeOkBody(String mosqueName) => jsonEncode({
      "status": "1",
      "pois": [
        {
          "id": "m1",
          "name": mosqueName,
          "address": "化觉巷30号",
          "tel": [],
          "distance": "450",
          "location": "108.943000,34.265000",
        },
      ],
    });

    test("resolves bundled native key when dart-define is empty", () async {
      final key = await NearbyMosquesService.resolveApiKey(
        nativeKeyLoader: () async => "  bundled_amap_key  ",
      );
      expect(key, "bundled_amap_key");
    });

    test("returns missingApiKey when no key configured and no cache", () async {
      final res = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.265,
        wgsLon: 108.954,
        apiKeyOverride: "",
        cacheBox: box,
      );
      expect(res.missingApiKey, isTrue);
      expect(res.mosques, isEmpty);
    });

    test("caches fresh response within 500m and 24h and refreshes on move >500m", () async {
      int calls = 0;
      final client = MockClient((req) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(makeOkBody("西安大清真寺 $calls")),
          200,
          headers: {"content-type": "application/json; charset=utf-8"},
        );
      });

      final t0 = DateTime(2026, 12, 29, 10, 0);
      final first = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.2650,
        wgsLon: 108.9540,
        apiKeyOverride: "test_key_123",
        client: client,
        cacheBox: box,
        nowProvider: () => t0,
      );
      expect(first.fromCache, isFalse);
      expect(first.mosques.first.name, "西安大清真寺 1");
      expect(calls, 1);

      // ~110m north, 2 hours later -> fresh cache hit (0 HTTP calls)
      final second = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.2660,
        wgsLon: 108.9540,
        apiKeyOverride: "test_key_123",
        client: client,
        cacheBox: box,
        nowProvider: () => t0.add(const Duration(hours: 2)),
      );
      expect(second.fromCache, isTrue);
      expect(second.mosques.first.name, "西安大清真寺 1");
      expect(calls, 1);

      // ~1.1km north -> cache bypassed (HTTP call #2)
      final third = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.2750,
        wgsLon: 108.9540,
        apiKeyOverride: "test_key_123",
        client: client,
        cacheBox: box,
        nowProvider: () => t0.add(const Duration(hours: 3)),
      );
      expect(third.fromCache, isFalse);
      expect(third.mosques.first.name, "西安大清真寺 2");
      expect(calls, 2);
    });

    test("falls back to stale cache on network error within 10km", () async {
      final okClient = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(makeOkBody("缓存清真寺")),
          200,
          headers: {"content-type": "application/json; charset=utf-8"},
        ),
      );
      final t0 = DateTime(2026, 12, 29, 10, 0);
      await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.2650,
        wgsLon: 108.9540,
        apiKeyOverride: "test_key_123",
        client: okClient,
        cacheBox: box,
        nowProvider: () => t0,
      );

      final failClient = MockClient((_) async => throw const SocketException("offline"));
      final fallback = await NearbyMosquesService.fetchNearbyMosques(
        wgsLat: 34.2650,
        wgsLon: 108.9540,
        forceRefresh: true,
        apiKeyOverride: "test_key_123",
        client: failClient,
        cacheBox: box,
        nowProvider: () => t0.add(const Duration(days: 2)),
      );
      expect(fallback.fromCache, isTrue);
      expect(fallback.mosques.first.name, "缓存清真寺");
      expect(fallback.warningMessage, isNotNull);
    });
  });

  group("MapAppLauncher URI builders", () {
    const mosque = NearbyMosque(
      id: "1",
      name: "西安大清真寺",
      address: "化觉巷30号",
      distanceMeters: 450,
      gcjLat: 34.265,
      gcjLon: 108.943,
      wgsLat: 34.266,
      wgsLon: 108.939,
    );

    test("builds valid external map app schemes with %20 encoding", () {
      const spaced = NearbyMosque(
        id: "2",
        name: "Grand Mosque Xi'an",
        address: "Huajue Lane 30",
        distanceMeters: 450,
        gcjLat: 34.265,
        gcjLon: 108.943,
        wgsLat: 34.266,
        wgsLon: 108.939,
      );

      final amapRoute = MapAppLauncher.buildAmapRouteUri(spaced, isIOS: false);
      expect(amapRoute.scheme, "amapuri");
      expect(amapRoute.toString(), contains("Grand%20Mosque"));
      expect(amapRoute.toString(), isNot(contains("Grand+Mosque")));

      final amapClassic = MapAppLauncher.buildAmapUri(spaced, isIOS: false);
      expect(amapClassic.scheme, "androidamap");
      expect(amapClassic.path, "/plan/");
      expect(amapClassic.toString(), contains("Grand%20Mosque"));

      final amapNavi = MapAppLauncher.buildAmapNaviUri(spaced, isIOS: false);
      expect(amapNavi.scheme, "androidamap");
      expect(amapNavi.host, "navi");

      final amapIos = MapAppLauncher.buildAmapUri(mosque, isIOS: true);
      expect(amapIos.scheme, "iosamap");

      final amapWebNav = MapAppLauncher.buildAmapWebNavigationUri(spaced);
      expect(amapWebNav.host, "uri.amap.com");
      expect(amapWebNav.path, "/navigation");

      expect(MapAppLauncher.buildBaiduMapUri(mosque).scheme, "baidumap");
      expect(MapAppLauncher.buildTencentMapUri(mosque).scheme, "qqmap");
      expect(
        MapAppLauncher.buildSystemGeoUri(mosque, isIOS: false).scheme,
        "geo",
      );
      expect(
        MapAppLauncher.buildSystemGeoUri(mosque, isIOS: true).host,
        "maps.apple.com",
      );
    });
  });
}

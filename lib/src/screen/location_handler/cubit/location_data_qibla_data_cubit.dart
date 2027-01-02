import "package:adhan_dart/adhan_dart.dart";
import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:al_furkan/src/screen/location_handler/model/location_data_qibla_data_state.dart";
import "package:al_furkan/src/screen/prayer_time/models/calculation_method_enum.dart";
import "package:al_furkan/src/screen/qibla/qibla_guidance.dart";
import "package:flutter/foundation.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:geolocator/geolocator.dart";
import "package:hive_ce_flutter/hive_flutter.dart";
import "package:shared_preferences/shared_preferences.dart";

class LocationQiblaPrayerDataCubit extends Cubit<LocationQiblaPrayerDataState> {
  @visibleForTesting
  final Future<LatLon?> Function()? locationFetcher;

  LocationQiblaPrayerDataCubit({
    required LocationQiblaPrayerDataState initState,
    @visibleForTesting this.locationFetcher,
  }) : super(initState);

  /// Acquires the device location with deduplication and a bounded timeout.
  /// Returns `true` if a new coordinate was obtained and emitted, `false` otherwise.
  Future<bool> getLocation({bool save = true}) async {
    if (state.isGettingLocation) return false;
    if (!isClosed) emit(state.copyWith(isGettingLocation: true));

    LatLon? resolved;
    try {
      if (locationFetcher != null) {
        resolved = await locationFetcher!();
      } else {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (!isClosed) emit(state.copyWith(isGettingLocation: false));
          return false;
        }
        var permission = await Geolocator.checkPermission();
        if (permission != LocationPermission.whileInUse &&
            permission != LocationPermission.always) {
          permission = await Geolocator.requestPermission();
        }
        if (permission != LocationPermission.whileInUse &&
            permission != LocationPermission.always) {
          if (!isClosed) emit(state.copyWith(isGettingLocation: false));
          return false;
        }

        Position? position;
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              timeLimit: Duration(seconds: 12),
            ),
          );
        } catch (_) {
          position = await Geolocator.getLastKnownPosition();
        }
        if (position != null) {
          resolved = LatLon(
            latitude: position.latitude,
            longitude: position.longitude,
          );
        }
      }

      if (resolved != null) {
        await saveLocationData(resolved, save: save);
        if (!isClosed) emit(state.copyWith(isGettingLocation: false));
        return true;
      }
      if (!isClosed) emit(state.copyWith(isGettingLocation: false));
      return false;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(isGettingLocation: false));
      return false;
    }
  }

  Future<void> alignWithDatabase() async {
    final saved = await getSavedState();
    if (!isClosed) emit(saved);
  }

  Future<void> saveLocationData(LatLon latLon, {bool save = true}) async {
    if (save) {
      final SharedPreferences sharedPreferences =
          await SharedPreferences.getInstance();
      await sharedPreferences.setString("user_location", latLon.toJson());
    }
    if (!isClosed) {
      emit(
        state.copyWith(
          latLon: latLon,
          kaabaAngle: calculateQiblaAngle(latLon.latitude, latLon.longitude),
        ),
      );
    }
  }

  Future<void> saveCalculationMethod(
    CalculationParameters calculationMethod, {
    bool save = true,
  }) async {
    if (save) {
      final SharedPreferences sharedPreferences =
          await SharedPreferences.getInstance();
      sharedPreferences.setString(
        "selected_calculation_method",
        calculationMethod.method.name,
      );
    }
    if (!isClosed) emit(state.copyWith(calculationMethod: calculationMethod));
  }

  Future<void> saveMadhab(Madhab madhab, {bool save = true}) async {
    if (save) {
      final SharedPreferences sharedPreferences =
          await SharedPreferences.getInstance();
      sharedPreferences.setString("selected_madhab", madhab.name);
    }
    if (!isClosed) emit(state.copyWith(madhab: madhab));
  }

  void changePrayerTimeDownloading(bool value) {
    if (!isClosed) emit(state.copyWith(isPrayerTimeDownloading: value));
  }

  static Future<LocationQiblaPrayerDataState> getSavedState() async {
    final SharedPreferences sharedPreferences =
        await SharedPreferences.getInstance();
    String? jsonLocation = sharedPreferences.getString("user_location");
    if (jsonLocation == null) {
      jsonLocation = Hive.box("user").get("user_location", defaultValue: null);
      if (jsonLocation != null) {
        await sharedPreferences.setString("user_location", jsonLocation);
      }
    }

    if (jsonLocation == null) {
      return const LocationQiblaPrayerDataState();
    }

    final latLong = LatLon.fromJson(jsonLocation);
    final calculationMethodJson = sharedPreferences.getString(
      "selected_calculation_method",
    );
    final calculationMethod = calculationMethodJson != null
        ? getCalculationParameters(
            CalculationMethodEnum.values.firstWhere(
              (element) => element.name == calculationMethodJson,
            ),
          )
        : getCalculationParameters(CalculationMethodEnum.muslimWorldLeague);

    final madhabJson = sharedPreferences.getString("selected_madhab");
    final madhab = madhabJson != null
        ? Madhab.values.firstWhere((element) => element.name == madhabJson)
        : Madhab.shafi;

    return LocationQiblaPrayerDataState(
      latLon: latLong,
      kaabaAngle: calculateQiblaAngle(latLong.latitude, latLong.longitude),
      calculationMethod: calculationMethod,
      madhab: madhab,
    );
  }
}

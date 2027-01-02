import "package:al_furkan/src/resources/translation/language_cubit.dart";
import "package:al_furkan/src/screen/location_handler/model/lat_lon.dart";
import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:geocoding/geocoding.dart";

final Map<String, String> _cachedLocationNames = <String, String>{};

Future<String?> locationName(BuildContext context, LatLon latLon) async {
  final cacheKey =
      "${latLon.latitude.toStringAsFixed(3)},${latLon.longitude.toStringAsFixed(3)}";
  final cached = _cachedLocationNames[cacheKey];
  if (cached != null && cached.isNotEmpty) {
    return cached;
  }

  try {
    final countryCode = context.read<LanguageCubit>().state.locale.countryCode;
    await setLocaleIdentifier(countryCode ?? "US");

    final placeMarks = await placemarkFromCoordinates(
      latLon.latitude,
      latLon.longitude,
    );
    if (placeMarks.isEmpty) return null;

    final placeMark = placeMarks.last;
    final resolved = [
      placeMark.subLocality,
      placeMark.locality,
      placeMark.subAdministrativeArea,
      placeMark.administrativeArea,
      placeMark.country,
    ].where((e) => e != null && e.trim().isNotEmpty).toSet().join(", ");

    if (resolved.isNotEmpty) {
      _cachedLocationNames[cacheKey] = resolved;
      return resolved;
    }
    return null;
  } catch (_) {
    return null;
  }
}

import 'package:dio/dio.dart' show Options;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';

/// The customer's Tripoli area (areas.id), sent as ?zone= on catalogue reads so the server shows
/// only the sellers near her (catalogue radius, Emad 2026-12-27; backend CatalogueRadius).
///
/// Where it comes from, best first: her default saved address's area (CityNotifier), else her
/// phone's position (asked for once on the first open after install or update), resolved by the
/// server's /areas/from-pin. No area = the whole catalogue, as before. Outside Tripoli the zone is
/// not sent at all (ApiClient only adds it while outsideTripoli is false).
class ZoneNotifier extends StateNotifier<int?> {
  ZoneNotifier() : super(ApiClient.zoneOff ? null : ApiClient.zone);

  static const _kZone = 'zone_area_id';
  static const _kName = 'zone_area_name';
  static const _kAsked = 'zone_location_asked';
  static const _kFromAddress = 'zone_from_address';

  bool _resolving = false;

  /// Read before runApp so the first catalogue requests (and the home cache key) already carry it.
  static Future<void> preload() async {
    final prefs = await SharedPreferences.getInstance();
    ApiClient.zone = prefs.getInt(_kZone);
    ApiClient.zoneOff = prefs.getBool(_kOpenAll) ?? false;
  }

  static const _kOpenAll = 'zone_open_all_business';

  /// «بزنس مع باهي»: a promoter, or someone who opened a promoter's link, sees every seller (kept on this phone).
  Future<void> setOpenToAll() async {
    if (ApiClient.zoneOff) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOpenAll, true);
    ApiClient.zoneOff = true;
    state = null; // home reloads with the whole catalogue
  }

  static Future<String?> savedName() async => (await SharedPreferences.getInstance()).getString(_kName);

  Future<void> _save(int? id, {String? name, bool fromAddress = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_kZone);
      await prefs.remove(_kName);
    } else {
      await prefs.setInt(_kZone, id);
      if (name != null) await prefs.setString(_kName, name);
    }
    await prefs.setBool(_kFromAddress, fromAddress && id != null);
    ApiClient.zone = id;
    final shown = ApiClient.zoneOff ? null : id;
    if (state != shown) state = shown;
  }

  /// Her default address's area (signed in). An address always wins over the phone's position.
  Future<void> setFromAddress(int? areaId, {String? name}) async {
    if (areaId == null) return;
    await _save(areaId, name: name, fromAddress: true);
  }

  /// The address that set the zone is gone (signed out / deleted): fall back to the phone.
  Future<void> clearAddressZone() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kFromAddress) ?? false) {
      await _save(null);
      await resolve();
    }
  }

  /// A position the app already has (onboarding's city detection): ask the server which area.
  Future<void> setFromPoint(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kFromAddress) ?? false) return;
    try {
      final res = await ApiClient.instance.dio.get('/areas/from-pin',
          queryParameters: {'lat': lat, 'lng': lng},
          options: Options(receiveTimeout: const Duration(seconds: 10)));
      final data = res.data is Map ? res.data['data'] : null;
      final area = data is Map ? data['area'] : null;
      if (area is Map && area['id'] is num) {
        await _save((area['id'] as num).toInt(), name: (area['name_ar'] ?? '').toString());
      }
    } catch (_) {/* no area: the whole catalogue, as before */}
  }

  /// On every start (inside Tripoli): keep an address's area; otherwise use the phone's position,
  /// asking for it once if the phone still can (askOnce: the first open after install or update).
  Future<void> resolve({bool askOnce = false}) async {
    if (_resolving || ApiClient.outsideTripoli) return;
    _resolving = true;
    try {
      // An address's area stays until the address changes; a phone-found one is checked again
      // each start (silently), so it follows her if she has moved.
      final prefs0 = await SharedPreferences.getInstance();
      if (ApiClient.zone != null && (prefs0.getBool(_kFromAddress) ?? false)) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && askOnce) {
        final prefs = await SharedPreferences.getInstance();
        if (!(prefs.getBool(_kAsked) ?? false)) {
          await prefs.setBool(_kAsked, true);
          perm = await Geolocator.requestPermission();
        }
      }
      if (perm != LocationPermission.always && perm != LocationPermission.whileInUse) return;
      Position? pos = await Geolocator.getLastKnownPosition();
      pos ??= await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium, timeLimit: const Duration(seconds: 10));
      await setFromPoint(pos.latitude, pos.longitude);
    } catch (_) {
      // Location off or slow: try again next start.
    } finally {
      _resolving = false;
    }
  }
}

final zoneProvider = StateNotifierProvider<ZoneNotifier, int?>((ref) => ZoneNotifier());

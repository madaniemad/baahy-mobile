import 'dart:async' show unawaited;
import 'package:dio/dio.dart' show Options;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/map/map_location_picker.dart' show sameDeliveryCity;
import '../api/api_client.dart';
import '../models/app_config.dart';
import 'address_provider.dart' show cityIsOutsideTripoli;
import 'app_config_provider.dart';

/// The customer's Tripoli area (areas.id), sent as ?zone= on catalogue reads so the server shows
/// only the sellers near her (catalogue radius, Emad 2026-12-27; backend CatalogueRadius).
///
/// Where it comes from, best first: her default saved address's area (CityNotifier), else her
/// phone's position (asked for once on the first open after install or update), resolved by the
/// server's /areas/from-pin. No area = the whole catalogue, as before. Outside Tripoli the zone is
/// not sent at all (ApiClient only adds it while outsideTripoli is false).
///
/// All of it waits on the server's switch (app-config `catalogue_radius`, 28 Dec 2026): while it is off
/// the app is exactly as before the area limit (no location question, no ?zone=, state stays null).
class ZoneNotifier extends StateNotifier<int?> {
  ZoneNotifier() : super(_shown(ApiClient.zone));

  /// The zone the lists follow: none while the switch is off or she sees every seller.
  /// Her delivery pin (29 Dec 2026) wins over an area: the state is then the pin cell (negative), so the lists reload
  /// when she moves the pin.
  /// Without a limit (switch off, or a «بزنس مع باهي» partner who sees every seller) it still tells inside from outside
  /// Tripoli (-1), so moving the pin across the city line reloads the lists: a partner's Stores list kept Tripoli's
  /// shops after her pin left Tripoli and their pages opened empty (Emad 29 Dec 2026, Saraya Optics).
  static int? _shown(int? id) => (!ApiClient.catalogueRadius || ApiClient.zoneOff)
      ? (ApiClient.outsideTripoli ? -1 : null)
      : (ApiClient.pinKey ?? id);

  /// DeliveryPinNotifier set a new pin (ApiClient.pin already holds it): the lists reload for it.
  void pinChanged() {
    final shown = _shown(ApiClient.zone);
    if (state != shown) state = shown;
  }

  static const _kRadius = 'zone_catalogue_radius'; // the switch as the last app-config read gave it

  static const _kZone = 'zone_area_id';
  static const _kName = 'zone_area_name';
  static const _kAsked = 'zone_location_asked';
  static const _kFromAddress = 'zone_from_address';
  // Where and when the phone's position was last looked up (/areas/from-pin answered).
  static const _kLastLat = 'zone_last_lat';
  static const _kLastLng = 'zone_last_lng';
  static const _kLastAt = 'zone_last_checked_at';
  static const _recheckEvery = Duration(hours: 24);
  static const _movedMetres = 1000.0;

  bool _resolving = false;
  bool _forceAgain = false;
  // The start-up look-up (splash, once her address has loaded) has run, and whether it could ask.
  bool _started = false;
  bool _askOnceAtStart = false;

  /// Read before runApp so the first catalogue requests (and the home cache key) already carry it.
  static Future<void> preload() async {
    final prefs = await SharedPreferences.getInstance();
    ApiClient.catalogueRadius = prefs.getBool(_kRadius) ?? false;
    ApiClient.zone = prefs.getInt(_kZone);
    var open = prefs.getBool(_kOpenAll) ?? false;
    final until = prefs.getInt(_kOpenUntil) ?? 0;
    if (open && until > 0 && DateTime.now().millisecondsSinceEpoch > until) {
      open = false; // the days a promoter's link gives are over (Business settings, 28 Dec 2026)
      await prefs.remove(_kOpenAll);
      await prefs.remove(_kOpenUntil);
    }
    ApiClient.zoneOff = open;
    // The city she chose on this phone, the same rule CityNotifier applies, so the splash's home
    // load and resolve() already know she is outside Tripoli on the first open.
    final city = prefs.getString('city')?.trim();
    if (city != null) ApiClient.outsideTripoli = cityIsOutsideTripoli(city);
  }

  /// The switch from an app-config read (cached or fresh). Turned on later: the lists reload for her area
  /// and, once the start-up look-up has run, her area is looked up now. Turned off: nothing is sent again.
  Future<void> setRadius(bool on) async {
    if (on == ApiClient.catalogueRadius) return;
    ApiClient.catalogueRadius = on;
    final shown = _shown(ApiClient.zone);
    if (state != shown) state = shown;
    await (await SharedPreferences.getInstance()).setBool(_kRadius, on);
    if (on && _started) unawaited(resolve(askOnce: _askOnceAtStart));
  }

  /// The start-up look-up (splash, after her address has loaded). Does nothing while the switch is off;
  /// [setRadius] repeats it when the switch turns on later.
  Future<void> start({required bool askOnce}) async {
    _started = true;
    _askOnceAtStart = askOnce;
    await resolve(askOnce: askOnce);
  }

  static const _kOpenAll = 'zone_open_all_business';
  static const _kOpenUntil = 'zone_open_all_until'; // ms since epoch; absent = no end

  /// «بزنس مع باهي»: a promoter, or a customer linked to one, sees every seller. The server decides who and for how
  /// long (Business settings → «Customers linked to a promoter», Emad 28 Dec 2026); until = when it ends, null = no end.
  Future<void> setOpenToAll({DateTime? until}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOpenAll, true);
    if (until == null) {
      await prefs.remove(_kOpenUntil);
    } else {
      await prefs.setInt(_kOpenUntil, until.millisecondsSinceEpoch);
    }
    if (ApiClient.zoneOff) return;
    ApiClient.zoneOff = true;
    state = _shown(ApiClient.zone); // home reloads with the whole catalogue (-1 outside Tripoli, so crossing the line reloads too)
  }

  /// Back to the area limit: the server says she is not (or no longer) a promoter's customer, or she signed out.
  Future<void> closeOpenToAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kOpenAll);
    await prefs.remove(_kOpenUntil);
    if (!ApiClient.zoneOff) return;
    ApiClient.zoneOff = false;
    state = _shown(ApiClient.zone); // lists reload for her area
    if (ApiClient.zone == null) unawaited(resolve());
  }

  /// A promoter's link on a phone that is not signed in: the server's answer says whether it opens every seller and for
  /// how many days (open_all / open_all_days; older servers send neither = open, no end).
  Future<void> openFromLink(Map d) async {
    if (d['open_all'] == false) return;
    final days = d['open_all_days'];
    await setOpenToAll(until: days is num && days > 0 ? DateTime.now().add(Duration(days: days.toInt())) : null);
  }

  /// Signed in: ask the server (on start, on sign-in, after linking). Only a promoter or her linked customer sees every
  /// seller; anyone else who once tapped a link goes back to her area, so what she sees is what she can order.
  Future<void> syncFromServer() async {
    try {
      if (!await ApiClient.instance.isLoggedIn) return;
      final res = await ApiClient.instance.dio.get('/business/catalogue-open');
      final d = res.data;
      if (d is! Map || d['success'] != true) return;
      if (d['open'] == true) {
        await setOpenToAll(until: DateTime.tryParse('${d['until'] ?? ''}'));
      } else {
        await closeOpenToAll();
      }
    } catch (_) {/* no answer (network, an older server): keep what this phone had */}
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
    final shown = _shown(id);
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
      await resolve(force: true);
    }
  }

  /// A position the app already has (onboarding's city detection): ask the server which area.
  Future<void> setFromPoint(double lat, double lng) async {
    if (!ApiClient.catalogueRadius || ApiClient.zoneOff || ApiClient.pin != null) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kFromAddress) ?? false) return;
    try {
      final res = await ApiClient.instance.dio.get('/areas/from-pin',
          queryParameters: {'lat': lat, 'lng': lng},
          options: Options(receiveTimeout: const Duration(seconds: 10)));
      // Her address's area may have arrived while we waited: an address always wins.
      if (prefs.getBool(_kFromAddress) ?? false) return;
      await prefs.setDouble(_kLastLat, lat);
      await prefs.setDouble(_kLastLng, lng);
      await prefs.setInt(_kLastAt, DateTime.now().millisecondsSinceEpoch);
      final data = res.data is Map ? res.data['data'] : null;
      final area = data is Map ? data['area'] : null;
      // Only a Tripoli area counts: the area limit is for Tripoli, and a pin the server places in
      // another city (city_ar) must not leave a Tripoli area behind.
      final cityAr = data is Map ? '${data['city_ar'] ?? ''}'.trim() : '';
      if (area is Map && area['id'] is num && sameDeliveryCity(cityAr, 'طرابلس')) {
        await _save((area['id'] as num).toInt(), name: (area['name_ar'] ?? '').toString());
      } else {
        // The server answered: no covered Tripoli area here (she moved away). A phone-found area goes.
        await _save(null);
      }
    } catch (_) {/* no answer: keep what we had and try again later */}
  }

  /// Ask the server again only once a day, or sooner when the phone is more than ~1 km from where
  /// it was last looked up: not on every start.
  static bool _due(SharedPreferences prefs, double lat, double lng) {
    final at = prefs.getInt(_kLastAt);
    final lastLat = prefs.getDouble(_kLastLat);
    final lastLng = prefs.getDouble(_kLastLng);
    if (at == null || lastLat == null || lastLng == null) return true;
    if (DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(at)) >= _recheckEvery) return true;
    return Geolocator.distanceBetween(lastLat, lastLng, lat, lng) > _movedMetres;
  }

  /// On start (inside Tripoli): keep an address's area; otherwise use the phone's position,
  /// asking for it once if the phone still can (askOnce: the first open after install or update).
  /// force: look it up now whatever the daily limit (her address's area has just gone).
  Future<void> resolve({bool askOnce = false, bool force = false}) async {
    if (!ApiClient.catalogueRadius || ApiClient.outsideTripoli || ApiClient.zoneOff) return;
    // Her delivery pin is exact: the phone's position is not needed (and never asked for) once she has one.
    if (ApiClient.pin != null) return;
    if (_resolving) {
      // A forced look-up (her address's area just went) must not be lost to one already running.
      if (force) _forceAgain = true;
      return;
    }
    _resolving = true;
    try {
      // An address's area stays until the address changes; a phone-found one is checked again
      // (silently) once a day or when she has moved, so it follows her.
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
      // A fresh position first (a last-known one can be hours old and in another area); the last known
      // one only when a fresh fix does not come quickly.
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium, timeLimit: const Duration(seconds: 6));
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return;
      if (!force && !_due(prefs0, pos.latitude, pos.longitude)) return;
      await setFromPoint(pos.latitude, pos.longitude);
    } catch (_) {
      // Location off or slow: try again next start.
    } finally {
      _resolving = false;
      if (_forceAgain) {
        _forceAgain = false;
        unawaited(resolve(force: true));
      }
    }
  }
}

final zoneProvider = StateNotifierProvider<ZoneNotifier, int?>((ref) {
  final n = ZoneNotifier();
  // Every app-config read (cached at start, then fresh, again on resume) carries the switch. One already
  // read before this provider existed counts too; the built-in defaults are no read (the saved switch stays).
  final cfg = ref.read(appConfigProvider);
  if (!identical(cfg, AppConfig.defaults)) unawaited(n.setRadius(cfg.catalogueRadius));
  ref.listen<AppConfig>(appConfigProvider, (_, next) => unawaited(n.setRadius(next.catalogueRadius)));
  return n;
});

import 'dart:async' show unawaited;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import 'auth_provider.dart';
import 'zone_provider.dart';
import 'delivery_pin_provider.dart';
import '../../features/map/map_location_picker.dart' show sameDeliveryCity;

// Holds the user's primary/default delivery address (null = no address saved yet)
final primaryAddressProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

// True when the active city is derived from a saved delivery address
final cityFromAddressProvider = StateProvider<bool>((ref) => false);

/// A chosen city that is not Tripoli. 'ليبيا' / 'كل ليبيا' = not chosen yet (2026-11-17).
bool cityIsOutsideTripoli(String city) {
  final c = city.trim();
  return c.isNotEmpty && c != 'ليبيا' && c != 'كل ليبيا' && !sameDeliveryCity(c, 'طرابلس');
}

class CityNotifier extends StateNotifier<String> {
  final Ref _ref;
  CityNotifier(this._ref) : super('ليبيا') {
    ready = _init();
    // Signed in: her default address decides city and area. Signed out: the address's area goes
    // and the phone's position takes over (catalogue radius, 2026-12-27).
    _ref.listen<int?>(authProvider.select((a) => a.user?.id), (prev, next) {
      if (prev == next) return;
      Future.microtask(() => next != null ? _load() : _signedOut());
      // «بزنس مع باهي»: whether she sees every seller is the server's answer for this account (28 Dec 2026).
      if (next != null) unawaited(_ref.read(zoneProvider.notifier).syncFromServer());
      // The server keeps her delivery pin too (deals and new-store messages offer only sellers she can order from).
      if (next != null) _ref.read(deliveryPinProvider.notifier).syncAfterSignIn();
    });
  }

  /// Completes once the first address load has finished (the splash waits on it before using the
  /// phone's position, so an address's area always comes first).
  late final Future<void> ready;

  /// Signed in, but her addresses could not be loaded: whether she has an area is unknown.
  bool get addressUnknown => _addressFailed;
  bool _addressFailed = false;
  Future<void>? _loading;

  /// Every city change tells the API client whether the customer is outside Tripoli, so the
  /// catalogue leaves out the Tripoli-only large items (2026-11-17). 'ليبيا' = not chosen yet.
  @override
  set state(String value) {
    final was = ApiClient.outsideTripoli;
    ApiClient.outsideTripoli = cityIsOutsideTripoli(value);
    super.state = value;
    // Into or out of Tripoli: the lists reload for the other catalogue (ZoneNotifier's state tells them, 29 Dec 2026).
    if (was != ApiClient.outsideTripoli) Future.microtask(() => _ref.read(zoneProvider.notifier).pinChanged());
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('city')?.trim();
    if (saved != null && saved.isNotEmpty && saved != 'كل ليبيا') {
      state = saved;
    }
    // On startup, try to pull city from saved delivery address.
    // This is a best-effort call — fails silently if not logged in.
    await _load();
    unawaited(_ref.read(zoneProvider.notifier).syncFromServer());
  }

  /// The start-up load and the sign-in load share one request when they overlap.
  Future<void> _load() => _loading ??= _refreshFromAddress().whenComplete(() => _loading = null);

  /// Signed out: nothing of her address is kept. Back to the city chosen on this phone, and the
  /// area from the phone's position.
  Future<void> _signedOut() async {
    _ref.read(primaryAddressProvider.notifier).state = null;
    _ref.read(cityFromAddressProvider.notifier).state = false;
    _addressFailed = false;
    final saved = (await SharedPreferences.getInstance()).getString('city')?.trim();
    if (saved != null && saved.isNotEmpty && saved != 'كل ليبيا') state = saved;
    await _ref.read(zoneProvider.notifier).clearAddressZone();
    // Whoever uses the phone next starts from the area limit, not her «بزنس مع باهي» view.
    await _ref.read(zoneProvider.notifier).closeOpenToAll();
  }

  Future<void> _refreshFromAddress() async {
    _addressFailed = false;
    try {
      // Guests have no saved addresses: skip the guaranteed 401.
      if (!await ApiClient.instance.isLoggedIn) return;
      final res = await ApiClient.instance.dio.get('/addresses');
      final list = res.data['data'] as List? ?? [];
      if (list.isEmpty) {
        _ref.read(primaryAddressProvider.notifier).state = null;
        _ref.read(cityFromAddressProvider.notifier).state = false;
        await _ref.read(zoneProvider.notifier).clearAddressZone();
        return;
      }
      final def = list.firstWhere(
        (a) => a['is_default'] == true,
        orElse: () => list.first,
      ) as Map<String, dynamic>;
      final city = (def['city'] as String?)?.trim();
      // Her delivery pin decides the city once she has one (29 Dec 2026): a saved address elsewhere does not move it.
      final hasPin = ApiClient.pin != null;
      if (city != null && city.isNotEmpty && !hasPin) {
        state = city;
        _ref.read(primaryAddressProvider.notifier).state = def;
        _ref.read(cityFromAddressProvider.notifier).state = true;
      }
      // Her delivery address decides which sellers she sees (catalogue radius, 2026-12-27).
      final areaId = def['area_id'];
      final area = def['area'];
      if (areaId is num) {
        await _ref.read(zoneProvider.notifier).setFromAddress(areaId.toInt(),
            name: area is Map ? area['name_ar']?.toString() : null);
      } else {
        await _ref.read(zoneProvider.notifier).clearAddressZone();
      }
    } catch (e, st) {
      // Not logged in (401) or unexpected network error — keep current city
      _addressFailed = true;
      Sentry.captureException(e, stackTrace: st);
    }
  }

  Future<void> setCity(String city) async {
    state = city;
    _ref.read(primaryAddressProvider.notifier).state = null;
    _ref.read(cityFromAddressProvider.notifier).state = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('city', city);
    // Back in Tripoli: find her area from the phone (no new permission prompt here).
    if (!ApiClient.outsideTripoli) _ref.read(zoneProvider.notifier).resolve();
  }

  /// Call this after the user adds, updates, or changes their default address
  Future<void> refresh() => _refreshFromAddress();
}

final cityProvider = StateNotifierProvider<CityNotifier, String>(
  (ref) => CityNotifier(ref),
);

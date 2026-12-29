import 'dart:async' show unawaited;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import 'address_provider.dart';
import 'zone_provider.dart';

/// Where the customer wants her orders delivered: an exact map PIN, required in every city
/// (Emad 29 Dec 2026: «It has to be by pin. It has to be a precise location, because some areas are
/// very big.» and «Even other cities must have exact pin location»).
///
/// One pin per phone. It decides:
/// - the catalogue: inside Tripoli the server shows only sellers within the radius of the pin
///   (catalogue lists carry ?pin=, CatalogueRadius on the server); outside Tripoli the fixed list of
///   chosen sellers (?outside_tripoli=1), as before;
/// - the city (the pin's city wins over a city picked from a list or a saved address's city);
/// - where a new delivery address starts on the map at checkout (so she does not set it twice).
/// The address an order is delivered to keeps its own pin, which is what the driver navigates to.
class DeliveryPin {
  final double lat;
  final double lng;
  /// «بن عاشور، شارع الجمهورية»: district and street from the map, shown in the home header.
  final String label;
  /// The delivery city the pin sits in (same rule as an address pin: Tripoli districts fold into طرابلس).
  final String city;
  const DeliveryPin({required this.lat, required this.lng, required this.label, required this.city});
}

class DeliveryPinNotifier extends StateNotifier<DeliveryPin?> {
  final Ref _ref;
  DeliveryPinNotifier(this._ref) : super(_loaded);

  static const _kLat = 'dpin_lat', _kLng = 'dpin_lng', _kLabel = 'dpin_label', _kCity = 'dpin_city';
  static DeliveryPin? _loaded;

  /// Read before runApp, with ZoneNotifier.preload, so the first catalogue requests already carry the pin.
  static Future<void> preload() async {
    final p = await SharedPreferences.getInstance();
    final lat = p.getDouble(_kLat), lng = p.getDouble(_kLng);
    if (lat == null || lng == null) return;
    _loaded = DeliveryPin(lat: lat, lng: lng, label: p.getString(_kLabel) ?? '', city: p.getString(_kCity) ?? '');
    ApiClient.setPin(lat, lng);
  }

  /// The pin she confirmed on the map. Returns whether the city changed with it (the page says so).
  Future<bool> set({required double lat, required double lng, required String label, required String city}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kLat, lat);
    await prefs.setDouble(_kLng, lng);
    await prefs.setString(_kLabel, label);
    await prefs.setString(_kCity, city);
    ApiClient.setPin(lat, lng);
    state = DeliveryPin(lat: lat, lng: lng, label: label, city: city);
    final cityNotifier = _ref.read(cityProvider.notifier);
    final changed = city.isNotEmpty && _ref.read(cityProvider) != city;
    if (city.isNotEmpty) await cityNotifier.setCity(city);
    // The lists reload for the new place (home, stores, categories watch the zone provider).
    _ref.read(zoneProvider.notifier).pinChanged();
    unawaited(_sendToServer(lat, lng));
    return changed;
  }

  /// Signed in: the server keeps her pin, so messages it sends (deals, new stores) offer only sellers she can order from.
  Future<void> _sendToServer(double lat, double lng) async {
    try {
      if (!await ApiClient.instance.isLoggedIn) return;
      await ApiClient.instance.dio.post('/user/delivery-pin', data: {'lat': lat, 'lng': lng});
    } catch (_) {/* an older server, or offline: the phone still has it */}
  }

  /// She picked another city from the list after setting a pin elsewhere: the pin no longer fits, set it again.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in [_kLat, _kLng, _kLabel, _kCity]) {
      await prefs.remove(k);
    }
    ApiClient.pin = null;
    ApiClient.pinKey = null;
    state = null;
    _ref.read(zoneProvider.notifier).pinChanged();
  }

  /// After sign-in: the server learns the pin this phone already has.
  void syncAfterSignIn() {
    final p = state;
    if (p != null) unawaited(_sendToServer(p.lat, p.lng));
  }
}

final deliveryPinProvider = StateNotifierProvider<DeliveryPinNotifier, DeliveryPin?>((ref) => DeliveryPinNotifier(ref));

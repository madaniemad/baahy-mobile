import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart' show Options;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../../core/api/api_client.dart';
import '../../core/utils/arabic_text.dart';
import '../../core/utils/l10n.dart';
import '../../shared/theme/app_theme.dart';

class MapPickResult {
  final String city;
  final String address;
  /// The حي / منطقة the pin sits in. Kept separate from [address] because the
  /// backend files it onto the address line itself (CityNormalizer) — a district
  /// must never travel as a city or the shipping-rate lookup misses.
  final String district;
  final double lat;
  final double lng;
  /// The area (server `areas`) the customer confirmed — drivers see it (2026-10-18).
  final int? areaId;
  final String? areaName;
  /// The street alone (address = street، district), for «بن عاشور، شارع الجمهورية» labels (29 Dec 2026).
  final String road;
  const MapPickResult({
    required this.city,
    required this.address,
    this.district = '',
    this.road = '',
    required this.lat,
    required this.lng,
    this.areaId,
    this.areaName,
  });
}

const _tripoli = LatLng(32.9, 13.18);

/// The map's own start point (above, shifted north by the sheet padding when saved): the server's
/// App\Support\PinGuard reads the same window. A saved address sitting on it was never placed.
bool _isStartPoint(LatLng p) =>
    (p.longitude - 13.18).abs() < 0.0002 && p.latitude >= 32.899 && p.latitude <= 32.97;

/// Height of the bottom sheet, excluding the device's bottom safe-area inset.
/// The map is padded by this much AND the pin is drawn at the centre of what is
/// left over, so the pin tip and the camera target are the same point. Both
/// derive from this one number — they cannot drift apart.
const _sheetHeight = 215.0;

/// The pin column's own height: circle 44 + stem 12 + ground shadow 5.
const _pinHeight = 61.0;

/// Zoom that shows individual buildings — anything looser and the customer
/// cannot tell which house the pin is on.
const _addressZoom = 17.0;

/// OSM names many Libyan districts only in Latin script, so `accept-language=ar`
/// still answers "Gargaresh" — which then lands in an otherwise-Arabic address
/// form. These are the greater-Tripoli districts the backend already recognises
/// (CityNormalizer::TRIPOLI_DISTRICTS), keyed lower-case.
const _districtAr = <String, String>{
  'gargaresh': 'قرقارش',   'gargarish': 'قرقارش',   'gorji': 'قرجي',
  'gurji': 'قرجي',         'janzour': 'جنزور',      'janzur': 'جنزور',
  'ain zara': 'عين زارة',  'ayn zarah': 'عين زارة', 'tajoura': 'تاجوراء',
  'tajourah': 'تاجوراء',   'tajura': 'تاجوراء',     'abu salim': 'أبو سليم',
  'abusalim': 'أبو سليم',  'andalus': 'حي الأندلس', 'hay alandalus': 'حي الأندلس',
  'al andalus': 'حي الأندلس',                       'ben ashour': 'بن عاشور',
  'bin ashur': 'بن عاشور', 'salah aldeen': 'صلاح الدين',
  'salah al din': 'صلاح الدين',                     'fashloum': 'فشلوم',
  'souq al jumaa': 'سوق الجمعة',                    'suq al jumla': 'سوق الجمعة',
  'suq al juma': 'سوق الجمعة',                      'souq al juma': 'سوق الجمعة',
  'souk al jumaa': 'سوق الجمعة',                    'suq al jumaa': 'سوق الجمعة',
  'suq al jum ah': 'سوق الجمعة',                    'suq al jum\'ah': 'سوق الجمعة',
  'sidi al masri': 'سيدي المصري',                   'ghout shaal': 'غوط الشعال',
  'dahra': 'الظهرة',       'zanata': 'زناتة',       'zanatah': 'زناتة',
  'furnaj': 'الفرناج',     'hadba': 'الهضبة',       'seraj': 'السراج',
  'noflieen': 'النوفليين', 'khallat al furjan': 'خلة الفرجان',
  'qasr bin ghashir': 'قصر بن غشير',                'airport road': 'طريق المطار',
};

/// The Arabic name for a district OSM answered in Latin, or the raw value when
/// we have no alias for it — never drop what the geocoder found.
String _arabicDistrict(String raw) {
  final k = raw.trim().toLowerCase();
  // Spellings vary in hyphens and apostrophes («Suq Al-Jumla», «Souq al-Juma'a»): compare without them too.
  final loose = k.replaceAll(RegExp(r"[-'’ʼ`]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return _districtAr[k] ?? _districtAr[loose] ?? _districtAr[loose.replaceAll(' ', '')] ?? raw.trim();
}

/// Greater-Tripoli districts. Mirrors CityNormalizer::TRIPOLI_DISTRICTS on the
/// backend: Tripoli is ONE city however far out the address is, and a district
/// must never travel as a city or the shipping-rate lookup misses.
const _tripoliDistricts = <String>{
  'جنزور', 'باب بن غشير',
  'عين زارة', 'عين زاره', 'سوق الجمعة', 'سوق الجمعه', 'السراج',
  'أبو سليم', 'ابو سليم', 'بن عاشور', 'طريق المطار', 'صلاح الدين',
  'حي الأندلس', 'حي الاندلس', 'الأندلس', 'الاندلس',
  'مشروع الهضبة', 'الهضبة', 'قرجي', 'قرقارش', 'الخلة',
  'غوط الشعال', 'النوفليين', 'سيدي المصري', 'الظهرة', 'زناتة', 'زناته',
  'الفرناج', 'خلة الفرجان', 'السبعة', 'عرادة', 'الدريبي',
  'الكريمية', 'السياحية', 'زاوية الدهماني', 'حي دمشق',
};

/// The city we actually price and deliver against.
String _resolveCity(String name) =>
    _tripoliDistricts.contains(name.trim()) ? 'طرابلس' : name.trim();

/// Whether two city names are the same delivery city: districts fold into Tripoli, Latin spellings
/// («Tripoli», «Janzour») into Arabic, hamza/taa marbuta/alef maqsura flattened (2026-11-16: the pin
/// must be in the address's city, and old addresses carry any of these spellings).
bool sameDeliveryCity(String a, String b) {
  String key(String x) {
    var c = x.trim();
    final lower = c.toLowerCase();
    if (lower.contains('tripoli')) return 'طرابلس';
    c = _districtAr[lower] ?? c;
    c = _resolveCity(c);
    return c.replaceAll(RegExp(r'[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  }
  return key(a) == key(b);
}

/// Whether an address in [city] needs a confirmed map location — our own drivers deliver there.
/// Same rule as the server's AreaResolver::pinRequired (a district counts as Tripoli; «Tripoli»
/// in any case), so checkout never sends an order the server would refuse for a missing pin.
bool deliveryPinRequired(String? city) {
  final c = _resolveCity(city ?? '');
  return c.contains('طرابلس') || c.toLowerCase().contains('tripoli');
}

/// Anchors for the nearest-point fallback. Districts are included deliberately:
/// Tripoli sprawls about 30km, so a single centroid loses its own outskirts to
/// whatever town happens to be nearer. Every one of these resolves to طرابلس.
const _tripoliAnchors = <String, LatLng>{
  'عين زارة':     LatLng(32.8075, 13.2331),
  'جنزور':        LatLng(32.9019, 13.0219),
  'السبعة':       LatLng(32.7719, 13.1889),
  'قرقارش':       LatLng(32.8636, 13.1064),
};

/// Every city we actually deliver to — `shipping_rates` where is_active = 1 as of
/// 2026-09-17 — with coordinates from OpenStreetMap. The app used to carry 25 of
/// these while the backend served 63, so العجيلات and 37 others were unknown here
/// and fell through to whichever centroid happened to be nearest. That drift is
/// exactly what CityNormalizer's docblock warns about.
const _libyanCityCoords = <String, LatLng>{
  // Added 2026-09-18. تاجوراء / السواني / قصر بن غشير were greater-Tripoli
  // districts until the owner made them cities of their own: Vanex charges 20
  // for them against 15 for Tripoli, and they now dispatch to Vanex rather
  // than to our own drivers.
  'تاجوراء':      LatLng(32.8859, 13.3549),
  'السواني':      LatLng(32.6600, 13.0500),
  'قصر بن غشير': LatLng(32.7897, 13.2718),
  'السبيعة':      LatLng(32.5167, 13.1667),
  // ورشفانة is an area, not a town — anchored on الزهراء, which is the Vanex
  // branch the row maps to. Searching the bare name returns a STREET of that
  // name in downtown Tripoli, which would have pulled Tripoli pins out here.
  'ورشفانة':      LatLng(32.6781, 12.8681),
  'مزدة':         LatLng(31.4556, 12.9797),
  'زلطن':         LatLng(32.9461, 11.8668),
  'الجفرة':       LatLng(29.1246, 15.9403),
  'ككلة':         LatLng(32.0629, 12.6953),
  'الشويرف':      LatLng(29.9925, 14.2656),
  'القطرون':      LatLng(24.8895, 14.5315),
  'أبو قرين':    LatLng(31.4404, 15.2558),
  'أجدابيا':     LatLng(30.7550, 20.2234),
  'أم الأرانب':  LatLng(26.1350, 14.7421),
  'أوباري':      LatLng(26.5909, 12.7696),
  'أوجلة':       LatLng(29.1403, 21.2975),
  'الأبرق':      LatLng(32.7865, 21.9978),
  'الأبيار':     LatLng(32.1896, 20.5945),
  'الأصابعة':    LatLng(32.0372, 12.8760),
  'البريقة':     LatLng(30.4073, 19.5788),
  'البيضاء':     LatLng(32.7610, 21.7577),
  'الجميل':      LatLng(32.8497, 12.0577),
  'الخمس':       LatLng(32.6522, 14.2680),
  'الرجبان':     LatLng(31.9411, 12.0908),
  'الرحيبات':    LatLng(32.8886, 13.1823),
  'الزاوية':     LatLng(32.7597, 12.7356),
  'الزنتان':     LatLng(31.9274, 12.2515),
  'العجيلات':    LatLng(32.7572, 12.3788),
  'العزيزية':    LatLng(32.5331, 13.0176),
  'القبة':       LatLng(30.5803, 18.4217),
  'القره بوللي': LatLng(32.7427, 13.7128),
  'القلعة':      LatLng(31.7550, 14.0166),
  'الكفرة':      LatLng(23.3324, 22.0840),
  'المرج':       LatLng(32.4853, 20.8327),
  'المطرد':      LatLng(32.7617, 12.6158),
  'براك':        LatLng(27.5516, 14.2721),
  'بن جواد':     LatLng(30.8044, 18.0779),
  'بنغازي':      LatLng(32.1200, 20.0812),
  'بني وليد':    LatLng(31.7600, 14.0173),
  'تازربو':      LatLng(25.6716, 21.0621),
  'تراغن':       LatLng(25.9371, 14.4309),
  'ترهونة':      LatLng(32.4346, 13.6351),
  'تقرة':        LatLng(32.5614, 20.6442),
  'تيجي':        LatLng(32.0127, 11.3469),
  'جادو':        LatLng(31.9528, 12.0273),
  'جالو':        LatLng(29.0331, 21.5482),
  'درنة':        LatLng(32.7594, 22.6383),
  'رأس لانوف':   LatLng(30.5869, 18.4178),
  'رقدالين':     LatLng(31.7422, 14.0251),
  'زليتن':       LatLng(32.4676, 14.5656),
  'زوارة':       LatLng(32.9328, 12.0806),
  'سبها':        LatLng(27.0365, 14.4290),
  'سرت':         LatLng(31.2060, 16.5836),
  'سمنو':        LatLng(27.2754, 14.8842),
  'سوسة':        LatLng(32.8978, 21.9651),
  'سوكنة':       LatLng(30.5857, 18.4152),
  'شحات':        LatLng(32.7866, 21.8546),
  'صبراتة':      LatLng(32.7885, 12.4913),
  'صرمان':       LatLng(32.7550, 12.5743),
  'طبرق':        LatLng(32.0774, 23.9600),
  'طرابلس':      LatLng(32.8967, 13.1778),
  'غات':         LatLng(26.0198, 10.4340),
  'غريان':       LatLng(32.1716, 13.0211),
  'قصر الأخيار': LatLng(32.6113, 14.0198),
  'كاباو':       LatLng(31.8463, 11.3406),
  'مرزق':        LatLng(25.9141, 13.9197),
  'مسلاتة':      LatLng(32.6167, 14.0000),
  'مصراتة':      LatLng(32.3746, 15.0906),
  'نالوت':       LatLng(30.6131, 10.6710),
  'هون':         LatLng(29.1246, 15.9403),
  'وادي الربيع': LatLng(32.7265, 13.3160),
  'ودان':        LatLng(29.1614, 16.1413),
  'يفرن':        LatLng(32.0633, 12.5271),
};

/// Delivered to, but OpenStreetMap has no entry we could resolve — matchable by
/// name, never by proximity.
const _cityNamesWithoutCoords = <String>{'جخرة'};


/// The same dark map look elsewhere (the order page's live driver map).
const kDarkMapStyle = _darkStyle;
const _darkStyle = '[{"elementType":"geometry","stylers":[{"color":"#212121"}]},'
    '{"elementType":"labels.icon","stylers":[{"visibility":"off"}]},'
    '{"elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},'
    '{"elementType":"labels.text.stroke","stylers":[{"color":"#212121"}]},'
    '{"featureType":"administrative.country","elementType":"labels.text.fill","stylers":[{"color":"#9e9e9e"}]},'
    '{"featureType":"administrative.locality","elementType":"labels.text.fill","stylers":[{"color":"#bdbdbd"}]},'
    '{"featureType":"poi","elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},'
    '{"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#181818"}]},'
    '{"featureType":"poi.park","elementType":"labels.text.fill","stylers":[{"color":"#616161"}]},'
    '{"featureType":"poi.park","elementType":"labels.text.stroke","stylers":[{"color":"#1b1b1b"}]},'
    '{"featureType":"road","elementType":"geometry.fill","stylers":[{"color":"#2c2c2c"}]},'
    '{"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#8a8a8a"}]},'
    '{"featureType":"road.arterial","elementType":"geometry","stylers":[{"color":"#373737"}]},'
    '{"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#3c3c3c"}]},'
    '{"featureType":"road.highway.controlled_access","elementType":"geometry","stylers":[{"color":"#4e4e4e"}]},'
    '{"featureType":"road.local","elementType":"labels.text.fill","stylers":[{"color":"#616161"}]},'
    '{"featureType":"transit","elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},'
    '{"featureType":"water","elementType":"geometry","stylers":[{"color":"#000000"}]},'
    '{"featureType":"water","elementType":"labels.text.fill","stylers":[{"color":"#3d3d3d"}]}]';

class MapLocationPicker extends StatefulWidget {
  final LatLng? initial;
  /// Delivery pin mode (Emad 29 Dec 2026, board customer-delivery-pin): a title row above the search,
  /// no «confirm the area» sheet (the pin is the answer), a note when the phone refuses location.
  final String? title;
  /// Bold line + line under it at the top of the bottom card (the one-time «أين نوصّل طلباتك؟» screen).
  final String? headline;
  final String? subline;
  /// One quiet line under «تأكيد الموقع» («تتغير المتاجر والمنتجات حسب الموقع الجديد.»).
  final String? footnote;
  /// false: no back button and the system back does nothing (a required pin).
  final bool closable;
  /// Ask to confirm the area after the pin (addresses). The delivery pin does not.
  final bool askArea;
  /// Where the map opens when there is no [initial] (the city she chose). The pin is not placed by this.
  final LatLng? centreOn;
  /// Opens at [initial] but moves to the phone's own location as soon as it is known; [initial] stays only when
  /// location is off or refused (the first delivery pin: she is setting where she is, not an old address, 29 Dec 2026).
  final bool preferGps;
  const MapLocationPicker({this.initial, this.title, this.headline, this.subline, this.footnote,
      this.closable = true, this.askArea = true, this.centreOn, this.preferGps = false, super.key});

  /// The centre of a delivery city by name (for [centreOn]); null when unknown.
  static LatLng? cityCentre(String city) {
    final c = _resolveCity(city);
    return _libyanCityCoords[c];
  }

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  GoogleMapController? _ctrl;

  LatLng _center   = _tripoli;
  // The customer put the pin somewhere: GPS, a search result, or by moving the map (2026-11-23: two
  // orders went out on the untouched start point, in the sea, and were measured 23.9 km for a 4 km trip).
  late bool _placed = widget.initial != null && !_isStartPoint(widget.initial!);
  bool   _locating = false;
  bool   _geocoding = false;
  String _city     = 'طرابلس';
  String _address  = '';
  String _district = '';
  String _road     = '';
  // The phone refused location (delivery pin mode shows how to go on without it).
  bool   _denied   = false;

  /// Map padding = the bottom card's height, which grows with the headline and the footnote blocks (fixed heights).
  double get _sheetH => _sheetHeight + (widget.headline != null ? _headH : 0) + (widget.footnote != null ? _footH : 0);
  static const _headH = 64.0;
  static const _footH = 30.0;

  // Where the GPS actually put us, and how sure it was. Kept apart from _center
  // (which the customer drags) so the accuracy ring stays on the real fix.
  LatLng? _gps;
  double  _gpsAccuracy = 0;
  bool    _hasPermission = false;

  // Search
  bool   _searching = false;
  final  _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _suggestions = [];
  bool   _loadingSuggestions = false;
  Timer? _debounce;
  int    _suggestSeq = 0;          // newest search wins; older Nominatim answers are dropped
  bool   _suggestFailed = false;   // last search errored (vs. answered with nothing)
  String _suggestQuery = '';       // the query the current suggestions answer

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _center = widget.initial!;
      _city   = '';
      _reverseGeocode(_center);
      if (widget.preferGps) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _goToMyLocation(showError: false);
        });
      }
    } else {
      if (widget.centreOn != null) _center = widget.centreOn!;
      // Auto-detect GPS on open; suppress error snackbar if silently denied
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToMyLocation(showError: false);
      });
    }
    _refreshPermissionFlag();
  }

  /// `myLocationEnabled` throws on Android if permission was never granted, so
  /// the blue dot only goes on once we know we are allowed to draw it.
  Future<void> _refreshPermissionFlag() async {
    final perm = await Geolocator.checkPermission();
    final ok = perm == LocationPermission.always || perm == LocationPermission.whileInUse;
    if (mounted && ok != _hasPermission) setState(() => _hasPermission = ok);
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ── Search / Places Autocomplete ──────────────────────────────────────────────

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      ++_suggestSeq; // an answer still in flight must not refill the cleared list
      setState(() { _suggestions = []; _loadingSuggestions = false; _suggestFailed = false; _suggestQuery = ''; });
      return;
    }
    setState(() => _loadingSuggestions = true);
    _debounce = Timer(const Duration(milliseconds: 400), () => _fetchSuggestions(q.trim()));
  }

  /// Closing the search (x) or picking a result: stop the pending debounce and
  /// drop whatever is still in flight.
  void _resetSearch() {
    _debounce?.cancel();
    ++_suggestSeq;
    _searchCtrl.clear();
    _suggestions = [];
    _loadingSuggestions = false;
    _suggestFailed = false;
    _suggestQuery = '';
  }

  Future<void> _fetchSuggestions(String q) async {
    final seq = ++_suggestSeq;
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
        '?q=${Uri.encodeComponent(q)}'
        // Libya only: "طرابلس" otherwise answers Tripoli, Lebanon too.
        '&format=json&limit=6&accept-language=ar&addressdetails=1&countrycodes=ly',
      );
      final res = await http
          .get(url, headers: {'User-Agent': 'baahy-app/1.0'})
          .timeout(const Duration(seconds: 8));
      // A slower answer to an older query must not overwrite a newer one.
      if (!mounted || seq != _suggestSeq) return;
      if (res.statusCode == 200) {
        final list = (jsonDecode(res.body) as List).whereType<Map<String, dynamic>>().toList();
        setState(() { _suggestions = list; _loadingSuggestions = false; _suggestFailed = false; _suggestQuery = q; });
      } else {
        setState(() { _suggestions = []; _loadingSuggestions = false; _suggestFailed = true; _suggestQuery = q; });
      }
    } catch (_) {
      if (mounted && seq == _suggestSeq) {
        setState(() { _suggestions = []; _loadingSuggestions = false; _suggestFailed = true; _suggestQuery = q; });
      }
    }
  }

  void _selectSuggestion(Map<String, dynamic> item) {
    final lat  = double.tryParse(item['lat'] as String? ?? '');
    final lng  = double.tryParse(item['lon'] as String? ?? '');
    final name = item['display_name'] as String? ?? '';
    FocusScope.of(context).unfocus();
    setState(() { _searching = false; _resetSearch(); });
    if (lat == null || lng == null) return;
    final ll = LatLng(lat, lng);
    _ctrl?.animateCamera(CameraUpdate.newLatLngZoom(ll, _addressZoom));
    // A search result is a neighbourhood's centre, not her door: she still moves the pin onto it.
    setState(() { _center = ll; _address = name.split(',').first; });
    _reverseGeocode(ll);
  }

  // ── GPS ───────────────────────────────────────────────────────────────────────

  Future<void> _goToMyLocation({bool showError = true}) async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() { _locating = false; _denied = true; });
        if (_city.isEmpty || !_placed) _reverseGeocode(_center);
        return;
      }
      // `high` is only ~10 m on iOS and settles for the first fix that clears it;
      // for a doorstep we want the best the device can do.
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 12),
      );
      // getCurrentPosition waits up to 12s; the user can leave well before it returns.
      if (!mounted) return;
      final ll = LatLng(pos.latitude, pos.longitude);
      _ctrl?.animateCamera(CameraUpdate.newLatLngZoom(ll, _addressZoom));
      setState(() {
        _center        = ll;
        _locating      = false;
        _gps           = ll;
        _gpsAccuracy   = pos.accuracy;
        _hasPermission = true;
        _placed        = true;
        _denied        = false;
      });
      _reverseGeocode(ll);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locating = false);
      if (showError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.s.locationFailed),
          backgroundColor: context.col.ink1,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    }
  }

  // ── Camera callbacks ──────────────────────────────────────────────────────────

  void _onCameraMove(CameraPosition pos) {
    setState(() => _center = pos.target);
  }

  void _onCameraIdle() {
    _reverseGeocode(_center);
  }

  // ── Reverse geocode via Nominatim ─────────────────────────────────────────────

  Future<void> _reverseGeocode(LatLng ll) async {
    setState(() => _geocoding = true);
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        // zoom=14 answered at district level, so the address line never changed
        // as the pin moved within a neighbourhood. 18 is building/street level.
        '?format=json&lat=${ll.latitude}&lon=${ll.longitude}'
        '&accept-language=ar&zoom=18&addressdetails=1',
      );
      final res = await http
          .get(url, headers: {'User-Agent': 'baahy-app/1.0'})
          .timeout(const Duration(seconds: 8));
      // Nominatim gets up to 8s, and the picker opens on a permission dialog —
      // exactly when people back out. Without this the setState below lands on
      // a disposed State.
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data    = jsonDecode(res.body) as Map<String, dynamic>;
        final addr    = data['address'] as Map<String, dynamic>? ?? {};
        final display = data['display_name'] as String? ?? '';
        // The district is what a driver in a Libyan city actually navigates by,
        // and the backend expects it on the address line — so keep it as its own
        // field instead of letting it dissolve into a display string.
        final district = _arabicDistrict(_pick(addr, const [
          'suburb', 'neighbourhood', 'quarter', 'city_district', 'residential',
        ]));
        final road  = _pick(addr, const ['road', 'pedestrian', 'footway']);
        // The city is already the bold line above; repeating it here only ate the
        // room the street name needed.
        final parts = [road, district].where((s) => s.isNotEmpty).toList();
        setState(() {
          _road      = road;
          _district  = district;
          _address   = parts.isNotEmpty ? parts.join('، ') : display.split(',').first;
          _city      = _matchCity(addr, display, ll);
          _geocoding = false;
        });
      } else {
        setState(() { _geocoding = false; _district = ''; _city = _nearestCity(ll); });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() { _geocoding = false; _district = ''; _city = _nearestCity(ll); });
    }
  }

  /// First non-empty value among [keys] in a Nominatim address object.
  static String _pick(Map<String, dynamic> addr, List<String> keys) {
    for (final k in keys) {
      final v = addr[k];
      if (v is String) {
        // OSM carries some Tripoli names in Tifinagh too («الطريق الساحلي، ⵜⴰⵔⵓⵜ…»): keep only what customers read.
        final c = v.replaceAll(RegExp(r'[\u2D30-\u2D7F]+'), ' ').replaceAll(RegExp(r'\s*[،,/]\s*(?=[،,/]|$)'), '')
            .replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'^[،,/\s]+|[،,/\s]+$'), '');
        if (c.isNotEmpty) return c;
      }
    }
    return '';
  }

  /// Arabic reaches us in several shapes — alef written أ/إ/آ, ة vs ه, ى vs ي,
  /// stray tatweel and diacritics. Compare on a flattened form so العجيلات
  /// matches العجيلات however either side spelled it.
  static String _norm(String s) => s
      .trim()
      .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ');

  String _matchCity(Map<String, dynamic> addr, String display, LatLng ll) {
    // Most specific first: a suburb tells us more than a region does — and a town or village more
    // than the city around it. A pin in Tajura reverse-geocodes as town تاجوراء inside city طرابلس;
    // with `city` checked first it priced and paid as Tripoli (order 113542357, 2026-11-16), while
    // Tajura is its own city (own fee, prepaid). A Tripoli town like حي الأندلس is no city in our
    // list, so it falls through to طرابلس as before.
    final candidates = [
      addr['suburb'], addr['neighbourhood'], addr['quarter'],
      addr['village'], addr['town'], addr['city'],
      addr['county'], addr['state_district'], addr['state'],
    ].whereType<String>().map(_norm).where((s) => s.isNotEmpty).toList();

    // A greater-Tripoli district beats everything: the geocoder naming the place
    // is far better evidence than how close a centroid happens to be. The pin
    // that exposed this sat in التوغار, which reverse-geocodes with no city at
    // all, so the old code fell to proximity and answered صرمان — a Vanex city
    // 60km west that would have shipped the parcel away.
    for (final raw in candidates) {
      for (final d in _tripoliDistricts) {
        if (raw == _norm(d)) return 'طرابلس';
      }
    }

    // EXACT, never substring. A pin in العجيلات returns state النقاط الخمس, and
    // "الخمس" is a literal substring of it — so `contains` answered الخمس, a city
    // on the far side of Tripoli. ترهونة contains هون the same way.
    for (final raw in candidates) {
      for (final name in _libyanCityCoords.keys) {
        if (raw == _norm(name)) return _resolveCity(name);
      }
      for (final name in _cityNamesWithoutCoords) {
        if (raw == _norm(name)) return name;
      }
    }
    return _nearestCity(ll);
  }

  String _nearestCity(LatLng ll) {
    double min = double.infinity;
    String best = 'طرابلس';
    // Anchors first so Tripoli competes with its own outskirts, not just its
    // centre — otherwise every edge of a 30km city belongs to someone else.
    for (final e in [..._tripoliAnchors.entries, ..._libyanCityCoords.entries]) {
      final dLat = ll.latitude  - e.value.latitude;
      final dLng = ll.longitude - e.value.longitude;
      final d    = dLat * dLat + dLng * dLng;
      if (d < min) { min = d; best = e.key; }
    }
    return _resolveCity(best);
  }

  // ── Confirm ───────────────────────────────────────────────────────────────────

  /// «هل هذا موقع التوصيل الصحيح؟» (Emad, 2026-10-18): the customer confirms the pin, and in a
  /// city with areas (Tripoli) the area too — suggested from the district the map gave, else the
  /// pin — so the driver sees where it is. «تعديل الموقع» goes back to the map.
  Future<void> _confirm() async {
    if (_city.isEmpty || _geocoding) return;
    if (!_placed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.tr(
          'حرّك الخريطة حتى يكون الدبوس على مكان التوصيل، أو اضغط «استخدم موقعي الحالي».',
          'Move the map so the pin sits on your delivery spot, or tap “Use my current location”.')),
        backgroundColor: context.col.ink1,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      return;
    }
    final lat = _center.latitude, lng = _center.longitude;
    if (!widget.askArea) {
      Navigator.of(context).pop(MapPickResult(
        city: _city, address: _address, district: _district, road: _road, lat: lat, lng: lng));
      return;
    }
    final picked = await showModalBottomSheet<_AreaChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ConfirmLocationSheet(city: _city, district: _district, address: _address, lat: lat, lng: lng),
    );
    if (picked == null || !mounted) return;
    Navigator.of(context).pop(MapPickResult(
      city: _city, address: _address, district: _district, road: _road, lat: lat, lng: lng,
      areaId: picked.id, areaName: picked.name,
    ));
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  /// The area the GPS is actually claiming, drawn on the fix rather than on the
  /// pin: once the customer drags, the ring is what tells them how far off the
  /// device's own guess was.
  Set<Circle> _accuracyRing() {
    final g = _gps;
    if (g == null) return const {};
    return {
      Circle(
        circleId: const CircleId('gps-accuracy'),
        center: g,
        // A 3 m ring is invisible and a 2 km one swallows the map; clamped, it
        // always reads as "you are somewhere in here", which is what GPS means.
        radius: _gpsAccuracy.clamp(20.0, 800.0),
        fillColor: AppColors.primary.withValues(alpha: 0.12),
        strokeColor: AppColors.primary.withValues(alpha: 0.55),
        strokeWidth: 2,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final top    = MediaQuery.of(context).padding.top;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // The sheet covers the bottom of the map, so the map is padded by exactly
    // that much: Google Maps then puts the camera TARGET at the centre of what
    // is left, and the pin is drawn with its tip on that same point. Before
    // this, the pin was nudged up by a bare padding while the target stayed at
    // the middle of the full screen — the confirmed coordinate sat ~300 m south
    // of the pin the customer was aiming.
    final mapPad  = _sheetH + bottom;
    // Scaffold hands the body `size.height - viewInsets.bottom` when the
    // keyboard is up, and the map is laid out in that same box.
    final bodyH   = MediaQuery.of(context).size.height
        - MediaQuery.of(context).viewInsets.bottom;
    final pinTipY = (bodyH - mapPad) / 2;

    return PopScope(
      // A required pin (the one-time screen) cannot be left with the system back.
      canPop: widget.closable,
      child: Scaffold(
      body: Stack(
        children: [
          // ── Google Map ─────────────────────────────────────────────────────
          // A drag or pinch by the customer counts as placing the pin; the camera moving by itself
          // (padding, GPS animation) does not.
          Listener(
            onPointerMove: (_) { if (!_placed) setState(() => _placed = true); },
            child: GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _center,
              zoom: widget.initial != null ? _addressZoom : (widget.centreOn != null ? 13 : 12),
            ),
            padding: EdgeInsets.only(bottom: mapPad),
            circles: _accuracyRing(),
            style: isDark ? _darkStyle : null,
            onMapCreated: (ctrl) => _ctrl = ctrl,
            onCameraMove: _onCameraMove,
            onCameraIdle: _onCameraIdle,
            myLocationEnabled: _hasPermission,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: true,
            compassEnabled: false,
            mapToolbarEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            ),
          ),

          // ── Center pin ────────────────────────────────────────────────────
          // `top` puts the column's BOTTOM — the ground shadow, i.e. the tip —
          // on pinTipY, which is the camera target. Keep _pinHeight equal to the
          // column's real height (44 + 12 + 5) or the two drift apart again.
          Positioned(
            top: pinTipY - _pinHeight,
            left: 0, right: 0,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A bare pin, not a pin inside a disc. Keep the box 44 high —
                  // _pinHeight is 44 + stem 12 + shadow 5, and the tip alignment
                  // is measured off that sum.
                  SizedBox(
                    width: 44, height: 44,
                    child: Icon(Icons.location_pin,
                        color: AppColors.primary, size: 44,
                        shadows: [BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 6, offset: const Offset(0, 2),
                        )]),
                  ),
                  CustomPaint(
                    size: const Size(2, 12),
                    painter: _PinStemPainter(),
                  ),
                  Container(
                    width: 10, height: 5,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
            ),
          ),

          // ── Top bar ───────────────────────────────────────────────────────
          Positioned(
            top: top + 12, left: 16, right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Delivery pin mode: «موقع التوصيل» with the back button, the search under it (board 1B).
                if (widget.title != null) ...[
                  Row(children: [
                    if (widget.closable || _searching)
                      _MapBtn(
                        icon: _searching ? Icons.close_rounded : Icons.arrow_back_rounded,
                        onTap: _backOrCloseSearch,
                      ),
                    const SizedBox(width: 10),
                    Expanded(child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2))],
                      ),
                      child: Text(widget.title!, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.col.ink0)),
                    )),
                  ]),
                  const SizedBox(height: 10),
                ],
                Row(children: [
                  if (widget.title == null && (widget.closable || _searching)) ...[
                  _MapBtn(
                    icon: _searching ? Icons.close_rounded : Icons.arrow_back_rounded,
                    onTap: _backOrCloseSearch,
                  ),
                  const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (!_searching) setState(() => _searching = true);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8, offset: const Offset(0, 2))],
                        ),
                        child: _searching
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 4),
                                child: Row(children: [
                                  const Icon(Icons.search_rounded,
                                      color: AppColors.primary, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _searchCtrl,
                                      autofocus: true,
                                      textDirection: context.isAr ? TextDirection.rtl : TextDirection.ltr,
                                      style: const TextStyle(fontSize: 13.5),
                                      decoration: InputDecoration(
                                        hintText: context.tr('ابحث عن موقع...', 'Search for a location...'),
                                        hintStyle: TextStyle(
                                            color: context.col.ink3,
                                            fontSize: 13.5),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                      ),
                                      onChanged: _onSearchChanged,
                                    ),
                                  ),
                                  if (_loadingSuggestions)
                                    const SizedBox(
                                      width: 16, height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 1.5,
                                          color: AppColors.primary),
                                    )
                                  else if (_searchCtrl.text.isNotEmpty)
                                    GestureDetector(
                                      onTap: () { _searchCtrl.clear(); _onSearchChanged(''); },
                                      behavior: HitTestBehavior.opaque,
                                      child: Padding(
                                        padding: const EdgeInsetsDirectional.only(start: 6),
                                        child: Icon(Icons.close_rounded,
                                            size: 18, color: context.col.ink3),
                                      ),
                                    ),
                                ]),
                              )
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 11),
                                child: Row(children: [
                                  Icon(Icons.search_rounded,
                                      color: context.col.ink3, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _geocoding ? context.tr('جاري تحديد الموقع…', 'Locating…') :
                                      (_address.isNotEmpty
                                          ? _address : context.tr('ابحث أو حرّك الخريطة', 'Search or move the map')),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: _address.isNotEmpty
                                            ? context.col.ink0 : context.col.ink3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ]),
                              ),
                      ),
                    ),
                  ),
                ]),

                // Searched and got nothing back (or the request failed): say so
                // rather than silently showing no dropdown.
                if (_searching && _suggestions.isEmpty && !_loadingSuggestions &&
                    _suggestQuery.isNotEmpty && _searchCtrl.text.trim().isNotEmpty)
                  Container(
                    margin: EdgeInsetsDirectional.only(top: 6, start: widget.title == null && widget.closable ? 54 : 0),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Row(children: [
                      Icon(_suggestFailed ? Icons.wifi_off_rounded : Icons.search_off_rounded,
                          color: context.col.ink3, size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _suggestFailed
                              ? context.tr('تعذر البحث، تحقق من اتصالك', "Couldn't search — check your connection")
                              : context.tr('لا توجد نتائج، جرّب اسماً آخر أو حرّك الخريطة',
                                  'No results — try another name or move the map'),
                          style: TextStyle(fontSize: 12.5, color: context.col.ink2),
                        ),
                      ),
                      if (_suggestFailed)
                        GestureDetector(
                          onTap: () => _onSearchChanged(_searchCtrl.text),
                          child: Text(context.s.retry,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700,
                                  color: AppColors.primary)),
                        ),
                    ]),
                  ),

                // Suggestions dropdown
                if (_searching && _suggestions.isNotEmpty)
                  Container(
                    margin: EdgeInsetsDirectional.only(top: 6, start: widget.title == null && widget.closable ? 54 : 0),
                    constraints: const BoxConstraints(maxHeight: 260),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _suggestions.length,
                      itemBuilder: (_, i) {
                        final s = _suggestions[i];
                        final parts = (s['display_name'] as String? ?? '').split(',');
                        final main = parts.first.trim();
                        final secondary = parts.length > 1
                            ? parts.skip(1).take(2).map((p) => p.trim()).join(context.tr('، ', ', '))
                            : null;
                        return InkWell(
                          onTap: () => _selectSuggestion(s),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            child: Row(children: [
                              Icon(Icons.location_on_outlined,
                                  color: context.col.ink3, size: 16),
                              const SizedBox(width: 10),
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(main,
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                  if (secondary != null && secondary.isNotEmpty)
                                    Text(secondary,
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: context.col.ink3),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                ],
                              )),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),

                // The phone refused location (board 1D): never a dead end, she drags the map herself.
                if (_denied && !widget.askArea && !_searching)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 10, offset: const Offset(0, 3))],
                    ),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: context.tr('تعذّر تحديد موقعك. حرّك الخريطة حتى يكون الدبوس على منزلك. ',
                          'We couldn\'t find your location. Move the map until the pin is on your home. ')),
                      WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic,
                        child: GestureDetector(
                          onTap: () async { await Geolocator.openAppSettings(); },
                          child: Text(context.tr('فعّل الموقع', 'Turn on location'),
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
                        )),
                    ]), style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink1)),
                  ),
              ],
            ),
          ),

          // ── Bottom panel ──────────────────────────────────────────────────
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottom + 16),
              decoration: BoxDecoration(
                color: context.col.surface,
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20)),
                boxShadow: const [BoxShadow(
                  color: Colors.black12,
                  blurRadius: 20, offset: Offset(0, -4))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Handle
                Container(
                  width: 36, height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: context.col.border,
                    borderRadius: BorderRadius.circular(99)),
                ),

                // The one-time screen's heading (board 2A). Fixed height: the map padding counts it (_headH).
                if (widget.headline != null)
                  SizedBox(
                    height: _headH,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.headline!, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.col.ink0)),
                      const SizedBox(height: 4),
                      if (widget.subline != null)
                        Text(widget.subline!, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: context.col.ink2)),
                    ]),
                  ),

                // Location info row
                Row(children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.location_pin,
                        color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _geocoding
                        ? const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ShimmerLine(width: 120, height: 14),
                              SizedBox(height: 6),
                              _ShimmerLine(width: 200, height: 11),
                            ])
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _city.isNotEmpty ? context.s.translateCity(_city) : context.tr('حرّك الخريطة لتحديد موقعك', 'Move the map to set your location'),
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: _city.isNotEmpty
                                        ? context.col.ink0 : context.col.ink3)),
                              if (_address.isNotEmpty)
                                Text(_address,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.col.ink2)),
                              // GPS in Libya is often tens of metres out indoors.
                              // Saying so is what makes a customer drag the pin
                              // instead of trusting a fix that is half a street off.
                              if (_gps != null && _gpsAccuracy > 0)
                                Text(
                                  _gpsAccuracy > 60
                                      ? context.tr('دقة ±${_gpsAccuracy.round()} م — حرّك الدبوس لضبط الموقع',
                                          'Accuracy ±${_gpsAccuracy.round()} m — move the pin to fine-tune')
                                      : context.tr('دقة ±${_gpsAccuracy.round()} م',
                                          'Accuracy ±${_gpsAccuracy.round()} m'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      color: _gpsAccuracy > 60
                                          ? AppColors.danger : context.col.ink3)),
                            ],
                          ),
                  ),
                ]),
                const SizedBox(height: 12),

                // "Select my location automatically" pill
                GestureDetector(
                  onTap: _locating ? null : _goToMyLocation,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF2C2C2C)
                          : const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_locating)
                          const SizedBox(
                            width: 16, height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary),
                          )
                        else
                          const Icon(Icons.my_location_rounded,
                              size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          _locating
                              ? context.tr('جارٍ تحديد موقعك...', 'Finding your location...')
                              : context.tr('استخدم موقعي الحالي', 'Use my current location'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _locating
                                ? context.col.ink3 : context.col.ink0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Confirm button
                GestureDetector(
                  onTap: _city.isNotEmpty && !_geocoding ? _confirm : null,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                      gradient: _city.isNotEmpty && !_geocoding
                          ? const LinearGradient(colors: [
                              Color(0xFF1AC5CD),
                              AppColors.primary,
                            ])
                          : null,
                      color: _city.isEmpty || _geocoding
                          ? context.col.border : null,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      context.tr('تأكيد الموقع', 'Confirm location'),
                      style: TextStyle(
                        color: _city.isNotEmpty && !_geocoding
                            ? Colors.white : context.col.ink3,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                // Board 3B: one quiet line under the button. Fixed height: counted in the map padding (_footH).
                if (widget.footnote != null)
                  SizedBox(
                    height: _footH,
                    child: Align(alignment: Alignment.bottomCenter, child: Text(widget.footnote!,
                        maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.5, color: context.col.ink3))),
                  ),
              ]),
            ),
          ),
        ],
      ),
    ),
    );
  }

  void _backOrCloseSearch() {
    if (_searching) {
      setState(() {
        _searching = false;
        _resetSearch();
      });
      FocusScope.of(context).unfocus();
    } else if (widget.closable) {
      Navigator.of(context).pop();
    }
  }
}

// ── Confirm the location and the area ─────────────────────────────────────────

class _AreaChoice {
  final int? id;
  final String? name;
  const _AreaChoice(this.id, this.name);
}

class _ConfirmLocationSheet extends StatefulWidget {
  final String city;
  final String district;
  final String address;
  final double lat;
  final double lng;
  const _ConfirmLocationSheet({required this.city, required this.district, required this.address, required this.lat, required this.lng});
  @override
  State<_ConfirmLocationSheet> createState() => _ConfirmLocationSheetState();
}

class _ConfirmLocationSheetState extends State<_ConfirmLocationSheet> {
  List<Map<String, dynamic>> _areas = const [];
  int? _areaId;
  bool _loading = true;
  // An area the customer picked that the pin is nowhere near (2026-11-23, Emad: the pin decides the
  // area; a different area means the pin is in the wrong place, so she moves the pin, not the label).
  String? _farFrom;
  static const _farKm = 5.0;

  /// km from the pin to an area's centre, or null when the server sent no centre (older backend).
  double? _kmTo(Map<String, dynamic> a) {
    final lat = (a['lat'] as num?)?.toDouble(), lng = (a['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return Geolocator.distanceBetween(widget.lat, widget.lng, lat, lng) / 1000;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Short waits: on a slow network the confirm button must not sit disabled for half a minute.
  static final _quick = Options(sendTimeout: const Duration(seconds: 6), receiveTimeout: const Duration(seconds: 6));
  static const _cap = Duration(seconds: 8);

  Future<void> _load() async {
    final dio = ApiClient.instance.dio;
    List<Map<String, dynamic>> list = const [];
    try {
      final res = await dio.get('/areas', queryParameters: {'city': widget.city}, options: _quick).timeout(_cap);
      final data = (res.data is Map ? res.data['data'] : null) as Map?;
      list = ((data?['areas'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      // No list → she just confirms the pin; the server reads the area from it.
    }
    if (!mounted) return;
    setState(() { _areas = list; _loading = false; });
    if (list.isEmpty) return;
    // The suggestion on its own: if it fails she still picks from the list.
    try {
      final r = await dio.get('/areas/resolve', queryParameters: {
        'lat': widget.lat, 'lng': widget.lng, 'city': widget.city,
        'text': [widget.district, widget.address].where((s) => s.isNotEmpty).join(' '),
      }, options: _quick).timeout(_cap);
      final a = (r.data is Map ? r.data['data'] : null) as Map?;
      final id = a?['id'] as int?;
      // Only an area of this list (this city), and never over one she already picked.
      if (mounted && _areaId == null && list.any((x) => x['id'] == id)) setState(() => _areaId = id);
    } catch (_) {}
  }

  String? get _areaName => _areas.where((a) => a['id'] == _areaId).map((a) => (a['name_ar'] ?? '').toString()).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final needsArea = _areas.isNotEmpty;
    final ready = !_loading && (!needsArea || _areaId != null);
    return Container(
      decoration: BoxDecoration(color: context.col.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(height: 14),
        Text(context.tr('هل هذا موقع التوصيل الصحيح؟', 'Is this the right delivery location?'),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.col.ink0)),
        const SizedBox(height: 6),
        Text(context.tr('يصل المندوب إلى النقطة التي حددتها على الخريطة.', 'Our driver comes to the point you set on the map.'),
            style: TextStyle(fontSize: 13.5, color: context.col.ink2)),
        if (_loading) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        if (!_loading && needsArea) ...[
          const SizedBox(height: 14),
          Text(context.tr('المنطقة', 'Area'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.col.ink1)),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final id = await showModalBottomSheet<int>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => _AreaListSheet(areas: _areas, current: _areaId),
              );
              if (id == null || !mounted) return;
              final a = _areas.firstWhere((x) => x['id'] == id, orElse: () => const {});
              final km = a.isEmpty ? null : _kmTo(a);
              if (km != null && km > _farKm) {
                setState(() => _farFrom = (a['name_ar'] ?? '').toString());
              } else {
                setState(() { _areaId = id; _farFrom = null; });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _areaId != null ? AppColors.primary : context.col.border, width: _areaId != null ? 1.5 : 1),
              ),
              child: Row(children: [
                Icon(Icons.place_outlined, size: 20, color: _areaId != null ? AppColors.primary : context.col.ink3),
                const SizedBox(width: 8),
                Expanded(child: Text(_areaName ?? context.tr('اختر منطقتك', 'Choose your area'),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _areaId != null ? context.col.ink0 : context.col.ink3))),
                Text(context.tr('تغيير', 'Change'), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ],
        if (_farFrom != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFEF3F2), borderRadius: BorderRadius.circular(12)),
            child: Text(
              context.tr('الدبوس على الخريطة ليس في $_farFrom. اضغط «تعديل الموقع» وضع الدبوس على مكان التوصيل، وستظهر المنطقة الصحيحة.',
                  'The pin on the map is not in $_farFrom. Tap “Adjust the location” and put the pin on your delivery spot; the right area will follow.'),
              style: const TextStyle(fontSize: 13.5, color: Color(0xFFB42318), height: 1.5),
            ),
          ),
        ],
        const SizedBox(height: 18),
        GestureDetector(
          onTap: ready ? () => Navigator.of(context).pop(_AreaChoice(_areaId, _areaName)) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 15),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: ready ? const LinearGradient(colors: [Color(0xFF1AC5CD), AppColors.primary]) : null,
              color: ready ? null : context.col.border,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(context.tr('نعم، هذا موقع التوصيل', 'Yes, deliver here'),
                style: TextStyle(color: ready ? Colors.white : context.col.ink3, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('تعديل الموقع', 'Adjust the location'), style: TextStyle(color: context.col.ink2)),
        ),
      ]),
    );
  }
}

class _AreaListSheet extends StatefulWidget {
  final List<Map<String, dynamic>> areas;
  final int? current;
  const _AreaListSheet({required this.areas, this.current});
  @override
  State<_AreaListSheet> createState() => _AreaListSheetState();
}

/// The areas, searchable — 40+ names is too many to scroll for one (2026-10-18).
class _AreaListSheetState extends State<_AreaListSheet> {
  String _q = '';
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    // The shared normaliser: also folds ؤ/ئ, tashkeel and Arabic/Persian digits.
    final shown = widget.areas.where((a) =>
        matchesArabic((a['name_ar'] ?? '').toString(), _q)
        || matchesArabic((a['name_en'] ?? '').toString(), _q)).toList();
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: context.col.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: context.tr('ابحث عن منطقتك', 'Search your area'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() { _ctrl.clear(); _q = ''; }),
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 10), children: [
              for (final a in shown)
                ListTile(
                  title: Text(context.tr((a['name_ar'] ?? '').toString(), (a['name_en'] ?? a['name_ar'] ?? '').toString())),
                  trailing: a['id'] == widget.current ? const Icon(Icons.check_rounded, color: AppColors.primary) : null,
                  onTap: () => Navigator.of(context).pop(a['id'] as int),
                ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(context.tr('لا توجد منطقة بهذا الاسم', 'No area with that name'),
                      textAlign: TextAlign.center, style: TextStyle(color: context.col.ink3)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

class _MapBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _MapBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF2C2C2C) : Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10, offset: const Offset(0, 2))],
          ),
          child: Icon(icon, color: context.col.ink0, size: 20),
        ),
      );
}

class _PinStemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(size.width / 2, 0), Offset(size.width / 2, size.height),
      Paint()..color = AppColors.primary..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}

class _ShimmerLine extends StatelessWidget {
  final double width;
  final double height;
  const _ShimmerLine({required this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
        width: width, height: height,
        decoration: BoxDecoration(
          color: context.col.border,
          borderRadius: BorderRadius.circular(4)),
      );
}

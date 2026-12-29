import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/api/api_client.dart';
import '../../core/providers/address_provider.dart';
import '../../core/providers/delivery_pin_provider.dart';
import '../../core/utils/l10n.dart';
import '../../shared/theme/app_theme.dart';
import '../map/map_location_picker.dart';

/// The delivery pin, required in every city (Emad 29 Dec 2026; board ~/baahy Marketing/admin-design/customer-delivery-pin).
/// Opening the map and saving her pin, shared by onboarding (1A–1D), the one-time screen for customers who have none
/// yet (2A) and the home header (3A–3C).

/// «بن عاشور، شارع الجمهورية»: district first, then street; whatever the map gave when one is missing.
String deliveryPinLabel(MapPickResult r) {
  // Arabic names first: a part the map only knows in Latin letters is left out when an Arabic one exists.
  final all = [r.district.trim(), r.road.trim()].where((s) => s.isNotEmpty).toList();
  final arabic = all.where((s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s)).toList();
  final parts = arabic.isNotEmpty ? arabic : (all.isNotEmpty && r.city.trim().isNotEmpty ? [r.city.trim()] : all);
  if (parts.isNotEmpty) return parts.join('، ');
  return r.address.trim().isNotEmpty ? r.address.trim() : r.city;
}

enum DeliveryPinMode { onboarding, change }

/// Opens the map in delivery-pin mode and saves what she confirms. Returns null if she backed out, else whether the
/// city changed with the pin (the onboarding page says «تغيّرت المدينة حسب موقع الدبوس.»).
Future<bool?> pickDeliveryPin(BuildContext context, WidgetRef ref,
    {required DeliveryPinMode mode, String? city}) async {
  final pin = ref.read(deliveryPinProvider);
  final String c = city ?? '${ref.read(cityProvider)}';
  final res = await Navigator.of(context, rootNavigator: true).push<MapPickResult>(MaterialPageRoute(
    builder: (_) => MapLocationPicker(
      initial: pin != null ? LatLng(pin.lat, pin.lng) : null,
      centreOn: MapLocationPicker.cityCentre(c),
      askArea: false,
      title: mode == DeliveryPinMode.change
          ? context.tr('تغيير موقع التوصيل', 'Change delivery location')
          : context.tr('موقع التوصيل', 'Delivery location'),
      footnote: mode == DeliveryPinMode.change
          ? context.tr('تتغير المتاجر والمنتجات حسب الموقع الجديد.', 'Stores and products follow the new location.')
          : null,
    ),
  ));
  if (res == null) return null;
  return ref.read(deliveryPinProvider.notifier).set(
      lat: res.lat, lng: res.lng, label: deliveryPinLabel(res), city: res.city);
}

/// Home header (3B–3C): change the pin, then say the catalogue follows it.
Future<void> changeDeliveryPinFromHome(BuildContext context, WidgetRef ref) async {
  final done = await pickDeliveryPin(context, ref, mode: DeliveryPinMode.change);
  if (done == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [
      const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(context.tr('تم تحديث المتاجر حسب موقعك', 'Stores updated for your location'))),
    ]),
    backgroundColor: context.col.ink0,
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 3),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ));
}

/// 2A: a customer with no pin yet (any city) sets it once, before home. No X, no skip. If one of her saved addresses
/// already has a map point, the map starts there, then moves to where the phone is as soon as location answers.
class DeliveryPinGateScreen extends ConsumerStatefulWidget {
  const DeliveryPinGateScreen({super.key});
  @override
  ConsumerState<DeliveryPinGateScreen> createState() => _DeliveryPinGateScreenState();
}

class _DeliveryPinGateScreenState extends ConsumerState<DeliveryPinGateScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<LatLng?> _savedPoint() async {
    try {
      if (!await ApiClient.instance.isLoggedIn) return null;
      final res = await ApiClient.instance.dio.get('/addresses').timeout(const Duration(seconds: 5));
      final list = (res.data['data'] as List? ?? []).whereType<Map>().toList();
      list.sort((a, b) => (b['is_default'] == true ? 1 : 0) - (a['is_default'] == true ? 1 : 0));
      for (final a in list) {
        final lat = double.tryParse('${a['latitude'] ?? ''}'), lng = double.tryParse('${a['longitude'] ?? ''}');
        if (lat != null && lng != null && lat > 1 && lng > 1) return LatLng(lat, lng);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _open() async {
    final saved = await _savedPoint();
    if (!mounted) return;
    final res = await Navigator.of(context, rootNavigator: true).push<MapPickResult>(MaterialPageRoute(
      builder: (_) => MapLocationPicker(
        initial: saved,
        preferGps: true,
        centreOn: MapLocationPicker.cityCentre(ref.read(cityProvider)),
        askArea: false,
        closable: false,
        headline: context.tr('أين نوصّل طلباتك؟', 'Where should we deliver?'),
        subline: context.tr('حدّد موقعك بدقة ليصلك طلبك إلى الباب.', 'Set your exact location so your order reaches your door.'),
      ),
    ));
    if (!mounted) return;
    if (res == null) { _open(); return; } // cannot be skipped
    await ref.read(deliveryPinProvider.notifier).set(
        lat: res.lat, lng: res.lng, label: deliveryPinLabel(res), city: res.city);
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(backgroundColor: context.col.surface, body: const SizedBox.shrink()),
      );
}

/// The old «change city» entries (account, settings) once she has a pin: change the pin instead, so the city never
/// drifts from it (the pin decides the city, 29 Dec 2026). Opens the map at once and closes itself after.
class DeliveryPinChangeScreen extends ConsumerStatefulWidget {
  const DeliveryPinChangeScreen({super.key});
  @override
  ConsumerState<DeliveryPinChangeScreen> createState() => _DeliveryPinChangeScreenState();
}

class _DeliveryPinChangeScreenState extends ConsumerState<DeliveryPinChangeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await changeDeliveryPinFromHome(context, ref);
      if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: context.col.surface, body: const SizedBox.shrink());
}

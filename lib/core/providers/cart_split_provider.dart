import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';

double _num(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? 0.0;
}

int? _int(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}');
}

/// One line of a delivery in the cart split plan.
typedef SplitLine = ({int productId, int? variationId, int quantity});

/// One delivery of a split cart (server POST /cart/deliveries, cart split phase 2, 2026-12-06).
class SplitDelivery {
  final int index;
  final List<String> storeNames;
  final List<SplitLine> items;
  final double subtotal;
  /// What this delivery's delivery costs.
  final double fee;
  /// What it would cost on its own: `normalFee > fee` = a reduced extra delivery.
  final double normalFee;
  /// Informative: the share of the cart's coupon this delivery's order will carry.
  final double couponDiscount;

  const SplitDelivery({
    required this.index,
    required this.storeNames,
    required this.items,
    required this.subtotal,
    required this.fee,
    required this.normalFee,
    required this.couponDiscount,
  });

  bool get reduced => normalFee > fee + 0.0001;
  int get itemCount => items.fold(0, (n, i) => n + i.quantity);

  factory SplitDelivery.fromJson(Map j, int fallbackIndex) {
    final names = <String>[
      for (final n in (j['store_names'] is List ? j['store_names'] as List : const []))
        if ('$n'.trim().isNotEmpty) '$n'.trim(),
    ];
    if (names.isEmpty && j['sellers'] is List) {
      for (final s in j['sellers'] as List) {
        if (s is Map && '${s['name'] ?? ''}'.trim().isNotEmpty) names.add('${s['name']}'.trim());
      }
    }
    return SplitDelivery(
      index: _int(j['index']) ?? fallbackIndex,
      storeNames: names,
      items: [
        for (final it in (j['items'] is List ? j['items'] as List : const []))
          if (it is Map && _int(it['product_id']) != null)
            (
              productId: _int(it['product_id'])!,
              variationId: _int(it['variation_id']),
              quantity: _int(it['quantity']) ?? 1,
            ),
      ],
      subtotal: _num(j['subtotal']),
      fee: _num(j['fee']),
      normalFee: _num(j['normal_fee'] ?? j['fee']),
      couponDiscount: _num(j['coupon_discount']),
    );
  }
}

/// The server's answer: how the cart is delivered. Only `status == "split"` with 2+ deliveries is
/// a split; anything else (`off` for everyone but staff while the switch is off, `single`,
/// `unavailable`, `no_location`, `empty`, or no answer) is today's single delivery.
class CartSplitPlan {
  final String status;
  /// Send back exactly these at checkout (`split_fees`), in this order.
  final List<num> splitFees;
  final List<SplitDelivery> deliveries;

  const CartSplitPlan({required this.status, required this.splitFees, required this.deliveries});

  static const none = CartSplitPlan(status: 'off', splitFees: [], deliveries: []);

  bool get isSplit =>
      status == 'split' && deliveries.length >= 2 && splitFees.length == deliveries.length;

  /// Delivery total shown and charged on a split cart: the sum of the deliveries' fees.
  double get feeTotal => deliveries.fold(0.0, (s, d) => s + d.fee);

  /// From /cart/deliveries or from a `422 cart_split_changed` answer (which may carry no
  /// `split_fees`: then the deliveries' fees are the fees to send).
  factory CartSplitPlan.fromJson(Map j) {
    final raw = j['deliveries'] is List ? j['deliveries'] as List : const [];
    final deliveries = <SplitDelivery>[
      for (var i = 0; i < raw.length; i++)
        if (raw[i] is Map) SplitDelivery.fromJson(raw[i] as Map, i + 1),
    ];
    final fees = j['split_fees'] is List
        ? [for (final f in j['split_fees'] as List) f is num ? f : _num(f)]
        : <num>[for (final d in deliveries) d.fee];
    return CartSplitPlan(
      status: (j['status'] ?? 'off').toString(),
      splitFees: fees,
      deliveries: deliveries,
    );
  }
}

/// What a checkout asks: the cart lines (`pid:vid:qty`, sorted, comma-joined so equal carts share
/// one request), the delivery pin, area, city and the typed coupon.
typedef CartSplitQuery = ({String lines, double? lat, double? lng, int? areaId, String city, String? coupon});

/// Builds the query; null when there is nothing to ask (no city chosen or an empty cart).
CartSplitQuery? cartSplitQuery({
  required Iterable<({int productId, int? variationId, int quantity})> items,
  required String city,
  double? lat,
  double? lng,
  int? areaId,
  String? coupon,
}) {
  if (city.isEmpty) return null;
  final lines = items.map((i) => '${i.productId}:${i.variationId ?? ''}:${i.quantity}').toList()..sort();
  if (lines.isEmpty) return null;
  return (
    lines: lines.join(','),
    lat: (lat == null || lat == 0) ? null : lat,
    lng: (lng == null || lng == 0) ? null : lng,
    areaId: areaId,
    city: city,
    coupon: (coupon == null || coupon.isEmpty) ? null : coupon,
  );
}

/// Cart split (phase 2): one checkout may become two (or more) deliveries when the stores are far
/// apart. The server decides (CartDeliveryPlanner) and quotes each delivery's fee. Any error or a
/// status other than "split" = no split: the checkout keeps today's single-delivery fee logic.
/// Asked again whenever the cart lines, address/pin/area or coupon change (new query).
final cartSplitProvider = FutureProvider.autoDispose.family<CartSplitPlan, CartSplitQuery>((ref, q) async {
  try {
    final res = await ApiClient.instance.dio.post('/cart/deliveries', data: {
      'items': [
        for (final l in q.lines.split(','))
          if (l.split(':') case [final p, final v, final qty])
            {
              'product_id': int.parse(p),
              if (v.isNotEmpty) 'variation_id': int.parse(v),
              'quantity': int.parse(qty),
            },
      ],
      if (q.lat != null) 'lat': q.lat,
      if (q.lng != null) 'lng': q.lng,
      if (q.areaId != null) 'area_id': q.areaId,
      'city': q.city,
      if (q.coupon != null) 'coupon_code': q.coupon,
    });
    final d = res.data;
    if (d is! Map) return CartSplitPlan.none;
    final plan = CartSplitPlan.fromJson(d);
    return plan.isSplit ? plan : CartSplitPlan(status: plan.status, splitFees: const [], deliveries: const []);
  } catch (_) {
    return CartSplitPlan.none;
  }
});

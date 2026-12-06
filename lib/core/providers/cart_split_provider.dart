import 'package:dio/dio.dart';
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
  /// Every delivery's fee came from the server (audit 2026-12-06: a failed distance lookup sends `fee: null`; read as 0
  /// it showed «توصيل بدون رسوم» and every press then got the same 422). An unknown fee is not a split.
  final bool feesKnown;

  const CartSplitPlan({required this.status, required this.splitFees, required this.deliveries, this.feesKnown = true});

  static const none = CartSplitPlan(status: 'off', splitFees: [], deliveries: []);

  bool get isSplit =>
      status == 'split' && feesKnown && deliveries.length >= 2 && splitFees.length == deliveries.length;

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
    final known = raw.every((d) => d is Map && d['fee'] != null) &&
        (j['split_fees'] is! List || (j['split_fees'] as List).every((f) => f != null));
    return CartSplitPlan(
      status: (j['status'] ?? 'off').toString(),
      splitFees: fees,
      deliveries: deliveries,
      feesKnown: known,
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
  final lines = cartLinesKey(items);
  if (lines.isEmpty) return null;
  return (
    lines: lines,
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
      'items': _itemsOf(q.lines),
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

/// The lines of a query (`pid:vid:qty`) as the server's `items` list.
List<Map<String, dynamic>> _itemsOf(String lines) => [
      for (final l in lines.split(','))
        if (l.split(':') case [final p, final v, final qty])
          {
            'product_id': int.parse(p),
            if (v.isNotEmpty) 'variation_id': int.parse(v),
            'quantity': int.parse(qty),
          },
    ];

/// The `pid:vid:qty` lines of a set of cart lines (sorted, comma-joined), as the queries use them.
String cartLinesKey(Iterable<({int productId, int? variationId, int quantity})> items) =>
    (items.map((i) => '${i.productId}:${i.variationId ?? ''}:${i.quantity}').toList()..sort()).join(',');

/// What the cart's coupon is worth on the items she selected (cart split, one delivery unselected).
typedef CouponQuoteQuery = ({String code, String lines, double subtotal});

class CouponQuote {
  /// False = the server refused the code for these items (under its minimum, no eligible item...).
  final bool applies;
  final double discount;
  final bool freeShipping;
  final bool blocksWallet;
  const CouponQuote({required this.applies, this.discount = 0, this.freeShipping = false, this.blocksWallet = false});
}

/// POST /coupons/apply for the selected items only, exactly as the cart prices its coupon. A server
/// refusal (400/404/422) = the coupon drops off this order; no answer = an error (the checkout then
/// shows the total as unknown and asks again before ordering), never a silent drop.
final subsetCouponProvider = FutureProvider.autoDispose.family<CouponQuote, CouponQuoteQuery>((ref, q) async {
  try {
    final res = await ApiClient.instance.dio.post('/coupons/apply', data: {
      'code': q.code,
      'order_total': q.subtotal,
      'items': _itemsOf(q.lines),
    });
    final d = res.data is Map ? res.data['data'] : null;
    final raw = d is Map ? (d['discount'] ?? d['discount_amount']) : null;
    return CouponQuote(
      applies: true,
      discount: raw is num ? raw.toDouble() : double.tryParse('${raw ?? ''}') ?? 0.0,
      freeShipping: d is Map && d['free_shipping'] == true,
      blocksWallet: d is Map && d['blocks_wallet'] == true,
    );
  } on DioException catch (e) {
    final code = e.response?.statusCode;
    if (code == 400 || code == 404 || code == 422) return const CouponQuote(applies: false);
    rethrow;
  }
});

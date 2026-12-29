import '../../../core/providers/delivery_pin_provider.dart';
import 'dart:convert';
import '../../cards/cards_screens.dart' show CardThumbOr;
import 'dart:math';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/optimized_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import 'payment_webview_screen.dart';
import '../../../core/models/shipping_rate.dart';
import '../../../core/providers/cart_provider.dart';
import '../../../core/providers/reorder_provider.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/providers/tier_provider.dart';
import '../../../core/providers/shipping_provider.dart';
import '../../../core/providers/cart_split_provider.dart';
import '../../../core/models/cart.dart';
import '../widgets/split_deliveries_card.dart';
import '../../../core/providers/welcome_coupon_provider.dart';
import '../../business/business_api.dart' show bizOfferProvider;
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/pending_checkout_service.dart';
import '../../../shared/widgets/pending_payment_watcher.dart';
import '../../../shared/widgets/account_restricted.dart';
import '../../../core/utils/delivery.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import '../../map/map_location_picker.dart';
import '../../../core/l10n/city_names.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/services/analytics_service.dart';
import '../../notifications/widgets/checkout_notifications_prompt.dart';

const _kLastPaymentKey = 'baahy_last_payment';

String? _paymentIconPath(String id) {
  switch (id) {
    case 'cash_on_delivery':
      return 'assets/images/payment/cod.png';
    case 'paypal':
      return 'assets/images/payment/paypal.png';
    case 'moamlat':
      return 'assets/images/payment/moamlat.png';
    case 'mobicash':
      return 'assets/images/payment/mobicash.png';
    case 'tadawul':
    case 'tadawel':
      return 'assets/images/payment/tadawul.png';
    case 'lypay':
      return 'assets/images/payment/lypay.png';
    case 'sadad':
      return 'assets/images/payment/sadad.png';
    default:
      return null;
  }
}

// Backend-uploaded icon URL for a method id (from app-config); null → use the bundled asset.
String? _payIconUrl(List methods, String id) {
  for (final m in methods) {
    if (m.id == id) return m.iconUrl as String?;
  }
  return null;
}

Color _accent(BuildContext context) => AppColors.adaptive(context);

// Normalizes Libyan phone numbers to display format (0XXXXXXXXX)
String _fmtPhone(String phone) {
  final p = phone.trim();
  if (p.isEmpty) return p;
  if (p.startsWith('+')) return p; // already international
  if (p.startsWith('00')) return '+${p.substring(2)}'; // 00218...
  if (p.startsWith('0')) return p; // already 09x...
  return '0$p'; // raw 9x... → 09x...
}

Color _cardFill(BuildContext context) => context.col.surface;

Color _softFill(BuildContext context) => context.col.surfaceSoft;

// Selected card/radio border
Color _selBorder(BuildContext context) => AppColors.adaptive(context);

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _notesCtrl = TextEditingController();
  final _walletAmountCtrl = TextEditingController();
  String _paymentMethod = '';
  Map<String, dynamic>? _selectedAddress;
  bool _loading = false;
  List<Map<String, dynamic>> _addresses = [];
  double _walletBalance = 0;

  /// The part of the balance an offer-blocked order may still use (topped-up money).
  double _walletSpendable = 0;
  /// First order (no delivered order yet): under this subtotal only the topped-up part of the
  /// wallet may be used — the welcome bonus waits (server GET /wallet). Null otherwise.
  double? _bonusMinFirstOrder;
  bool _useWallet = false;
  bool _walletLoading = false;
  bool _itemsExpanded = false;

  /// Idempotency-Key for POST /orders: one per checkout attempt, reused only when the previous
  /// attempt got no answer (timeout / dropped connection) and the order is unchanged, so a retry
  /// cannot create a second order. Dropped after any server answer.
  String? _idemKey;
  String? _idemSig;

  /// Saved-address city → the shipping_rates city the server prices it as (null = not served).
  /// Old saved addresses can carry a district ("جنزور") the server folds into طرابلس; asking
  /// /shipping/calculate keeps the app from calling those undeliverable.
  final Map<String, String?> _cityAlias = {};
  final Set<String> _cityResolving = {};

  /// Bumped per order attempt; a background payment check from an older attempt stops.
  int _watchToken = 0;
  bool _codClearScheduled = false;

  /// Set when the server refused this order / payment with `account_restricted`; the card at the
  /// top then shows the server's own message.
  AccountRestriction? _restriction;

  /// Cart split (phase 2): the plan a `422 cart_split_changed` sent back, for the query it answered.
  /// It replaces the /cart/deliveries answer for that same cart + address + coupon.
  CartSplitPlan? _splitOverride;
  CartSplitQuery? _splitOverrideFor;

  /// The placed checkout's product ids and item count: a split checkout's Purchase event covers
  /// every order's items, not only delivery 1's (and only what was ordered).
  List<String> _ckContentIds = const [];
  int _ckNumItems = 0;
  /// Item count of each order of a split checkout (delivery N → order part N), for the confirmed screen.
  List<int> _ckItemCounts = const [];
  /// The lines this checkout ordered when she unselected a delivery; null = the whole cart.
  /// After success only these leave the cart (every route, gateways resumed later included).
  List<({int productId, int? variationId, int quantity})>? _ckOrderedLines;

  /// Selection circles (cart split state 2): deliveries she unselected (SplitDelivery.index) in the
  /// full cart's plan [_offSig]. A new plan with other deliveries resets to all selected.
  final Set<int> _offDeliveries = {};
  String? _offSig;

  /// State 3: a `422 cart_split_changed` replaced the plan for [_changedFor]. While the screen still
  /// orders that same question: the amber banner, and the old fees struck out beside the new ones.
  CartSplitQuery? _changedFor;
  /// The amber banner, scrolled into view when it appears (audit 2026-12-06: she presses the bottom button, possibly
  /// scrolled down, and the banner at the top was the only answer).
  final _changedBannerKey = GlobalKey();
  Map<int, double> _changedCardFees = const {};
  double? _changedFeeRow;
  double? _changedTotal;

  @override
  void initState() {
    super.initState();
    _initCheckout();
    _loadWallet();
    // cod_blocked can change between visits (a failed doorstep); read it fresh.
    ref.read(authProvider.notifier).refreshProfile();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resumePendingCheckout();
      _startCheckoutSession();
      // Analytics: begin_checkout (Firebase + Meta) — once when the screen opens
      final rs = ref.read(reorderSessionProvider);
      final ckItems = rs?.items ?? ref.read(cartProvider).items;
      final ckTotal = rs?.subtotal ?? ref.read(cartProvider).subtotal;
      Analytics.instance
          .beginCheckout(total: ckTotal, itemCount: ckItems.length);
      // Auto-expand items in reorder mode so user sees what they're ordering
      if (ref.read(reorderSessionProvider) != null) {
        setState(() => _itemsExpanded = true);
      }
      _applyPendingAutoOffer();
      // Notifications off: centre pop-up, once per app session (Emad, 2026-11-08).
      maybeShowCheckoutNotificationsPrompt(context);
    });
  }

  /// The server applies the first-order offer even when the app sends no code, so a
  /// checkout reached without the cart having applied it showed a total HIGHER than
  /// what is actually charged — and, with the wallet block keyed off the same offer,
  /// no sign of why the wallet was unavailable. Apply it through the normal
  /// server-validated path so the discount shown is the discount charged, rather than
  /// recomputing it here where eligible-subtotal rules would be guessed at.
  Future<void> _applyPendingAutoOffer() async {
    if (ref.read(reorderSessionProvider) != null) return;
    if ((ref.read(cartProvider).couponCode ?? '').isNotEmpty) return;
    try {
      final offer = await ref.read(welcomeCouponProvider.future);
      if (!mounted || offer == null) return;
      if ((ref.read(cartProvider).couponCode ?? '').isNotEmpty) return;
      await ref.read(cartProvider.notifier).applyCoupon(offer.code);
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
    }
  }

  // Load address + saved payment together, then validate COD for the resolved address
  Future<void> _initCheckout() async {
    await Future.wait([_loadAddresses(), _loadSavedPayment()]);
    if (!mounted) return;
    // A remembered COD the address (or the customer's account) no longer allows is cleared, not
    // swapped for some gateway the customer never picked.
    if (_paymentMethod == 'cash_on_delivery' && !_codAllowedForAddress) {
      setState(() => _paymentMethod = '');
    }
    // A pre-filled method (reorder of an order paid with the wallet / 'cash' / a since-disabled gateway,
    // or a stale last-used choice) must be one the server will accept now; otherwise the order 422s or,
    // for 'wallet', silently pays from the wallet. Clear it so the customer chooses explicitly.
    final offeredIds = (ref.read(appConfigProvider).paymentMethods as List)
        .where((m) => m.enabled == true && m.id != 'wallet')
        .map((m) => m.id as String)
        .toSet();
    if (offeredIds.isNotEmpty && _paymentMethod.isNotEmpty && !offeredIds.contains(_paymentMethod)) {
      setState(() => _paymentMethod = '');
    }
  }

  void _updateReorderQty(String itemKey, int newQty) {
    final session = ref.read(reorderSessionProvider);
    if (session == null) return;
    final updated = session.items
        .map((i) => i.key == itemKey ? i.copyWith(quantity: newQty) : i)
        .toList();
    ref.read(reorderSessionProvider.notifier).state = ReorderSession(
      items: updated,
      address: session.address,
      paymentMethod: session.paymentMethod,
    );
  }

  /// The trash at qty 1 (Emad 17 Dec): drops the line; never the last one, so the order cannot go empty.
  void _removeReorderLine(String itemKey) {
    final session = ref.read(reorderSessionProvider);
    if (session == null || session.items.length <= 1) return;
    ref.read(reorderSessionProvider.notifier).state = ReorderSession(
      items: session.items.where((i) => i.key != itemKey).toList(),
      address: session.address,
      paymentMethod: session.paymentMethod,
    );
  }

  Future<void> _startCheckoutSession() async {
    try {
      final session = ref.read(reorderSessionProvider);
      final items = session?.items ?? ref.read(cartProvider).items;
      final subtotal = session?.subtotal ?? ref.read(cartProvider).subtotal;
      await ApiClient.instance.dio.post('/checkout/session/start', data: {
        'items': items
            .map((i) => {
                  'product_id': i.productId,
                  if (i.variationId != null) 'variation_id': i.variationId,
                  'quantity': i.quantity,
                })
            .toList(),
        'subtotal': subtotal,
      });
    } catch (_) {}
  }

  Future<void> _loadAddresses() async {
    try {
      final res = await ApiClient.instance.dio.get('/addresses');
      final list = (res.data['data'] as List?)
              ?.map((a) => Map<String, dynamic>.from(a))
              .toList() ??
          [];
      if (mounted) {
        final reorderAddr = ref.read(reorderSessionProvider)?.address;
        setState(() {
          _addresses = list;
          // Reorder pre-fills address from original order; otherwise use default
          if (reorderAddr != null && reorderAddr.isNotEmpty) {
            _selectedAddress = reorderAddr;
          } else {
            _selectedAddress = list.firstWhere((a) => a['is_default'] == true,
                orElse: () => list.isNotEmpty ? list.first : {});
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadWallet() async {
    setState(() => _walletLoading = true);
    try {
      final res = await ApiClient.instance.dio.get('/wallet');
      final d = res.data['data'];
      final balance = (d?['balance'] as num?)?.toDouble() ?? 0.0;
      // A first-order offer holds back reward credit only. Older servers do not send the
      // split, so fall back to the whole balance being spendable rather than to zero.
      final spendable =
          (d?['spendable_balance'] as num?)?.toDouble() ?? balance;
      if (mounted) {
        setState(() {
          _walletBalance = balance;
          _walletSpendable = spendable;
          _bonusMinFirstOrder = (d?['first_order_min_for_bonus'] as num?)?.toDouble();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _walletLoading = false);
  }

  Future<void> _loadSavedPayment() async {
    // Reorder pre-fills payment method from original order
    final reorderMethod = ref.read(reorderSessionProvider)?.paymentMethod;
    if (reorderMethod != null) {
      if (mounted) setState(() => _paymentMethod = reorderMethod);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kLastPaymentKey);
    if (saved != null && mounted) setState(() => _paymentMethod = saved);
  }

  void _setPaymentMethod(String method) {
    setState(() => _paymentMethod = method);
    SharedPreferences.getInstance()
        .then((p) => p.setString(_kLastPaymentKey, method));
  }

  void _selectAddress(Map<String, dynamic> addr) {
    setState(() => _selectedAddress = addr);
    // Clear COD if the new city doesn't allow it — the customer picks again.
    if (_paymentMethod == 'cash_on_delivery' && !_codAllowedForAddress) {
      setState(() => _paymentMethod = '');
    }
  }

  /// Reopening checkout after an interrupted card payment: finish it before offering a new one.
  Future<void> _resumePendingCheckout() async {
    final st = await settleStoredPendingCheckout(ref);
    if (st == null || !mounted) return;
    if (st.outcome == PendingOutcome.completed && st.orderId != null) {
      await _goConfirmed(st.orderId, st.orderNumber, st.data);
    } else if (st.outcome == PendingOutcome.review) {
      await showPaymentReviewDialog(context, st.message);
      if (mounted) context.go('/home');
    }
  }

  Future<void> _goConfirmed(dynamic orderId, String orderNumber, [Map? src]) async {
    Map<String, dynamic> orderData = {'id': orderId, 'order_number': orderNumber};
    try {
      final orderRes = await ApiClient.instance.dio.get('/orders/$orderId');
      orderData = Map<String, dynamic>.from(orderRes.data['data'] as Map);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
    context.pushReplacement('/order-confirmed', extra: {...orderData, ..._splitExtra(src)});
  }

  /// The split keys of a payment answer (`orders`, `order_ids`, `order_numbers`, `amount_due`),
  /// carried through the Mobicash / Masarat sheets' results.
  static Map<String, dynamic> _carrySplit(dynamic d) => d is Map
      ? {
          for (final k in const ['orders', 'order_ids', 'order_numbers', 'amount_due', 'cards_order_id'])
            if (d[k] != null) k: d[k],
        }
      : const {};

  /// One checkout that became 2+ orders (cart split): what the confirmation screen needs to show
  /// them all — `split_orders` (each with its number, stores and amount when the answer has them),
  /// `split_amount_due` (the whole checkout) and the checkout's items for the Purchase event.
  /// Empty for a one-order checkout, so that screen stays exactly as before.
  Map<String, dynamic> _splitExtra(dynamic src) {
    if (src is! Map) return const {};
    // Prepaid cards: the order «بطاقاتك جاهزة» opens on (the router shows it instead of this screen).
    if (src['cards_order_id'] != null) return {..._splitExtraOrders(src), 'cards_order_id': src['cards_order_id']};
    return _splitExtraOrders(src);
  }

  Map<String, dynamic> _splitExtraOrders(Map src) {
    final out = <String, dynamic>{};
    final orders = src['orders'];
    final nums = src['order_numbers'];
    if (orders is List && orders.length > 1) {
      out['split_orders'] = orders;
    } else if (nums is List && nums.length > 1) {
      final ids = src['order_ids'] is List ? src['order_ids'] as List : const [];
      out['split_orders'] = [
        for (var i = 0; i < nums.length; i++)
          {
            'order_number': nums[i],
            if (i < ids.length) 'id': ids[i],
            'checkout_part': i + 1,
            'checkout_parts': nums.length,
          },
      ];
    }
    if (out.isEmpty) return out;
    if (src['amount_due'] != null) out['split_amount_due'] = src['amount_due'];
    if (_ckContentIds.isNotEmpty) {
      out['split_content_ids'] = _ckContentIds;
      out['split_num_items'] = _ckNumItems;
    }
    if (_ckItemCounts.isNotEmpty) out['split_item_counts'] = _ckItemCounts;
    return out;
  }

  /// The /cart/deliveries question for these lines and the chosen address; null with no city yet.
  CartSplitQuery? _splitQueryFor(List<CartItem> items, String? coupon) {
    if (!_hasAddressCity) return null;
    final a = _selectedAddress!;
    final areaId = a['area_id'];
    return cartSplitQuery(
      items: items.map((i) => (productId: i.productId, variationId: i.variationId, quantity: i.quantity)),
      city: _addressCity,
      lat: double.tryParse('${a['latitude'] ?? ''}'),
      lng: double.tryParse('${a['longitude'] ?? ''}'),
      areaId: areaId is num ? areaId.toInt() : int.tryParse('${areaId ?? ''}'),
      coupon: coupon,
    );
  }

  /// The split for [q] — null = today's single delivery (no answer, an error, or any status but
  /// "split"); a 422 override wins for its own question — and whether the answer is still coming.
  /// build() watches; _placeOrder reads the same value it showed.
  ({CartSplitPlan? plan, bool loading}) _splitStateFor(CartSplitQuery? q, {bool watch = false}) {
    if (q == null) return (plan: null, loading: false);
    if (_splitOverride != null && _splitOverrideFor == q) {
      return (plan: _splitOverride!.isSplit ? _splitOverride : null, loading: false);
    }
    final a = watch ? ref.watch(cartSplitProvider(q)) : ref.read(cartSplitProvider(q));
    final plan = a.valueOrNull;
    return (plan: plan != null && plan.isSplit ? plan : null, loading: !a.hasValue);
  }

  static String _planSig(CartSplitPlan p) => p.deliveries
      .map((d) => d.items.map((l) => '${l.productId}:${l.variationId ?? ''}:${l.quantity}').join('+'))
      .join('|');

  /// Circle tapped: unselect / select a delivery. The last selected one stays selected.
  void _toggleDelivery(int index) {
    setState(() {
      if (_offDeliveries.contains(index)) {
        _offDeliveries.remove(index);
      } else {
        final plan = _selection().fullPlan;
        final selected = plan?.deliveries.where((d) => !_offDeliveries.contains(d.index)).length ?? 0;
        if (selected <= 1) return;
        _offDeliveries.add(index);
      }
    });
  }

  /// What this checkout orders (cart split phase 2, approved board 2026-12-06).
  ///
  /// No split, a reorder, or every delivery selected: the real cart, exactly as before (a split then
  /// sends the full plan's split_fees). A delivery unselected: only the selected deliveries' lines,
  /// priced as their own cart — the coupon re-asked for them (it drops off when refused), and the fee
  /// asked again from /cart/deliveries for them alone: a "split" answer gives its split_fees, anything
  /// else is today's single-delivery fee logic on those lines. The cards keep the full cart's plan.
  _CheckoutSel _selection({bool watch = false}) {
    final rs = watch ? ref.watch(reorderSessionProvider) : ref.read(reorderSessionProvider);
    final real = watch ? ref.watch(cartProvider) : ref.read(cartProvider);
    final isReorder = rs != null;
    // «اشترِ الآن» on cards: only the cards just picked, priced as their own cart (no delivery, no coupon on cards).
    final buyNow = isReorder ? null : (watch ? ref.watch(buyNowLinesProvider) : ref.read(buyNowLinesProvider));
    if (buyNow != null) {
      final picked = <CartItem>[];
      for (final l in buyNow) {
        for (final c in real.items) {
          if (c.productId == l.productId && c.variationId == l.variationId) {
            picked.add(c.quantity <= l.quantity ? c : c.copyWith(quantity: l.quantity));
            break;
          }
        }
      }
      if (picked.isNotEmpty) return _subsetSel(real, picked, watch: watch);
    }
    final allItems = isReorder ? rs.items : real.items;
    final fullQ = _splitQueryFor(allItems, isReorder ? null : real.couponCode);
    final fullSt = _splitStateFor(fullQ, watch: watch);
    final full = fullSt.plan;
    // Pending while the whole cart's split is still being asked (2026-12-07: a fast tap before the plan arrived
    // placed the cart as one unsplit order). The provider never fails (an error = no split), so it always ends.
    _CheckoutSel whole() => _CheckoutSel(
        fullPlan: full, cart: real, orderPlan: full, orderQuery: fullQ, fullQuery: fullQ, pending: fullSt.loading);
    if (full == null) {
      _offDeliveries.clear();
      _offSig = null;
      return whole();
    }
    final sig = _planSig(full);
    if (_offSig != sig) {
      _offDeliveries.clear();
      _offSig = sig;
    }
    if (isReorder || _offDeliveries.isEmpty) return whole();
    final chosen = full.deliveries.where((d) => !_offDeliveries.contains(d.index)).toList();
    if (chosen.isEmpty) {
      _offDeliveries.clear();
      return whole();
    }
    final items = <CartItem>[];
    for (final d in chosen) {
      for (final l in d.items) {
        for (final c in real.items) {
          if (c.productId == l.productId && c.variationId == l.variationId) {
            items.add(c.quantity == l.quantity ? c : c.copyWith(quantity: l.quantity));
            break;
          }
        }
      }
    }
    if (items.isEmpty) return whole();
    // Prepaid cards are in no delivery: they always go with what she orders.
    items.addAll(real.items.where((c) => c.product.isCard));
    return _subsetSel(real, items, full: full, fullQ: fullQ, watch: watch);
  }

  /// The checkout of [items] only, a part of the cart [real]: its own coupon answer and fee. [full]/[fullQ] = the
  /// whole cart's split (a delivery unselected); null = these lines alone («اشترِ الآن» on cards).
  _CheckoutSel _subsetSel(CartState real, List<CartItem> items,
      {CartSplitPlan? full, CartSplitQuery? fullQ, required bool watch}) {
    final lines = [for (final i in items) (productId: i.productId, variationId: i.variationId, quantity: i.quantity)];
    var sub = real.copyWith(items: items, clearCoupon: true);
    var pending = false;
    CouponQuoteQuery? couponQ;
    final code = real.couponCode ?? '';
    if (code.isNotEmpty) {
      couponQ = (code: code, lines: cartLinesKey(lines), subtotal: sub.subtotal);
      final a = watch ? ref.watch(subsetCouponProvider(couponQ)) : ref.read(subsetCouponProvider(couponQ));
      final q = a.valueOrNull;
      if (q == null) {
        pending = true; // loading, or no answer: unknown, never silently dropped
      } else if (q.applies) {
        sub = sub.copyWith(
            couponCode: code,
            discountAmount: q.discount,
            couponFreeShipping: q.freeShipping,
            couponBlocksWallet: q.blocksWallet);
      }
    }
    final subQ = _splitQueryFor(items, sub.couponCode);
    final st = _splitStateFor(subQ, watch: watch);
    return _CheckoutSel(
      fullPlan: full ?? st.plan,
      cart: sub,
      orderPlan: st.plan,
      orderQuery: subQ,
      fullQuery: fullQ ?? subQ,
      subset: true,
      orderedLines: lines,
      pending: pending || st.loading,
      couponQuery: couponQ,
    );
  }

  /// After success: take out of the cart what was ordered — all of it, or only the selected
  /// deliveries' lines when she unselected one.
  Future<void> _emptyCart() async {
    final lines = _ckOrderedLines;
    if (lines != null) {
      await ref.read(cartProvider.notifier).removeOrdered(lines);
    } else {
      await ref.read(cartProvider.notifier).clear();
    }
  }

  /// The gateway took the money but the server could not turn it into an order: show the
  /// server's message, empty the cart, and offer NO retry — paying again would charge twice.
  Future<void> _paymentReview(String? message,
      {required bool clearCart, String? pendingRef}) async {
    if (pendingRef != null) await PendingCheckoutService.instance.clear(pendingRef);
    if (clearCart) await _emptyCart();
    ref.read(reorderSessionProvider.notifier).state = null;
    ref.read(buyNowLinesProvider.notifier).state = null;
    ref.invalidate(welcomeCouponProvider);
    if (!mounted) return;
    setState(() => _loading = false);
    await showPaymentReviewDialog(context, message);
    if (mounted) context.go('/home');
  }

  /// The 409 `{payment_review: true, message}` Mobicash / Masarat / PayPal answer with. Null when
  /// [e] is anything else; '' when the server sent no message (the dialog has a default).
  String? _reviewMessage(Object e) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['payment_review'] == true) return d['message']?.toString() ?? '';
    }
    return null;
  }

  /// `422 items_unavailable` (WAMA live check at checkout, 2026-11-15): the seller no longer has some
  /// items. Take them out of the cart, say which (and the sizes in stock now), then go back to the cart.
  /// False for any other error.
  Future<bool> _onItemsUnavailable(Object e, {String? pendingRef}) async {
    if (e is! DioException) return false;
    final d = e.response?.data;
    if (e.response?.statusCode != 422 || d is! Map || d['code'] != 'items_unavailable' || d['items'] is! List) return false;
    if (pendingRef != null) PendingCheckoutService.instance.clear(pendingRef);
    final items = (d['items'] as List).whereType<Map>().toList();
    final cart = ref.read(cartProvider.notifier);
    for (final it in items) {
      final pid = it['product_id'];
      final vid = it['variation_id'];
      await cart.remove(vid != null ? '${pid}_$vid' : '$pid');
    }
    if (!mounted) return true;
    setState(() => _loading = false);
    final isAr = context.isAr;
    final message = (isAr ? d['message'] : (d['message_en'] ?? d['message']))?.toString() ?? '';
    await showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(message, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final it in items) ...[
                Text(
                  '${(isAr ? it['name'] : (it['name_en'] ?? it['name'])) ?? ''}'
                  '${it['size'] != null ? (isAr ? ' · المقاس ${it['size']}' : ' · size ${it['size']}') : ''}'
                  '${it['status'] == 'gone' ? (isAr ? ' — لم يعد متوفراً' : ' — no longer available') : (isAr ? ' — نفد هذا المقاس' : ' — this size sold out')}',
                  style: const TextStyle(fontSize: 13.5),
                ),
                if (it['options'] is List && (it['options'] as List).isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    (isAr ? 'مقاسات متوفرة الآن: ' : 'Sizes in stock now: ') +
                        (it['options'] as List).whereType<Map>().map((o) => o['size'].toString()).join(isAr ? '، ' : ', '),
                    style: TextStyle(fontSize: 12.5, color: Theme.of(dCtx).hintColor),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(dCtx).pop();
                      safePush(context, '/product/${it['product_id']}');
                    },
                    child: Text(isAr ? 'اختر مقاساً آخر' : 'Choose another size'),
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text(isAr ? 'العودة إلى السلة' : 'Back to cart'),
          ),
        ],
      ),
    );
    if (mounted) context.go('/cart');
    return true;
  }

  /// `422 far_seller`: some products come from a seller too far from her delivery address. Show the
  /// server's message with one button that takes those products (far_ids = product ids) out of what she
  /// is ordering; she then places the order again. False for any other error.
  Future<bool> _onFarSeller(Object e) async {
    if (e is! DioException) return false;
    final d = e.response?.data;
    if (e.response?.statusCode != 422 || d is! Map || d['code'] != 'far_seller') return false;
    final farIds = <int>{
      if (d['far_ids'] is List)
        for (final v in d['far_ids'] as List)
          if ((v is num ? v.toInt() : int.tryParse('$v')) case final int id) id,
    };
    if (!mounted) return true;
    setState(() => _loading = false);
    final message = d['message']?.toString().trim() ?? '';
    final remove = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        content: Text(message.isNotEmpty ? message : context.s.farSellerFallback,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.5)),
        actions: [
          farIds.isEmpty
              ? TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: Text(context.s.close))
              : TextButton(onPressed: () => Navigator.of(dCtx).pop(true), child: Text(context.s.farSellerRemove)),
        ],
      ),
    );
    if (remove != true || !mounted) return true;
    // A reorder orders its own lines, not the cart: take them out there.
    final rs = ref.read(reorderSessionProvider);
    if (rs != null) {
      final left = rs.items.where((i) => !farIds.contains(i.productId)).toList();
      ref.read(reorderSessionProvider.notifier).state = left.isEmpty
          ? null
          : ReorderSession(items: left, address: rs.address, paymentMethod: rs.paymentMethod);
      if (left.isEmpty && mounted) context.go('/cart');
      return true;
    }
    final cart = ref.read(cartProvider.notifier);
    final keys = [for (final i in ref.read(cartProvider).items) if (farIds.contains(i.productId)) i.key];
    for (final k in keys) {
      await cart.remove(k);
    }
    // Nothing left to order: back to the (empty) cart.
    if (mounted && ref.read(cartProvider).items.isEmpty) context.go('/cart');
    return true;
  }

  /// Staff restricted this account from ordering: known from the profile, or from a refusal here.
  bool get _orderingBlocked =>
      _restriction != null || ref.read(currentUserProvider)?.orderingBlocked == true;

  /// `403 account_restricted` from POST /orders or a payment initiate: show the server's message
  /// with the support button (a dialog now, the card at the top of the page after), and refresh the
  /// profile so the restriction sticks. Never a generic error. False for any other error.
  bool _onAccountRestricted(Object e, {String? pendingRef}) {
    final r = AccountRestriction.from(e);
    if (r == null) return false;
    // The initiate was refused, so nothing was paid: do not leave this checkout to be resumed.
    if (pendingRef != null) PendingCheckoutService.instance.clear(pendingRef);
    if (!mounted) return true;
    setState(() {
      _loading = false;
      _restriction = r;
    });
    ref.read(authProvider.notifier).markOrderingBlocked(r.reason);
    showAccountRestrictedDialog(context, ref, r);
    return true;
  }

  static String _newIdemKey() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// After the payment page closed with no answer yet, keep asking the server for a while
  /// instead of going quiet; the stored reference also lets the app finish it on its next
  /// open / return to the foreground.
  Future<void> _watchPendingInBackground(String pendingRef, bool clearCart) async {
    final token = _watchToken;
    for (int i = 0; i < 45; i++) {
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted || token != _watchToken) return;
      final st = await PendingCheckoutService.instance.fetchStatus(pendingRef);
      if (!mounted || token != _watchToken) return;
      switch (st.outcome) {
        case PendingOutcome.completed:
          await PendingCheckoutService.instance.clear(pendingRef);
          if (clearCart) await _emptyCart();
          ref.read(reorderSessionProvider.notifier).state = null;
          ref.read(buyNowLinesProvider.notifier).state = null;
          ref.invalidate(welcomeCouponProvider);
          await _goConfirmed(st.orderId, st.orderNumber, st.data);
          return;
        case PendingOutcome.review:
          await _paymentReview(st.message, clearCart: clearCart, pendingRef: pendingRef);
          return;
        case PendingOutcome.failed:
          await PendingCheckoutService.instance.clear(pendingRef);
          return;
        case PendingOutcome.pending:
        case PendingOutcome.unknown:
          break;
      }
    }
  }

  /// Does the discount on this order block reward credit (capping the wallet to the money the
  /// customer topped up)? It follows the coupon actually applied: a typed code replaces the
  /// auto-offer. With no code the server applies the auto-offer itself, and while that offer is
  /// unknown (loading, or the lookup failed) we assume it blocks — never offer what may be refused.
  bool _offerBlocksWallet(CartState cart) {
    // A small first order cannot spend the welcome bonus either (server: capBonusOnSmallFirstOrder).
    if (_smallFirstOrder(cart)) return true;
    final isReorder = ref.read(reorderSessionProvider) != null;
    if (!isReorder && (cart.couponCode ?? '').isNotEmpty) return cart.couponBlocksWallet;
    final offer = ref.read(welcomeCouponProvider);
    return !offer.hasValue || offer.valueOrNull?.blocksWallet == true;
  }

  bool _smallFirstOrder(CartState cart) =>
      _bonusMinFirstOrder != null && cart.subtotal < _bonusMinFirstOrder!;

  /// The explanation on the disabled wallet option when nothing of it can be used.
  String _walletBlockedNote(CartState cart, bool isAr) {
    if (_smallFirstOrder(cart)) {
      final m = fmtPrice(_bonusMinFirstOrder!);
      return isAr
          ? 'يُستخدم رصيد المكافأة في طلبك الأول إذا تجاوزت قيمته $m د.ل'
          : 'Bonus credit can be used on your first order above $m LD';
    }
    final isReorder = ref.read(reorderSessionProvider) != null;
    final offerAsync = ref.read(welcomeCouponProvider);
    final offer = offerAsync.valueOrNull;
    final code = isReorder ? '' : (cart.couponCode ?? '');
    if (offer != null &&
        offer.blocksWallet &&
        (code.isEmpty || code.toUpperCase() == offer.code.toUpperCase())) {
      return _walletBlockedNoteText(offer, isAr);
    }
    if (code.isEmpty && !offerAsync.hasValue) return context.s.walletOfferUnknown;
    return context.s.walletCouponBlocked;
  }

  void _showPaymentSheet(List methods, double cartTotal) {
    // The cart this checkout orders (only the selected deliveries' lines when one is unselected).
    final cart = _selection().cart;
    final cards = _orderHasCards;
    final blocks = _offerBlocksWallet(cart) || cards;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _PaymentSheet(
        // Only call the wallet blocked when NOTHING of it can be used. With topped-up
        // money present the sheet should offer that portion, not refuse the whole balance.
        walletBlockedNote: (blocks && _walletSpendable <= 0)
            ? (cards && !_offerBlocksWallet(cart)
                ? context.tr('رصيد المكافآت لا يُستخدم لشراء بطاقات الدفع المسبق', 'Reward credit cannot pay for prepaid cards')
                : _walletBlockedNote(cart, context.isAr))
            : null,
        initialUseWallet: _useWallet,
        initialWalletAmount: _walletAmountCtrl.text,
        initialPaymentMethod: _paymentMethod,
        // The amount the sheet may actually offer. Passing the raw balance made it
        // propose 71 on an order where only 51 is spendable, and quote a remainder
        // 20 LYD lower than the customer would be charged.
        walletBalance: blocks ? _walletSpendable : _walletBalance,
        walletLoading: _walletLoading,
        cartTotal: cartTotal,
        codAllowed: cards || _codAllowedForAddress,
        codNote: _userCodBlocked ? context.s.codBlockedForAccount : null,
        methods: methods,
        disabledMethods: _cardsDisabledMethods(context, cards),
        onTopUp: () {
          Navigator.of(context).pop();
          safePush(context, '/wallet').then((_) => _loadWallet());
        },
        onConfirm: (bool useWallet, String walletAmount, String paymentMethod) {
          Navigator.of(context).pop();
          setState(() {
            _useWallet = useWallet;
            _walletAmountCtrl.text = walletAmount;
          });
          if (paymentMethod != _paymentMethod) _setPaymentMethod(paymentMethod);
        },
      ),
    );
  }

  void _showAddressSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddressSheet(
        addresses: _addresses,
        selected: _selectedAddress,
        onSelect: (addr) {
          Navigator.pop(context);
          _selectAddress(addr);
        },
        onAddNew: () async {
          Navigator.pop(context);
          await safePush(context, '/addresses/edit');
          await _loadAddresses();
        },
      ),
    );
  }

  /// The chosen address has no real city (an old import saved «Unknown»): it cannot be priced or
  /// delivered, but it is the customer's address — open it to complete, never «choose another».
  bool get _addressIncomplete => _cityUnserviceable && isPlaceholderCity(_addressCity);

  Future<void> _completeSelectedAddress() async {
    final addr = _selectedAddress;
    if (addr == null || addr.isEmpty) return;
    await safePush(context, '/addresses/edit', extra: addr);
    if (!mounted) return;
    await _loadAddresses();
  }

  /// Opens the map for the chosen address and saves the confirmed pin and area on it.
  Future<void> _setLocationForSelected() async {
    final addr = _selectedAddress;
    if (addr == null) return;
    // Start on her delivery pin when it is in this address's city (29 Dec 2026); she still confirms it.
    final dpin = ref.read(deliveryPinProvider);
    final selCity = '${addr['city'] ?? ''}'.trim();
    final start = dpin != null && (selCity.isEmpty || sameDeliveryCity(selCity, dpin.city))
        ? LatLng(dpin.lat, dpin.lng) : null;
    final result = await Navigator.of(context).push<MapPickResult>(
      MaterialPageRoute(builder: (_) => MapLocationPicker(initial: start)),
    );
    if (result == null || !mounted) return;
    // A pin in another city is another address: priced and routed as this one it would send the
    // driver to the wrong town. Edit the address instead (audit 2026-10-18).
    final addrCity = (addr['city'] ?? '').toString();
    // Any other city, not only Tripoli versus elsewhere (2026-11-16: the pin decides the city).
    if (result.city.isNotEmpty && addrCity.isNotEmpty && !sameDeliveryCity(result.city, addrCity)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr('الموقع الذي حددته خارج $addrCity — عدّل العنوان أو اختر عنواناً آخر',
              'The location you picked is outside $addrCity — edit the address or choose another one'))));
      return;
    }
    final updated = {...addr, 'latitude': result.lat, 'longitude': result.lng, 'area_id': result.areaId,
        if (result.areaName != null) 'area': {'id': result.areaId, 'name_ar': result.areaName}};
    setState(() {
      _selectedAddress = updated;
      // Keep the list in step, or picking this address again asks for the pin a second time.
      final i = _addresses.indexWhere((a) => a['id'] != null && a['id'] == addr['id']);
      if (i >= 0) _addresses[i] = updated;
    });
    if (addr['id'] != null) {
      try {
        await ApiClient.instance.dio.put('/addresses/${addr['id']}',
            data: {'latitude': result.lat, 'longitude': result.lng, if (result.areaId != null) 'area_id': result.areaId});
      } catch (_) {/* the order still carries the pin; the address catches up next time */}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr('تم تحديد موقع التوصيل${result.areaName != null ? ' — ${result.areaName}' : ''}',
              'Delivery location set${result.areaName != null ? ' — ${result.areaName}' : ''}'))));
    }
  }

  Future<void> _placeOrder() async {
    if (_loading) return; // re-entrancy guard: a second tap while the order request is in flight
    if (_orderingBlocked) return; // the button is disabled too; the card at the top says why
    // Prepaid cards only: nothing is delivered, so no address is asked for (board 2).
    final cardsOnly = ref.read(reorderSessionProvider) == null && _selection().cart.cardsOnly;
    if (!cardsOnly && (_selectedAddress == null || _selectedAddress!.isEmpty)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.s.pleaseSelectAddr)));
      return;
    }

    // A Tripoli address with no location on the map: ask for it now, and save it on the address
    // so it is asked once (Emad, 2026-10-18 — drivers need the exact point and the area).
    if (!cardsOnly && deliveryPinRequired((_selectedAddress!['city'] ?? '').toString())
        && (_selectedAddress!['latitude'] == null || _selectedAddress!['longitude'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr('حدد موقع التوصيل على الخريطة', 'Set your delivery location on the map'))));
      await _setLocationForSelected();
      return;
    }

    // The area inside the city (Emad, 2026-11-21): an address pinned before areas were asked, or whose
    // area belongs to another city, is asked for it now — the map's confirm step requires one.
    if (!cardsOnly && deliveryPinRequired(_addressCity)) {
      final areas = await ref.read(areaExtraFeesProvider(_addressCity).future);
      if (!mounted) return;
      final areaId = _selectedAddress!['area_id'];
      if (areas.isNotEmpty && (areaId is! num || !areas.containsKey(areaId.toInt()))) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.tr('اختر منطقة التوصيل', 'Choose your delivery area'))));
        await _setLocationForSelected();
        return;
      }
    }

    final reorderSession = ref.read(reorderSessionProvider);
    final isReorder = reorderSession != null;

    // The server refuses a city it does not deliver to; say so before anything is charged.
    if (!cardsOnly && _addressIncomplete) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.s.cityMissing)));
      await _completeSelectedAddress();
      return;
    }
    if (!cardsOnly && _cityUnserviceable) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.s.cityNotServed),
          backgroundColor: AppColors.danger));
      return;
    }

    // Large items go only to Tripoli (2026-11-17): name them; the server refuses them too.
    // Only what is ordered counts (cart split: an unselected delivery stays in the cart).
    final farNote = _tripoliOnlyNote(
        isReorder ? reorderSession.items : _selection().cart.items);
    if (farNote != null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(farNote), backgroundColor: AppColors.danger));
      return;
    }

    if (!isReorder) {
      // Pre-flight: variable items without a chosen variation (among the items ordered).
      final allItems = _selection().cart.items;
      final unresolved = allItems
          .where((i) =>
              i.variationId == null && i.product.productType == 'variable')
          .toList();
      if (unresolved.isNotEmpty) {
        if (mounted) {
          final names = unresolved
              .map((i) => context.isAr ? i.product.nameAr : i.product.name)
              .join(context.isAr ? '، ' : ', ');
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.tr('اختر المقاس/اللون لـ: $names',
                'Choose size/colour for: $names')),
            persist: false, // with a button it would otherwise stay until closed
            action: SnackBarAction(
                label: context.tr('مراجعة السلة', 'Review cart'),
                onPressed: () => goBack(context, '/cart')),
            backgroundColor: AppColors.danger,
          ));
        }
        return;
      }
    }

    setState(() => _loading = true);

    if (!isReorder) {
      final check =
          await ref.read(cartProvider.notifier).validate(isAr: context.isAr, only: _selection().cart.items);
      if (!mounted) return;
      if (check.error != null) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(check.error!), backgroundColor: AppColors.danger));
        return;
      }
      if (check.pricesUpdated) {
        // The new prices are already in the cart, so the total on screen is now right and the
        // next tap validates cleanly. Tell the customer once rather than ordering at a price
        // they have not seen.
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.s.pricesUpdatedNotice,
                style: const TextStyle(color: Colors.white)),
            backgroundColor: AppColors.ink1,
            duration: const Duration(seconds: 5)));
        return;
      }
    }
    _watchToken++;

    // What this checkout orders (cart split): the cart, or only the selected deliveries' lines. With
    // a delivery unselected, its own fee and coupon must be known before ordering: wait for them.
    var sel = _selection();
    for (var round = 0; round < 2 && sel.pending; round++) {
      try {
        await Future.wait<Object?>([
          if (sel.couponQuery != null) ref.read(subsetCouponProvider(sel.couponQuery!).future),
          if (sel.orderQuery != null) ref.read(cartSplitProvider(sel.orderQuery!).future),
        ]).timeout(const Duration(seconds: 15));
      } catch (_) {}
      if (!mounted) return;
      sel = _selection();
    }
    if (sel.pending) {
      // No answer (offline): ask again, and let her press the button once it is there.
      if (sel.couponQuery != null) ref.invalidate(subsetCouponProvider(sel.couponQuery!));
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.orderError), backgroundColor: AppColors.danger));
      return;
    }
    // The split this screen showed, and the question it answered: a `422 cart_split_changed`
    // replaces the plan for this same question.
    final splitQuery = sel.orderQuery;
    double? shownFee;
    double? shownTotal;
    try {
      final cart = sel.cart;
      final orderItems = isReorder ? reorderSession.items : cart.items;
      final orderSubtotal = isReorder ? reorderSession.subtotal : cart.subtotal;
      final split = sel.orderPlan;
      // Wallet coverage must use the SAME base the UI shows the customer: the full
      // payable total INCLUDING shipping (and any coupon), not the subtotal. Otherwise an
      // order whose balance sits between subtotal and total is sent as "fully covered by
      // wallet" with the shipping fee silently unaccounted (mirrors effectiveTotal in build).
      final orderDeliveryFee = split != null
          ? split.feeTotal
          : isReorder
          ? (_selectedRate != null
              ? (_selectedRate!.effectiveRate(orderSubtotal) > 0 ? (_distanceFee(_selectedRate, reorderSession.items.map((i) => i.productId), orderSubtotal) ?? _selectedRate!.effectiveRate(orderSubtotal) + _farAreaFee(_selectedRate)) : 0.0)
              : (cart.cityRate?.effectiveRate(orderSubtotal) ??
                  cart.fallbackShippingFee))
          : _cartDelivery(cart).fee;
      final orderTotal = isReorder
          ? orderSubtotal + orderDeliveryFee
          : cart.subtotal - cart.discountAmount + orderDeliveryFee;
      shownFee = orderDeliveryFee;
      shownTotal = orderTotal;
      final couponCode = isReorder ? null : cart.couponCode;
      final addr = _selectedAddress ?? const <String, dynamic>{};
      // Same rule as the build method: the wallet cap follows the coupon actually applied, and
      // an unresolved offer caps it to the topped-up part.
      final blocks = _offerBlocksWallet(cart) || (!isReorder && cart.hasCards);
      final cap = blocks ? _walletSpendable : _walletBalance;
      final walletActive = _useWallet && cap > 0;
      final maxUse = walletActive ? (cap < orderTotal ? cap : orderTotal) : 0.0;
      final walletDeduct = walletActive
          ? (double.tryParse(_walletAmountCtrl.text) ?? 0.0).clamp(0.0, maxUse)
          : 0.0;
      final walletCoversAll = walletActive && walletDeduct >= orderTotal;
      // A 100%-off coupon (with free delivery) leaves nothing to pay: no method is needed, and
      // the server settles a zero total as a wallet order that takes nothing from the balance.
      final nothingDue = orderTotal <= 0.0001 && (isReorder || _cartDelivery(cart).known);
      // The method the SERVER was asked to use. When the wallet covers everything that is 'wallet'
      // (an immediate order, no gateway) even if the last-used method in the picker is a gateway;
      // the response handling below must follow this, not the picker.
      final sentMethod = (walletCoversAll || nothingDue) ? 'wallet' : _paymentMethod;
      if (sentMethod.isEmpty) {
        setState(() => _loading = false);
        return;
      }

      final body = <String, dynamic>{
        'items': orderItems
            .map((i) => {
                  'product_id': i.productId,
                  if (i.variationId != null) 'variation_id': i.variationId,
                  'quantity': i.quantity,
                })
            .toList(),
        'payment_method': sentMethod,
        if (walletActive && !walletCoversAll && !nothingDue) ...{
          'use_wallet_partial': true,
          'wallet_amount': walletDeduct,
        },
        // A cards-only order sends no address: nothing is delivered (the server asks for none).
        if (!cardsOnly) ...{
        'shipping_name': addr['name'] ?? addr['label'] ?? '',
        'shipping_phone': addr['phone'] ?? '',
        'shipping_city': addr['city'] ?? '',
        'shipping_address': addr['address'] ?? '',
        if (addr['latitude'] != null) 'shipping_lat': addr['latitude'],
        if (addr['longitude'] != null) 'shipping_lng': addr['longitude'],
        if (addr['area_id'] != null) 'shipping_area_id': addr['area_id'],
        // This build asks for the area, so the server holds the order to one (2026-11-21).
        'area_picker': 1,
        },
        // Charged by distance only when the fee shown was the distance fee (server CustomerDeliveryFee).
        if (!cardsOnly && _distanceFee(isReorder ? _selectedRate : (_hasAddressCity ? _selectedRate : cart.cityRate),
                orderItems.where((i) => !i.product.isCard).map((i) => i.productId),
                isReorder ? orderSubtotal : cart.productSubtotal) != null)
          'distance_fee': 1,
        if (couponCode != null) 'coupon_code': couponCode,
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
        // Only when the screen showed the split: exactly the fees shown, in the same order.
        if (split != null) ...{
          'cart_split': 1,
          'split_fees': split.splitFees,
        },
      };
      _ckContentIds = [for (final i in orderItems) '${i.productId}'];
      _ckNumItems = orderItems.fold(0, (n, i) => n + i.quantity);
      _ckItemCounts = split != null ? [for (final d in split.deliveries) d.itemCount] : const [];
      _ckOrderedLines = sel.subset ? sel.orderedLines : null;
      // Same order as the attempt that got no answer → same key, so the server returns that
      // order instead of creating a second one. Anything changed → a new attempt, a new key.
      final sig = jsonEncode(body);
      if (_idemKey == null || _idemSig != sig) {
        _idemKey = _newIdemKey();
        _idemSig = sig;
      }
      final res = await ApiClient.instance.dio.post('/orders',
          data: body,
          options: Options(headers: {'Idempotency-Key': _idemKey}));
      _idemKey = null; // the server answered: the next attempt is a new one
      // A promoter link's offer is for the first order only: once an order exists, stop showing it (audit 16 Dec).
      ref.read(bizOfferProvider.notifier).clear();

      if (_paymentMethod.isNotEmpty) {
        SharedPreferences.getInstance().then((p) => p.setString(
            _kLastPaymentKey, _paymentMethod)); // remember the picker choice
      }

      final resData = res.data;
      // Gateway payments return pending_ref; COD/wallet return data.data directly
      final pendingRef = resData['pending_ref'] as String?;
      if (pendingRef != null) {
        // Remember the payment before leaving for the gateway: if the app is killed or the page
        // closed mid-payment, the next open / resume asks the server how it ended.
        await PendingCheckoutService.instance
            .save(pendingRef, sentMethod, clearCart: !isReorder, orderedLines: _ckOrderedLines);
        PendingCheckoutService.instance.handledOnScreen = true;
        if (sentMethod == 'paypal') {
          await _handlePayPalPayment(pendingRef, clearCart: !isReorder);
        } else if (sentMethod == 'tadawel') {
          await _handleGatewayPayment('tadawel', pendingRef,
              clearCart: !isReorder);
        } else if (sentMethod == 'moamlat') {
          await _handleGatewayPayment('moamlat', pendingRef,
              clearCart: !isReorder);
        } else if (sentMethod == 'mobicash') {
          await _handleMobicashPayment(pendingRef, clearCart: !isReorder);
        } else if (const ['yousrpay', 'masrafipay', 'saharapay']
            .contains(sentMethod)) {
          // Masarat / One-Pay wallets (Yussor / Musrafy / Sahara) — card + OTP, same 2-call
          // contract as Mobicash. Appears only when enabled in the backend payment_methods list.
          await _handleMasaratPayment(sentMethod, pendingRef,
              clearCart: !isReorder);
        } else if (sentMethod == 'sadad') {
          // NOT symmetrical with the other gateways, despite appearances. OrderController only
          // defers order creation for tadawel/moamlat/mobicash/yousrpay/masrafipay/saharapay/
          // paypal — sadad is absent, and SadadController::initiate validates `order_number`,
          // not `pending_ref`. So enabling Sadad needs a backend decision about which model it
          // follows AND an app change; it is not a flag flip. Kept wired for the day the
          // backend joins the deferred path, but see the guard below for the other direction.
          await _handleGatewayPayment('sadad', pendingRef,
              clearCart: !isReorder);
        } else {
          // Unknown/unsupported gateway id from the backend — never strand the user on an infinite spinner.
          if (!mounted) return;
          setState(() => _loading = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(context.s.orderError),
                backgroundColor: AppColors.danger));
          }
        }
      } else if (const [
        'tadawel',
        'moamlat',
        'mobicash',
        'yousrpay',
        'masrafipay',
        'saharapay',
        'paypal',
        'sadad'
      ].contains(sentMethod)) {
        // A redirect/card gateway that came back with NO pending_ref. The order has been created
        // and NOT paid, so showing the confirmation screen would tell the customer they had paid
        // when they had not. Refuse instead — this is the shape a half-enabled gateway takes.
        setState(() => _loading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.s.orderError),
              backgroundColor: AppColors.danger));
        }
      } else {
        // COD / wallet / bank transfer (lypay) — order created immediately
        final orderData = {
          ...Map<String, dynamic>.from(resData['data'] as Map),
          ..._splitExtra(resData),
        };
        ref.read(reorderSessionProvider.notifier).state = null;
        ref.read(buyNowLinesProvider.notifier).state = null;
        ref.invalidate(welcomeCouponProvider);
        if (!isReorder) await _emptyCart();
        if (mounted)
          context.pushReplacement('/order-confirmed', extra: orderData);
      }
    } catch (e) {
      // Only a request that got NO answer keeps its key for the retry.
      if (e is DioException && e.response != null) _idemKey = null;
      if (_onAccountRestricted(e)) return;
      if (await _onItemsUnavailable(e)) return;
      if (await _onFarSeller(e)) return;
      if (!mounted) return;
      setState(() => _loading = false);
      if (mounted) {
        String msg = context.s.orderError;
        var needsPin = false;
        if (e is DioException) {
          final data = e.response?.data;
          if (data is Map && data['message'] != null)
            msg = data['message'].toString();
          // State 3: the delivery split changed since it was shown (nothing placed or charged). The
          // page stays, with the amber banner and the old fees struck out beside the new ones; she
          // presses the button again. Never retried automatically.
          if (e.response?.statusCode == 422 && data is Map && data['code'] == 'cart_split_changed' && splitQuery != null) {
            final plan = CartSplitPlan.fromJson(data);
            final oldCards = splitQuery == sel.fullQuery && sel.fullPlan != null
                ? {for (final d in sel.fullPlan!.deliveries) d.index: d.fee}
                : const <int, double>{};
            setState(() {
              _splitOverride = plan;
              _splitOverrideFor = splitQuery;
              _changedFor = splitQuery;
              _changedCardFees = oldCards;
              _changedFeeRow = shownFee;
              _changedTotal = shownTotal;
            });
            // Back to one delivery: read the single-delivery fee again.
            if (!plan.isSplit) ref.invalidate(distanceFeeProvider);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final c = _changedBannerKey.currentContext;
              if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
            });
            return; // the banner says it; no snackbar on top
          }
          // The server wants a map location this app did not ask for: open the map right away.
          needsPin = e.response?.statusCode == 422 && data is Map && data['errors'] is Map
              && ((data['errors'] as Map).containsKey('shipping_lat') || (data['errors'] as Map).containsKey('shipping_area_id'));
        }
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: AppColors.danger));
        if (needsPin) await _setLocationForSelected();
      }
    }
  }

  @override
  void dispose() {
    // Leaving checkout hands any unfinished payment to the app-wide resume check.
    PendingCheckoutService.instance.handledOnScreen = false;
    _notesCtrl.dispose();
    _walletAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _handlePayPalPayment(String pendingRef,
      {bool clearCart = true}) async {
    try {
      final res =
          await ApiClient.instance.dio.post('/payment/paypal/initiate', data: {
        'pending_ref': pendingRef,
        'platform': 'mobile',
      });
      final approvalUrl = res.data['approval_url'] as String?;
      if (approvalUrl == null || approvalUrl.isEmpty)
        throw Exception('No approval URL');
      if (!mounted) return;
      setState(() => _loading = false);

      final Uri? deepLink = await Navigator.of(context).push<Uri?>(
        MaterialPageRoute(
            builder: (_) => PaymentWebViewScreen(
                  url: approvalUrl,
                  title: context.tr('الدفع عبر PayPal', 'Pay with PayPal'),
                )),
      );

      if (!mounted || deepLink == null) return;
      setState(() => _loading = true);

      final paypalOrderId = deepLink.queryParameters['token'] ?? '';
      if (paypalOrderId.isEmpty) {
        setState(() => _loading = false);
        return;
      }

      try {
        final captureRes =
            await ApiClient.instance.dio.post('/payment/paypal/capture', data: {
          'pending_ref': pendingRef,
          'paypal_order_id': paypalOrderId,
        });
        final orderId = captureRes.data['order_id'];
        Map<String, dynamic> orderData = {
          'id': orderId,
          'order_number': captureRes.data['order_number'] ?? '',
        };
        try {
          final orderRes = await ApiClient.instance.dio.get('/orders/$orderId');
          orderData = Map<String, dynamic>.from(orderRes.data['data'] as Map);
        } catch (_) {}
        orderData = {...orderData, ..._splitExtra(captureRes.data)};
        await PendingCheckoutService.instance.clear(pendingRef);
        if (clearCart) await _emptyCart();
        ref.read(reorderSessionProvider.notifier).state = null;
        ref.read(buyNowLinesProvider.notifier).state = null;
        ref.invalidate(welcomeCouponProvider);
        if (mounted) {
          setState(() => _loading = false);
          context.pushReplacement('/order-confirmed', extra: orderData);
        }
      } catch (e) {
        final review = _reviewMessage(e);
        if (review != null) {
          await _paymentReview(review, clearCart: clearCart, pendingRef: pendingRef);
          return;
        }
        if (mounted) {
          setState(() => _loading = false);
          String msg = context.tr('فشل تأكيد الدفع — تواصل مع الدعم',
              'Payment confirmation failed — please contact support');
          if (e is DioException) {
            final d = e.response?.data;
            if (d is Map && d['message'] != null) msg = d['message'].toString();
          }
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg), backgroundColor: AppColors.danger));
        }
      }
    } catch (e) {
      if (_onAccountRestricted(e, pendingRef: pendingRef)) return;
      if (await _onItemsUnavailable(e, pendingRef: pendingRef)) return;
      if (mounted) {
        setState(() => _loading = false);
        String msg = context.tr(
            'فشل بدء الدفع عبر PayPal', 'Could not start PayPal payment');
        if (e is DioException) {
          final data = e.response?.data;
          if (data is Map && data['message'] != null)
            msg = data['message'].toString();
        }
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: AppColors.danger));
      }
    }
  }

  Future<void> _handleGatewayPayment(String gateway, String pendingRef,
      {bool clearCart = true}) async {
    try {
      final res = await ApiClient.instance.dio
          .post('/payment/$gateway/initiate', data: {
        'pending_ref': pendingRef,
        'platform': 'mobile',
      });
      final paymentUrl = res.data['payment_url'] as String?;
      if (paymentUrl == null || paymentUrl.isEmpty)
        throw Exception('No payment URL');
      if (!mounted) return;
      setState(() => _loading = false);

      final title = gateway == 'tadawel'
          ? context.tr('الدفع عبر تداول', 'Pay with Tadawel')
          : gateway == 'sadad'
              ? context.tr('الدفع عبر سداد', 'Pay with Sadad')
              : context.tr('الدفع بالبطاقة المصرفية', 'Pay by bank card');
      final Uri? deepLink = await Navigator.of(context).push<Uri?>(
        MaterialPageRoute(
            builder: (_) =>
                PaymentWebViewScreen(url: paymentUrl, title: title)),
      );

      if (!mounted) return;
      setState(() => _loading = true);

      // Closed with no return link (back / swipe): the customer may still have paid, so look a few
      // times before letting them place the order again; a full poll when a return link came back.
      // Either way an unanswered payment is then followed in the background (and on the next app
      // open via the stored reference) instead of being dropped.
      Map<String, dynamic>? result;
      String? terminal;
      String? review;
      final tries = deepLink == null ? 3 : 15;
      for (int i = 0; i < tries; i++) {
        try {
          final statusRes = await ApiClient.instance.dio
              .get('/payment/pending-status/$pendingRef');
          final status = statusRes.data['status'] as String?;
          if (status == 'completed') {
            result = Map<String, dynamic>.from(statusRes.data as Map);
            break;
          }
          if (status == 'payment_review') {
            review = statusRes.data['message']?.toString() ?? '';
            break;
          }
          if (status == 'failed' || status == 'expired') {
            terminal = status;
            break;
          }
        } catch (_) {}
        await Future.delayed(const Duration(seconds: 2));
      }

      if (!mounted) return;
      if (review != null) {
        await _paymentReview(review, clearCart: clearCart, pendingRef: pendingRef);
        return;
      }
      if (result == null) {
        setState(() => _loading = false);
        if (terminal != null) {
          await PendingCheckoutService.instance.clear(pendingRef);
          if (deepLink == null) return; // closed, and the server says nothing was paid
        } else {
          _watchPendingInBackground(pendingRef, clearCart);
          if (deepLink == null) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.s.paymentStillChecking,
                  style: const TextStyle(color: Colors.white)),
              backgroundColor: AppColors.ink1,
              duration: const Duration(seconds: 6),
            ));
            return;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              terminal != null
                  ? context.tr('لم تكتمل عملية الدفع. يمكنك المحاولة مرة أخرى.',
                      'The payment was not completed. You can try again.')
                  : context.tr(
                      'قد يستغرق تأكيد الدفع بضع دقائق. تحقق من طلباتك بعد قليل — لا تُعِد المحاولة لتجنّب الدفع مرتين.',
                      'Payment confirmation may take a few minutes. Check your orders shortly — do not retry, to avoid paying twice.'),
              // Explicit white: the SnackBar bg is fixed dark (ink1), and the themed
              // default text colour is dark in dark mode (dark on dark).
              style: const TextStyle(color: Colors.white)),
          backgroundColor: AppColors.ink1,
          duration: const Duration(seconds: 6),
        ));
        return;
      }

      final orderId = result['order_id'];
      Map<String, dynamic> orderData = {
        'id': orderId,
        'order_number': result['order_number'] ?? ''
      };
      try {
        final orderRes = await ApiClient.instance.dio.get('/orders/$orderId');
        orderData = Map<String, dynamic>.from(orderRes.data['data'] as Map);
      } catch (_) {}
      orderData = {...orderData, ..._splitExtra(result)};

      await PendingCheckoutService.instance.clear(pendingRef);
      if (clearCart) await _emptyCart();
      ref.read(reorderSessionProvider.notifier).state = null;
      ref.read(buyNowLinesProvider.notifier).state = null;
      ref.invalidate(welcomeCouponProvider);
      if (mounted) {
        setState(() => _loading = false);
        context.pushReplacement('/order-confirmed', extra: orderData);
      }
    } catch (e) {
      if (_onAccountRestricted(e, pendingRef: pendingRef)) return;
      if (await _onItemsUnavailable(e, pendingRef: pendingRef)) return;
      if (mounted) {
        setState(() => _loading = false);
        String msg =
            context.tr('فشل بدء عملية الدفع', 'Could not start the payment');
        if (e is DioException) {
          final data = e.response?.data;
          if (data is Map && data['message'] != null)
            msg = data['message'].toString();
        }
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: AppColors.danger));
      }
    }
  }

  /// A failure where the request may have reached the server (no response, or a 5xx).
  bool _isAmbiguous(Object e) =>
      e is DioException &&
      (e.response == null || (e.response!.statusCode ?? 0) >= 500);

  /// Asks the server whether the pending checkout completed. Returns the status payload when it did.
  Future<Map<String, dynamic>?> _confirmPending(String pendingRef,
      {int tries = 3}) async {
    for (int i = 0; i < tries; i++) {
      try {
        final r = await ApiClient.instance.dio
            .get('/payment/pending-status/$pendingRef');
        final status = r.data['status'] as String?;
        // 'payment_review' is returned too: money taken, no order — the caller must not retry.
        if (status == 'completed' || status == 'payment_review')
          return Map<String, dynamic>.from(r.data as Map);
        if (status == 'failed' || status == 'expired') return null;
      } catch (_) {}
      if (i < tries - 1) await Future.delayed(const Duration(seconds: 2));
    }
    return null;
  }

  Future<void> _handleMobicashPayment(String pendingRef,
      {bool clearCart = true}) async {
    // Show card number input sheet
    final cardCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    String? mitfTxId;

    if (!mounted) return;
    setState(() => _loading = false);

    // State for the bottom sheet (declared outside builder to avoid re-initialization)
    bool sheetLoading = false;
    String? sheetError;
    bool otpStep = false;

    final Map<String, dynamic>? result =
        await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      // A tap-outside / swipe-down while the verify request is in flight would abandon a payment the
      // server may already have taken (cart kept, order exists): closing is only via Cancel when idle.
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !sheetLoading,
          child: GestureDetector(
            onTap: () => FocusScope.of(ctx).unfocus(),
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              decoration: BoxDecoration(
                color: context.col.surface,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                      child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                              color: context.col.border,
                              borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(height: 16),
                  Text(
                      otpStep
                          ? context.tr(
                              'رمز التحقق OTP', 'OTP verification code')
                          : context.tr(
                              'رقم بطاقة موبيكاش', 'Mobicash card number'),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (!otpStep)
                    TextField(
                      controller: cardCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: context.tr('أدخل رقم بطاقة موبيكاش',
                            'Enter your Mobicash card number'),
                        border: const OutlineInputBorder(),
                      ),
                    )
                  else
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: context.tr('أدخل رمز OTP المرسل إليك',
                            'Enter the OTP sent to you'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  if (sheetError != null) ...[
                    const SizedBox(height: 8),
                    Text(sheetError!,
                        style:
                            TextStyle(color: AppColors.danger, fontSize: 13)),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: sheetLoading
                          ? null
                          : () async {
                              if (!otpStep) {
                                if (cardCtrl.text.trim().isEmpty) {
                                  setS(() => sheetError = context.tr(
                                      'يرجى إدخال رقم البطاقة',
                                      'Please enter the card number'));
                                  return;
                                }
                                setS(() {
                                  sheetLoading = true;
                                  sheetError = null;
                                });
                                try {
                                  final r = await ApiClient.instance.dio.post(
                                    '/payment/mobicash/initiate',
                                    data: {
                                      'pending_ref': pendingRef,
                                      'card_number': cardCtrl.text.trim()
                                    },
                                  );
                                  mitfTxId =
                                      r.data['mitf_transaction_id']?.toString();
                                  setS(() {
                                    sheetLoading = false;
                                    otpStep = true;
                                  });
                                } catch (e) {
                                  // Account restricted: close the sheet; the page shows why.
                                  if (AccountRestriction.from(e) != null) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop<Map<String, dynamic>>(
                                          {'account_restricted': e});
                                    }
                                    return;
                                  }
                                  String msg = context.tr(
                                      'البطاقة غير صحيحة أو الخدمة غير متاحة',
                                      'Invalid card or service unavailable');
                                  if (e is DioException) {
                                    final d = e.response?.data;
                                    if (d is Map && d['message'] != null)
                                      msg = d['message'].toString();
                                  }
                                  setS(() {
                                    sheetLoading = false;
                                    sheetError = msg;
                                  });
                                }
                              } else {
                                if (otpCtrl.text.trim().isEmpty) {
                                  setS(() => sheetError = context.tr(
                                      'يرجى إدخال رمز OTP',
                                      'Please enter the OTP'));
                                  return;
                                }
                                setS(() {
                                  sheetLoading = true;
                                  sheetError = null;
                                });
                                try {
                                  final r = await ApiClient.instance.dio.post(
                                    '/payment/mobicash/verify-otp',
                                    data: {
                                      'pending_ref': pendingRef,
                                      'card_number': cardCtrl.text.trim(),
                                      'otp': otpCtrl.text.trim(),
                                      'mitf_transaction_id': mitfTxId ?? '',
                                    },
                                  );
                                  if (ctx.mounted) {
                                    Navigator.of(ctx)
                                        .pop<Map<String, dynamic>>({
                                      'id': r.data['order_id'],
                                      'order_number':
                                          r.data['order_number'] ?? '',
                                      ..._carrySplit(r.data),
                                    });
                                  }
                                } catch (e) {
                                  final review = _reviewMessage(e);
                                  if (review != null) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'payment_review': true,
                                        'message': review,
                                      });
                                    }
                                    return;
                                  }
                                  if (_isAmbiguous(e)) {
                                    // Timeout / dropped connection / 5xx: the gateway may have charged and the order may
                                    // exist. Ask the server before showing "wrong code" (a retry would send a spent OTP).
                                    final done =
                                        await _confirmPending(pendingRef);
                                    if (!ctx.mounted) return;
                                    if (done != null &&
                                        done['status'] == 'payment_review') {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'payment_review': true,
                                        'message': done['message'],
                                      });
                                      return;
                                    }
                                    if (done != null) {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'id': done['order_id'],
                                        'order_number':
                                            done['order_number'] ?? '',
                                        ..._carrySplit(done),
                                      });
                                      return;
                                    }
                                    setS(() {
                                      sheetLoading = false;
                                      sheetError = context.tr(
                                          'تعذّر تأكيد الدفع الآن. تحقق من طلباتك قبل إعادة المحاولة لتجنّب الدفع مرتين.',
                                          'Could not confirm the payment right now. Check your orders before trying again to avoid paying twice.');
                                    });
                                    return;
                                  }
                                  String msg = context.tr(
                                      'رمز OTP غير صحيح، حاول مجدداً',
                                      'Incorrect OTP, please try again');
                                  if (e is DioException) {
                                    final d = e.response?.data;
                                    if (d is Map && d['message'] != null)
                                      msg = d['message'].toString();
                                  }
                                  setS(() {
                                    sheetLoading = false;
                                    sheetError = msg;
                                  });
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: sheetLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(
                              otpStep
                                  ? context.tr('تأكيد الدفع', 'Confirm payment')
                                  : context.tr('إرسال OTP', 'Send OTP'),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        sheetLoading ? null : () => Navigator.of(ctx).pop(),
                    child: Text(context.tr('إلغاء', 'Cancel')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    if (result['account_restricted'] != null) {
      _onAccountRestricted(result['account_restricted'] as Object, pendingRef: pendingRef);
      return;
    }
    if (!mounted) return;
    if (result['payment_review'] == true) {
      await _paymentReview(result['message']?.toString(),
          clearCart: clearCart, pendingRef: pendingRef);
      return;
    }
    await PendingCheckoutService.instance.clear(pendingRef);

    // Fetch full order data for the confirmation screen
    Map<String, dynamic> orderData = result;
    final orderId = result['id'];
    if (orderId != null) {
      try {
        final orderRes = await ApiClient.instance.dio.get('/orders/$orderId');
        orderData = Map<String, dynamic>.from(orderRes.data['data'] as Map);
      } catch (_) {}
    }
    orderData = {...orderData, ..._splitExtra(result)};

    if (clearCart) await _emptyCart();
    ref.read(reorderSessionProvider.notifier).state = null;
    ref.read(buyNowLinesProvider.notifier).state = null;
    ref.invalidate(welcomeCouponProvider);
    if (mounted) context.pushReplacement('/order-confirmed', extra: orderData);
  }

  // Masarat / One-Pay wallets (Yussor / Musrafy / Sahara). Same 2-step card+OTP sheet as Mobicash,
  // but keyed by provider (endpoint `/payment/masarat/$provider/...`) with an `identity_card` field.
  Future<void> _handleMasaratPayment(String provider, String pendingRef,
      {bool clearCart = true}) async {
    final label = provider == 'masrafipay'
        ? context.tr('مصرفي باي', 'Masrafi Pay')
        : provider == 'saharapay'
            ? context.tr('صحارى باي', 'Sahara Pay')
            : context.tr('يسر باي', 'Yousr Pay');
    final cardCtrl = TextEditingController();
    final otpCtrl = TextEditingController();

    if (!mounted) return;
    setState(() => _loading = false);

    bool sheetLoading = false;
    String? sheetError;
    bool otpStep = false;

    final Map<String, dynamic>? result =
        await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      // A tap-outside / swipe-down while the verify request is in flight would abandon a payment the
      // server may already have taken (cart kept, order exists): closing is only via Cancel when idle.
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !sheetLoading,
          child: GestureDetector(
            onTap: () => FocusScope.of(ctx).unfocus(),
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              decoration: BoxDecoration(
                color: context.col.surface,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                      child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                              color: context.col.border,
                              borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(height: 16),
                  Text(
                      otpStep
                          ? context.tr('رمز التحقق', 'Verification code')
                          : context.tr('الدفع عبر $label', 'Pay with $label'),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (!otpStep)
                    TextField(
                      controller: cardCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: context.tr('أدخل رقم بطاقة $label',
                            'Enter your $label card number'),
                        border: const OutlineInputBorder(),
                      ),
                    )
                  else
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: context.tr('أدخل رمز التحقق المرسل إليك',
                            'Enter the verification code sent to you'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  if (otpStep) ...[
                    const SizedBox(height: 6),
                    Text(
                        context.tr('أدخل الرمز خلال دقيقتين',
                            'Enter the code within two minutes'),
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                  if (sheetError != null) ...[
                    const SizedBox(height: 8),
                    Text(sheetError!,
                        style:
                            TextStyle(color: AppColors.danger, fontSize: 13)),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: sheetLoading
                          ? null
                          : () async {
                              if (!otpStep) {
                                if (cardCtrl.text.trim().isEmpty) {
                                  setS(() => sheetError = context.tr(
                                      'يرجى إدخال رقم البطاقة',
                                      'Please enter the card number'));
                                  return;
                                }
                                setS(() {
                                  sheetLoading = true;
                                  sheetError = null;
                                });
                                try {
                                  await ApiClient.instance.dio.post(
                                    '/payment/masarat/$provider/initiate',
                                    data: {
                                      'pending_ref': pendingRef,
                                      'identity_card': cardCtrl.text.trim()
                                    },
                                  );
                                  setS(() {
                                    sheetLoading = false;
                                    otpStep = true;
                                  });
                                } catch (e) {
                                  // Account restricted: close the sheet; the page shows why.
                                  if (AccountRestriction.from(e) != null) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop<Map<String, dynamic>>(
                                          {'account_restricted': e});
                                    }
                                    return;
                                  }
                                  String msg = context.tr(
                                      'البطاقة غير صحيحة أو الخدمة غير متاحة',
                                      'Invalid card or service unavailable');
                                  if (e is DioException) {
                                    final d = e.response?.data;
                                    if (d is Map && d['message'] != null)
                                      msg = d['message'].toString();
                                  }
                                  setS(() {
                                    sheetLoading = false;
                                    sheetError = msg;
                                  });
                                }
                              } else {
                                if (otpCtrl.text.trim().isEmpty) {
                                  setS(() => sheetError = context.tr(
                                      'يرجى إدخال رمز التحقق',
                                      'Please enter the verification code'));
                                  return;
                                }
                                setS(() {
                                  sheetLoading = true;
                                  sheetError = null;
                                });
                                try {
                                  final r = await ApiClient.instance.dio.post(
                                    '/payment/masarat/$provider/verify-otp',
                                    data: {
                                      'pending_ref': pendingRef,
                                      'identity_card': cardCtrl.text.trim(),
                                      'otp': otpCtrl.text.trim(),
                                    },
                                  );
                                  if (ctx.mounted) {
                                    Navigator.of(ctx)
                                        .pop<Map<String, dynamic>>({
                                      'id': r.data['order_id'],
                                      'order_number':
                                          r.data['order_number'] ?? '',
                                      ..._carrySplit(r.data),
                                    });
                                  }
                                } catch (e) {
                                  final review = _reviewMessage(e);
                                  if (review != null) {
                                    if (ctx.mounted) {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'payment_review': true,
                                        'message': review,
                                      });
                                    }
                                    return;
                                  }
                                  if (_isAmbiguous(e)) {
                                    // Timeout / dropped connection / 5xx: the gateway may have charged and the order may
                                    // exist. Ask the server before showing "wrong code" (a retry would send a spent OTP).
                                    final done =
                                        await _confirmPending(pendingRef);
                                    if (!ctx.mounted) return;
                                    if (done != null &&
                                        done['status'] == 'payment_review') {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'payment_review': true,
                                        'message': done['message'],
                                      });
                                      return;
                                    }
                                    if (done != null) {
                                      Navigator.of(ctx)
                                          .pop<Map<String, dynamic>>({
                                        'id': done['order_id'],
                                        'order_number':
                                            done['order_number'] ?? '',
                                        ..._carrySplit(done),
                                      });
                                      return;
                                    }
                                    setS(() {
                                      sheetLoading = false;
                                      sheetError = context.tr(
                                          'تعذّر تأكيد الدفع الآن. تحقق من طلباتك قبل إعادة المحاولة لتجنّب الدفع مرتين.',
                                          'Could not confirm the payment right now. Check your orders before trying again to avoid paying twice.');
                                    });
                                    return;
                                  }
                                  String msg = context.tr(
                                      'رمز التحقق غير صحيح، حاول مجدداً',
                                      'Incorrect verification code, please try again');
                                  if (e is DioException) {
                                    final d = e.response?.data;
                                    if (d is Map && d['message'] != null)
                                      msg = d['message'].toString();
                                  }
                                  setS(() {
                                    sheetLoading = false;
                                    sheetError = msg;
                                  });
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: sheetLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(
                              otpStep
                                  ? context.tr('تأكيد الدفع', 'Confirm payment')
                                  : context.tr('إرسال الرمز', 'Send code'),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        sheetLoading ? null : () => Navigator.of(ctx).pop(),
                    child: Text(context.tr('إلغاء', 'Cancel')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (result == null) return;
    if (result['account_restricted'] != null) {
      _onAccountRestricted(result['account_restricted'] as Object, pendingRef: pendingRef);
      return;
    }
    if (!mounted) return;
    if (result['payment_review'] == true) {
      await _paymentReview(result['message']?.toString(),
          clearCart: clearCart, pendingRef: pendingRef);
      return;
    }
    await PendingCheckoutService.instance.clear(pendingRef);

    Map<String, dynamic> orderData = result;
    final orderId = result['id'];
    if (orderId != null) {
      try {
        final orderRes = await ApiClient.instance.dio.get('/orders/$orderId');
        orderData = Map<String, dynamic>.from(orderRes.data['data'] as Map);
      } catch (_) {}
    }
    orderData = {...orderData, ..._splitExtra(result)};

    if (clearCart) await _emptyCart();
    ref.read(reorderSessionProvider.notifier).state = null;
    ref.read(buyNowLinesProvider.notifier).state = null;
    ref.invalidate(welcomeCouponProvider);
    if (mounted) context.pushReplacement('/order-confirmed', extra: orderData);
  }

  /// Delivery fee for a NORMAL (cart) checkout. It follows the address chosen on this page — the server
  /// prices by shipping_city. When that city has no rate the fee is UNKNOWN: falling back to the
  /// header city's fee quoted a price for somewhere else (and the server refuses the order).
  /// The cart's header-city rate is used only while no address is chosen yet.
  /// The collection fee applies to Tripoli-hub deliveries only, like the server.
  ({double fee, bool known}) _cartDelivery(CartState cart) {
    if (cart.couponFreeShipping || cart.cardsOnly) return (fee: 0.0, known: true);
    final rate = _hasAddressCity ? _selectedRate : cart.cityRate;
    if (rate == null) return (fee: 0.0, known: false);
    // Prepaid cards are not delivered: the fee is on the products alone (server CheckoutQuote::withCards).
    final base = rate.effectiveRate(cart.productSubtotal);
    if (base == 0) return (fee: 0.0, known: true); // free shipping — waive collection fee too
    // By distance inside Tripoli, at most 20: replaces the flat fee and everything folded into it.
    final byDistance = _distanceFee(rate, cart.items.where((i) => !i.product.isCard).map((i) => i.productId), cart.productSubtotal);
    if (byDistance != null) return (fee: byDistance, known: true);
    return (fee: base + cart.collectionFeeFor(rate) + _farAreaFee(rate), known: true);
  }

  /// The server's distance quote for the chosen address and these products (null = keep the flat fee).
  /// Hub-city delivery with a pin only; build() watches the same query so the total updates when it arrives.
  DistanceFeeQuery? _distanceQuery(ShippingRate? rate, Iterable<int> productIds, double subtotal) {
    if (rate?.zoneType != 'hub_city' || !_hasAddressCity) return null;
    final lat = double.tryParse('${_selectedAddress?['latitude'] ?? ''}');
    final lng = double.tryParse('${_selectedAddress?['longitude'] ?? ''}');
    if (lat == null || lng == null || lat == 0 || lng == 0) return null;
    final ids = productIds.toSet().toList()..sort();
    if (ids.isEmpty) return null;
    return (city: _addressCity, lat: lat, lng: lng, productIds: ids.join(','), total: subtotal);
  }

  double? _distanceFee(ShippingRate? rate, Iterable<int> productIds, double subtotal) {
    final q = _distanceQuery(rate, productIds, subtotal);
    return q == null ? null : ref.read(distanceFeeProvider(q)).valueOrNull;
  }

  /// A far Tripoli area adds a little to delivery (server FarAreaFee; 0 until switched on). Hub-city
  /// delivery only, and the callers skip it when delivery is free, like the server.
  double _farAreaFee(ShippingRate? rate) {
    if (rate?.zoneType != 'hub_city' || !_hasAddressCity) return 0;
    final areaId = _selectedAddress?['area_id'];
    if (areaId is! num) return 0;
    return ref.read(areaExtraFeesProvider(_addressCity)).valueOrNull?[areaId.toInt()] ?? 0;
  }

  String get _addressCity => (_selectedAddress?['city'] ?? '').toString();
  bool get _hasAddressCity => _addressCity.isNotEmpty;

  ShippingRate? _rateNamed(String city) {
    final rates = ref.read(shippingRatesProvider).valueOrNull ?? [];
    for (final r in rates) {
      if (r.cityAr == city || r.city.toLowerCase() == city.toLowerCase()) return r;
    }
    return null;
  }

  ShippingRate? get _selectedRate {
    final city = _addressCity;
    if (city.isEmpty) return null;
    final direct = _rateNamed(city);
    if (direct != null) return direct;
    final alias = _cityAlias[city];
    return alias == null ? null : _rateNamed(alias);
  }

  /// Tripoli-only items (large appliances, 2026-11-17) in an order going to another city: the
  /// message naming them, else null. Unknown city → null (the server still checks).
  String? _tripoliOnlyNote(List<dynamic> items) {
    final city = _addressCity;
    if (city.isEmpty || sameDeliveryCity(city, 'طرابلس')) return null;
    final far = items.where((i) => i.product.tripoliOnly == true).toList();
    if (far.isEmpty) return null;
    final names = far
        .map((i) => (context.isAr ? i.product.nameAr : i.product.name) as String)
        .join(context.isAr ? '، ' : ', ');
    return context.tr('لا يمكن توصيل $names خارج طرابلس. احذفه من السلة أو اختر عنواناً داخل طرابلس.',
        '$names cannot be delivered outside Tripoli. Remove it from the cart or choose an address in Tripoli.');
  }

  /// The chosen address's city is one the server confirmed it does not deliver to.
  bool get _cityUnserviceable {
    final city = _addressCity;
    if (city.isEmpty) return false;
    final rates = ref.read(shippingRatesProvider).valueOrNull ?? [];
    if (rates.isEmpty) return false; // rates not loaded: unknown, not "no delivery"
    return _selectedRate == null &&
        _cityAlias.containsKey(city) &&
        _cityAlias[city] == null;
  }

  /// A saved city with no exact rate row may be a district or spelling the server folds into a
  /// city it serves; ask it once (read-only quote) before calling the city undeliverable.
  Future<void> _resolveCity(String city) async {
    if (city.isEmpty || _cityAlias.containsKey(city) || _cityResolving.contains(city)) return;
    _cityResolving.add(city);
    try {
      final res = await ApiClient.instance.dio.post('/shipping/calculate',
          data: {'city': city, 'total': ref.read(cartProvider).subtotal});
      final d = res.data['data'];
      _cityAlias[city] = (d is Map ? d['city_ar']?.toString() : null) ?? '';
    } on DioException catch (e) {
      // 404 = the server has no rate for it. Anything else (offline, 5xx) stays unresolved.
      if (e.response?.statusCode == 404) _cityAlias[city] = null;
    } catch (_) {
    } finally {
      _cityResolving.remove(city);
      if (mounted) setState(() {});
    }
  }

  bool get _userCodBlocked => ref.read(currentUserProvider)?.codBlocked == true;

  /// Prepaid cards (board 2): the methods a card order cannot use, with the reason shown on them.
  Map<String, String> _cardsDisabledMethods(BuildContext context, bool hasCards) => hasCards
      ? {
          'cash_on_delivery': context.tr('غير متاح للكروت', 'Not available for digital cards'),
          'lypay': context.tr('غير متاح للكروت لأن تأكيده يستغرق وقتاً',
              'Not available for digital cards: confirming it takes time'),
        }
      : const {};

  /// The cart this checkout orders holds prepaid cards (never a reorder).
  bool get _orderHasCards => ref.read(reorderSessionProvider) == null && _selection().cart.hasCards;

  /// The server-written wallet note in the app language; falls back to the other language only
  /// when this one is empty. Always non-null so the wallet row still reads as blocked.
  String _walletBlockedNoteText(WelcomeCoupon c, bool isAr) {
    final ar = c.walletNoteAr ?? '';
    final en = c.walletNoteEn ?? '';
    if (isAr) return ar.isNotEmpty ? ar : en;
    return en.isNotEmpty ? en : ar;
  }

  String _paymentMethodLabel(BuildContext context, List methods) {
    final isAr = context.isAr;
    try {
      final m = methods.firstWhere((m) => m.id == _paymentMethod);
      return isAr ? m.labelAr : (m.labelEn.isNotEmpty ? m.labelEn : m.labelAr);
    } catch (_) {
      switch (_paymentMethod) {
        case 'cash_on_delivery':
        case 'cash':       return isAr ? 'الدفع عند الاستلام' : 'Cash on Delivery';
        case 'wallet':     return isAr ? 'المحفظة'            : 'Wallet';
        case 'tadawel':    return isAr ? 'تداول'              : 'Tadawel';
        case 'moamlat':    return isAr ? 'بطاقة مصرفية'       : 'Bank Card';
        case 'mobicash':   return isAr ? 'موبي كاش'           : 'Mobicash';
        case 'paypal':     return 'PayPal';
        case 'lypay':      return isAr ? 'تحويل مصرفي'        : 'Bank Transfer';
        case 'sadad':      return isAr ? 'سداد'               : 'Sadad';
        case 'yousrpay':   return isAr ? 'يسر باي'            : 'Yousr Pay';
        case 'masrafipay': return isAr ? 'مصرفي باي'          : 'Masrafi Pay';
        case 'saharapay':  return isAr ? 'صحارى باي'          : 'Sahara Pay';
        case 'crypto':     return isAr ? 'عملات رقمية'        : 'Crypto';
        default:           return _paymentMethod;
      }
    }
  }

  /// COD for the chosen address AND this customer: the city must allow it and not require
  /// prepayment (the server refuses both), and the customer must not be COD-blocked.
  bool get _codAllowedForAddress {
    if (_userCodBlocked) return false;
    final city = _addressCity;
    if (city.isEmpty) return true;
    final rate = _selectedRate;
    if (rate != null) return rate.codAllowed && !rate.prepaidRequired;
    return city.contains('طرابلس') || city.toLowerCase().contains('tripoli');
  }

  @override
  Widget build(BuildContext context) {
    // Leaving while the order request is in flight strands the confirmation screen (the order
    // exists and the cart is already cleared), so back is blocked until it settles.
    return PopScope(
      canPop: !_loading,
      // Android back / iOS swipe-back left a reorder session behind, so the next checkout from the cart
      // showed (and ordered) the old reorder items. Always clear it when this screen is left.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        ref.read(reorderSessionProvider.notifier).state = null;
        // «اشترِ الآن» left without ordering: the picked cards go back out of the cart, which stays as it was.
        final buyNow = ref.read(buyNowLinesProvider);
        if (buyNow != null) {
          ref.read(buyNowLinesProvider.notifier).state = null;
          ref.read(cartProvider.notifier).removeOrdered(buyNow);
        }
      },
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    // What this checkout orders. Without a split (or with every delivery selected) [cart] is the
    // real cart, exactly as before; with a delivery unselected it holds only the selected lines and
    // their own coupon, so the subtotal, coupon, wallet and totals below all follow them.
    final sel = _selection(watch: true);
    final cart = sel.cart;
    final reorderSession = ref.watch(reorderSessionProvider);
    final isReorder = reorderSession != null;
    // Prepaid cards (board 2, 17 Dec 2026): instant payment only; a cards-only order has no address or delivery.
    final hasCardsOrder = !isReorder && cart.hasCards;
    final cardsOnlyOrder = !isReorder && cart.cardsOnly;
    final config = ref.watch(appConfigProvider);
    // Cashback shown at checkout uses the shopper's own tier rate, not the base rate.
    final _cbTierRate = ref.watch(tierProvider).valueOrNull?.cashbackRate ?? 0;
    final cbRate = _cbTierRate > 0 ? _cbTierRate : config.cashbackRate;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accent(context);
    // The auto-applied offer the backend is holding for this customer, if any.
    final autoOfferAsync = ref.watch(welcomeCouponProvider);
    final autoOffer = autoOfferAsync.valueOrNull;
    // Until the answer arrives — or if the call failed — we do NOT know whether an
    // offer blocks the wallet. valueOrNull is null in all three cases, so
    // `?.blocksWallet == true` read "not blocked" while still loading and the wallet
    // was offered for an order the server then refused with a bare Server Error.
    // The server decides this fail-closed; match it — _offerBlocksWallet treats an unknown
    // offer (loading, or the lookup failed) as blocking, capping the wallet to the spendable part.

    // Effective items and subtotal: reorder session takes priority over cart
    final effectiveItems = isReorder ? reorderSession.items : cart.items;
    final effectiveSubtotal =
        isReorder ? reorderSession.subtotal : cart.subtotal;
    // Watch shipping rates so delivery fee recalculates when address changes
    final ratesLoaded =
        (ref.watch(shippingRatesProvider).valueOrNull ?? const []).isNotEmpty;
    // cod_blocked / ordering_blocked arrive with the profile refresh started in initState.
    final currentUser = ref.watch(currentUserProvider);
    final orderingBlocked = _restriction != null || currentUser?.orderingBlocked == true;
    final selectedRate = _selectedRate;
    // A saved city with no exact rate row: ask the server what it prices it as.
    if (ratesLoaded && _hasAddressCity && selectedRate == null) {
      final city = _addressCity;
      if (!_cityAlias.containsKey(city) && !_cityResolving.contains(city)) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _resolveCity(city));
      }
    }
    final cityUnserviceable = _cityUnserviceable;
    // A reorder with no rate for its city yet must not fall back to the flat fee — that
    // invents a price. Treated as unknown, exactly like the cart does.
    // Rebuild when the chosen city's area fees arrive (far areas).
    if (_hasAddressCity) ref.watch(areaExtraFeesProvider(_addressCity));
    // …and when the distance quote arrives (Tripoli by distance).
    final distanceQuery = isReorder
        ? _distanceQuery(selectedRate, effectiveItems.map((i) => i.productId), effectiveSubtotal)
        : _distanceQuery(_hasAddressCity ? _selectedRate : cart.cityRate,
            cart.items.where((i) => !i.product.isCard).map((i) => i.productId), cart.productSubtotal);
    if (distanceQuery != null) ref.watch(distanceFeeProvider(distanceQuery));
    final cartDelivery = _cartDelivery(cart);
    // Cart split (phase 2): the stores are far apart, so 2+ deliveries, each with its own fee.
    // The delivery line and the total then use the sum of those fees (no free delivery on a split
    // cart, server rule). Null = today's single delivery, unchanged. [fullSplit] = the cards.
    final splitPlan = sel.orderPlan;
    final fullSplit = sel.fullPlan;
    // State 3 shows while the screen still orders the question whose plan changed.
    final splitChanged = _changedFor != null && _changedFor == sel.orderQuery;
    final deliveryKnown = sel.pending
        ? false
        : splitPlan != null
        ? true
        : isReorder
        ? (selectedRate != null || cart.cityRate != null)
        : cartDelivery.known;
    final effectiveDeliveryFee = splitPlan != null
        ? splitPlan.feeTotal
        : isReorder
        ? (selectedRate != null
            ? (selectedRate.effectiveRate(effectiveSubtotal) > 0 ? (_distanceFee(selectedRate, effectiveItems.map((i) => i.productId), effectiveSubtotal) ?? selectedRate.effectiveRate(effectiveSubtotal) + _farAreaFee(selectedRate)) : 0.0)
            : (cart.cityRate?.effectiveRate(effectiveSubtotal) ?? 0))
        : cartDelivery.fee;
    final effectiveTotal = isReorder
        ? effectiveSubtotal + effectiveDeliveryFee
        : cart.subtotal - cart.discountAmount + effectiveDeliveryFee;

    final allMethods = (config.paymentMethods as List)
        .where((m) => m.enabled == true && m.id != 'wallet')
        .toList();
    // Cash cap from the server (app-config cod_max_total, 2,000 LYD since 2026-12-01; 0 = none). The server refuses too.
    final codMax = config.codMaxTotal;
    final codValueExceeded = codMax > 0 && effectiveTotal > codMax;
    final codItemsExceeded = effectiveItems.length > 20;
    // A campaign that takes no cash on delivery (Baahy Friday): any of its products in the
    // order means prepaid only. The server refuses it too (2026-11-17).
    final campaignNoCod =
        effectiveItems.where((i) => i.product.campaign?.cod == false).firstOrNull?.product.campaign;
    final codBlocked = !_codAllowedForAddress ||
        codValueExceeded ||
        codItemsExceeded ||
        campaignNoCod != null;
    // Prepaid cards: cash on delivery and bank transfer stay in the list, disabled, with the reason.
    final cardsDisabled = _cardsDisabledMethods(context, hasCardsOrder);
    final methods = hasCardsOrder
        ? allMethods
        : codBlocked
        ? allMethods.where((m) => m.id != 'cash_on_delivery').toList()
        : allMethods;
    // A remembered COD that is no longer allowed (customer blocked, over the cash cap, over 20 items,
    // prepaid-only city), or a method a card cannot use, is cleared rather than left selected.
    if (((codBlocked && _paymentMethod == 'cash_on_delivery') || cardsDisabled.containsKey(_paymentMethod)) &&
        !_codClearScheduled) {
      _codClearScheduled = true;
      final stale = _paymentMethod;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _codClearScheduled = false;
        if (mounted && _paymentMethod == stale) {
          setState(() => _paymentMethod = '');
        }
      });
    }

    // An offer that IS the discount on this order (the first-order 15%) cannot be combined
    // with wallet credit — the balance stays for the next order. The server refuses the
    // combination outright, so offering the toggle here only leads to a dead end.
    // A blocking offer no longer means "no wallet": reward credit waits for the next
    // order, but money the customer topped up stays spendable, so cap rather than hide.
    // Unknown still means blocked — we must not offer what the server may refuse.
    // The cap follows the coupon actually applied (a typed code can block too, and replaces the
    // offer); an unknown offer counts as blocking — see _offerBlocksWallet.
    final offerBlocks = _offerBlocksWallet(cart);
    final hasTypedCoupon = !isReorder && (cart.couponCode ?? '').isNotEmpty;
    // The bonus-credit note below speaks about the first-order discount, so only show it when
    // that offer is what blocks.
    final autoOfferBlocks = autoOffer?.blocksWallet == true &&
        (!hasTypedCoupon ||
            cart.couponCode!.toUpperCase() == autoOffer!.code.toUpperCase());
    // Reward credit never pays for a card: with cards the wallet offers only her own money.
    final walletCap = (offerBlocks || hasCardsOrder) ? _walletSpendable : _walletBalance;
    final walletBlocked = (offerBlocks || hasCardsOrder) && _walletSpendable <= 0;
    final walletActive = _useWallet && walletCap > 0 && !walletBlocked;
    final maxWalletUse = walletActive
        ? (walletCap < effectiveTotal ? walletCap : effectiveTotal)
        : 0.0;
    final parsedWalletInput = double.tryParse(_walletAmountCtrl.text) ?? 0.0;
    final walletDeduct =
        walletActive ? parsedWalletInput.clamp(0.0, maxWalletUse) : 0.0;
    final walletCoversAll = walletActive && walletDeduct >= effectiveTotal;
    final amountDue = walletActive
        ? (effectiveTotal - walletDeduct).clamp(0.0, effectiveTotal)
        : effectiveTotal;
    // 100%-off coupon with free delivery: nothing to pay, so no method is needed.
    final nothingDue = deliveryKnown && effectiveTotal <= 0.0001;
    final isAr = context.isAr;

    final topPad = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: context.col.bg,
      body: Column(
        children: [
          // ── Header ── extends behind status bar like AppBar ──────────────
          Container(
            color: context.col.surface,
            child: Column(
              children: [
                SizedBox(height: topPad),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(children: [
                    IconButton(
                      onPressed: _loading
                          ? null
                          : () {
                              ref.read(reorderSessionProvider.notifier).state =
                                  null;
                              context.pop();
                            },
                      icon: Icon(Icons.arrow_back_ios_new_rounded,
                          color: context.col.ink0, size: 20),
                    ),
                    Text(
                        isReorder
                            ? (context.isAr ? 'إعادة الطلب' : 'Reorder')
                            : context.s.cartTitle,
                        style: TextStyle(
                            fontFamily: 'Manrope',
                            fontFamilyFallback: ['Tajawal'],
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: context.col.ink2)),
                  ]),
                ),
                Divider(height: 1, color: context.col.border),
              ],
            ),
          ),

          // ── Scrollable content ────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Cart split state 3: the delivery split changed ────
                  if (splitChanged) ...[
                    SplitChangedBanner(key: _changedBannerKey),
                    const SizedBox(height: 12),
                  ],
                  // ── Account restricted from ordering ──────────────────
                  if (orderingBlocked) ...[
                    AccountRestrictedCard(
                      serverMessage: _restriction?.message(isAr),
                      reason: _restriction?.reason ?? currentUser?.orderingBlockReason,
                    ),
                    const SizedBox(height: 20),
                  ],
                  // ── Delivery address ──────────────────────────────────
                  // Prepaid cards only (board 2): no address, no delivery; one line says why.
                  if (cardsOnlyOrder) ...[
                    const _CardsNoAddressNote(),
                    const SizedBox(height: 24),
                  ] else ...[
                  _SectionLabel(context.s.shippingAddr),
                  const SizedBox(height: 8),
                  _selectedAddress == null || _selectedAddress!.isEmpty
                      ? GestureDetector(
                          onTap: _showAddressSheet,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _cardFill(context),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: accent, width: 1.5),
                            ),
                            child: Row(children: [
                              Icon(Icons.add_location_alt_outlined,
                                  color: accent, size: 18),
                              const SizedBox(width: 10),
                              Text(context.s.addNewAddress,
                                  style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.w600)),
                            ]),
                          ),
                        )
                      : GestureDetector(
                          onTap: _showAddressSheet,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _cardFill(context),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.col.border),
                            ),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 1),
                                    child: Icon(Icons.location_on_outlined,
                                        size: 18, color: accent),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            context.s.translateAddrLabel(
                                                _selectedAddress!['label']
                                                        as String? ??
                                                    ''),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14)),
                                        const SizedBox(height: 2),
                                        Text(
                                            [
                                              // «Unknown» from the old import is not a city.
                                              isPlaceholderCity(_addressCity)
                                                  ? ''
                                                  : context.s.translateCity(
                                                      _addressCity),
                                              _selectedAddress!['address'],
                                              if ((_selectedAddress!['phone']
                                                          as String?)
                                                      ?.isNotEmpty ==
                                                  true)
                                                _fmtPhone(
                                                    _selectedAddress!['phone']
                                                        .toString()),
                                            ]
                                                .where((v) => v.isNotEmpty)
                                                .join('  ·  '),
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: context.col.ink2)),
                                        if (_tripoliOnlyNote(effectiveItems) case final far?) ...[
                                          const SizedBox(height: 4),
                                          Text(far,
                                              style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppColors.danger,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                        if (cityUnserviceable && isPlaceholderCity(_addressCity)) ...[
                                          const SizedBox(height: 4),
                                          GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: _completeSelectedAddress,
                                            child: Text(context.s.cityMissing,
                                                style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors.danger,
                                                    fontWeight: FontWeight.w600,
                                                    decoration: TextDecoration.underline,
                                                    decorationColor: AppColors.danger)),
                                          ),
                                        ] else if (cityUnserviceable) ...[
                                          const SizedBox(height: 4),
                                          Text(context.s.cityNotServed,
                                              style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppColors.danger,
                                                  fontWeight: FontWeight.w600)),
                                        ] else if (_selectedRate != null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                              // Show the SAME delivery fee as the order summary — i.e. incl. the
                                              // per-vendor collection fee (and free-shipping) — not the raw base rate.
                                              '${!deliveryKnown ? '—' : effectiveDeliveryFee == 0 && splitPlan == null ? context.s.freeText : '${fmtPrice(effectiveDeliveryFee)} ${context.s.lydUnit}'} · ${dayCountLabel(_selectedRate!.deliveryDays, context.isAr)}',
                                              style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: context.col.ink2,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ])),
                                  Icon(Icons.keyboard_arrow_down_rounded,
                                      size: 22, color: context.col.ink2),
                                ]),
                          ),
                        ),
                  const SizedBox(height: 24),
                  ],

                  // ── Payment method ────────────────────────────────────
                  _SectionLabel(context.s.paymentMethod),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _showPaymentSheet(methods, effectiveTotal),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardFill(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.col.border),
                      ),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Builder(builder: (_) {
                              final iconPath = _paymentMethod.isNotEmpty &&
                                      !walletCoversAll
                                  ? _paymentIconPath(_paymentMethod)
                                  : (_paymentMethod == ''
                                      ? null
                                      : 'assets/images/payment/wallet_pay.png');
                              final iconUrl = (_paymentMethod.isNotEmpty &&
                                      !walletCoversAll)
                                  ? _payIconUrl(config.paymentMethods as List,
                                      _paymentMethod)
                                  : null;
                              final fallback = iconPath != null
                                  ? Image.asset(iconPath, fit: BoxFit.contain)
                                  : Icon(Icons.payment_outlined,
                                      size: 18, color: accent);
                              return SizedBox(
                                width: 26,
                                height: 26,
                                child: iconUrl != null
                                    ? Image.network(iconUrl,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => fallback)
                                    : fallback,
                              );
                            }),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(
                                      nothingDue && !walletCoversAll
                                          ? context.s.nothingToPay
                                          : walletCoversAll
                                          ? context.s.walletTitle
                                          : (walletActive &&
                                                  _paymentMethod.isNotEmpty
                                              ? '${context.s.walletTitle} + ${_paymentMethodLabel(context, methods)}'
                                              : (_paymentMethod.isEmpty
                                                  ? (context.isAr
                                                      ? 'اختر طريقة الدفع'
                                                      : 'Select Payment Method')
                                                  : _paymentMethodLabel(
                                                      context, methods))),
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: _paymentMethod.isEmpty &&
                                                  !nothingDue &&
                                                  !walletCoversAll
                                              ? const Color(0xFF9CA3AF)
                                              : null)),
                                  if (walletActive && walletDeduct > 0) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                        walletCoversAll
                                            ? context.s.walletCoversAll(
                                                fmtPrice(walletDeduct))
                                            : context.s.walletPartial(
                                                fmtPrice(walletDeduct),
                                                fmtPrice(amountDue)),
                                        style: TextStyle(
                                            fontSize: 12.5, color: accent)),
                                  ],
                                  // The first-order discount and welcome/reward credit do not
                                  // combine: say so here, where the customer decides, instead of
                                  // only inside the wallet sheet. A customer topped up 65 on
                                  // 2026-10-16 believing her 20 bonus would cover the rest.
                                  // Cards are bought with topped-up money only: say why the wallet shows less (23 Dec).
                                  if ((autoOfferBlocks || hasCardsOrder) &&
                                      _walletBalance - _walletSpendable > 0.009) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                        hasCardsOrder && !autoOfferBlocks
                                            ? (isAr
                                                ? 'رصيد المكافأة (${fmtPrice(_walletBalance - _walletSpendable)} د.ل) لا يُستخدم لشراء الكروت — يبقى لطلباتك الأخرى'
                                                : 'Bonus credit (${fmtPrice(_walletBalance - _walletSpendable)} LD) cannot buy cards — it stays for your other orders')
                                            : isAr
                                            ? 'رصيد المكافأة (${fmtPrice(_walletBalance - _walletSpendable)} د.ل) لا يُجمع مع خصم أول طلب — يبقى لطلبك القادم'
                                            : 'Bonus credit (${fmtPrice(_walletBalance - _walletSpendable)} LD) cannot be combined with the first-order discount — it stays for your next order',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFFB45309))),
                                  ],
                                ])),
                            Icon(Icons.keyboard_arrow_down_rounded,
                                size: 22, color: context.col.ink2),
                          ]),
                    ),
                  ),
                  if (_userCodBlocked) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              size: 13, color: AppColors.danger),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(context.s.codBlockedForAccount,
                                style: const TextStyle(
                                    fontSize: 11.5, color: AppColors.danger)),
                          ),
                        ],
                      ),
                    ),
                  ] else if (codValueExceeded || codItemsExceeded || campaignNoCod != null) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              size: 13, color: AppColors.danger),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              campaignNoCod != null && !codValueExceeded && !codItemsExceeded
                                  ? context.tr(
                                      'الدفع عند الاستلام غير متاح لمنتجات ${campaignNoCod.nameAr.isNotEmpty ? campaignNoCod.nameAr : 'الحملة'}',
                                      'Cash on delivery is not available for ${campaignNoCod.nameEn.isNotEmpty ? campaignNoCod.nameEn : 'campaign'} products')
                                  : codValueExceeded
                                  ? context.tr(
                                      'الدفع عند الاستلام غير متاح — المجموع يتجاوز ${_codCap(codMax)} د.ل، ادفع إلكترونياً مسبقاً',
                                      'Cash on delivery is unavailable — total exceeds ${_codCap(codMax)} ${context.s.lydUnit}, please pay online in advance')
                                  : context.tr(
                                      'الدفع عند الاستلام غير متاح — الطلب يتجاوز 20 منتجاً',
                                      'Cash on delivery is unavailable — order exceeds 20 items'),
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.danger),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  // ── Order items (collapsible) ─────────────────────────
                  _SectionLabel(
                      context.s.productsCountN(effectiveItems.length)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () =>
                        setState(() => _itemsExpanded = !_itemsExpanded),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: _cardFill(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.col.border),
                      ),
                      child: Row(children: [
                        Expanded(
                            child: Text(
                                '${fmtPrice(effectiveSubtotal)} ${context.s.lydUnit}',
                                style: TextStyle(
                                    fontSize: 12.5, color: context.col.ink2))),
                        AnimatedRotation(
                          turns: _itemsExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(Icons.keyboard_arrow_down_rounded,
                              size: 20, color: context.col.ink2),
                        ),
                      ]),
                    ),
                  ),
                  if (_itemsExpanded) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardFill(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.col.border),
                      ),
                      child: Column(
                        children: effectiveItems.map((item) {
                          final variationLabel = item.variation?.attributes
                              .map((a) => isAr ? a.valueAr : a.value)
                              .where((v) => v.isNotEmpty)
                              .join(' · ');
                          final maxQty = item.variation != null
                              ? item.variation!.stockQuantity
                              : (item.product.stockQuantity ?? 99);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CardThumbOr(
                                    productId: item.productId,
                                    name: isAr ? item.product.nameAr : item.product.name,
                                    size: 52,
                                    isCard: item.product.isCard,
                                    child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: item.image != null
                                        ? OptimizedNetworkImage(
                                            url: item.image!,
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                            memCacheWidth: 104,
                                            variantWidth: 400,
                                            error: _ImagePlaceholder(size: 52),
                                          )
                                        : _ImagePlaceholder(size: 52),
                                  )),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            isAr
                                                ? item.product.nameAr
                                                : item.product.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600)),
                                        if (variationLabel != null &&
                                            variationLabel.isNotEmpty)
                                          Text(variationLabel,
                                              style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: context.col.ink2)),
                                        const SizedBox(height: 6),
                                        Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              if (isReorder) ...[
                                                // Inline qty stepper for reorder mode
                                                Row(children: [
                                                  // At 1 the − is the trash; greyed when it is the last line.
                                                  _QtyBtn(
                                                    icon: item.quantity > 1
                                                        ? Icons.remove
                                                        : Icons.delete_outline_rounded,
                                                    enabled: item.quantity > 1 ||
                                                        (ref.read(reorderSessionProvider)?.items.length ?? 0) > 1,
                                                    onTap: () => item.quantity > 1
                                                        ? _updateReorderQty(item.key, item.quantity - 1)
                                                        : _removeReorderLine(item.key),
                                                  ),
                                                  Padding(
                                                    // 4 (was 10): each _QtyBtn now has 6pt of hit-area padding.
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 4),
                                                    child: Text(
                                                        '${item.quantity}',
                                                        style: const TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontFamily:
                                                                'PlusJakartaSans')),
                                                  ),
                                                  _QtyBtn(
                                                    icon: Icons.add,
                                                    enabled:
                                                        item.quantity < maxQty,
                                                    onTap: () =>
                                                        _updateReorderQty(
                                                            item.key,
                                                            item.quantity + 1),
                                                  ),
                                                ]),
                                              ] else ...[
                                                Text('× ${item.quantity}',
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        color: context.col.ink2,
                                                        fontFamily:
                                                            'PlusJakartaSans')),
                                              ],
                                              Text(
                                                  '${fmtPrice(item.total)} ${context.s.lydUnit}',
                                                  style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontFamily:
                                                          'PlusJakartaSans')),
                                            ]),
                                      ])),
                                ]),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),

                  // ── Deliveries of a split cart (phase 2) ──────────────
                  // Always the full cart's plan; a circle per delivery except on a reorder.
                  if (fullSplit != null) ...[
                    SplitDeliveriesCard(
                      plan: fullSplit,
                      items: isReorder ? reorderSession.items : ref.watch(cartProvider).items,
                      selectable: !isReorder,
                      off: _offDeliveries,
                      onToggle: _loading ? null : _toggleDelivery,
                      oldFees: splitChanged ? _changedCardFees : const {},
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Price summary ─────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardFill(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.col.border),
                    ),
                    child: Column(children: [
                      _SummaryRow(context.s.subtotalLabel,
                          '${fmtPrice(effectiveSubtotal)} ${context.s.lydUnit}',
                          ctx: context),
                      if (!isReorder && cart.discountAmount > 0)
                        // «بزنس مع باهي» (S8): a promoter's code reads «خصم 10% على طلبك الأول (كود NOOR25)».
                        _SummaryRow(_bizDiscountLabel(ref, cart.couponCode) ?? context.s.couponDiscount,
                            '− ${fmtPrice(cart.discountAmount)} ${context.s.lydUnit}',
                            color: AppColors.success, ctx: context),
                      // A delivery-only coupon discounts nothing, so it gets its own line
                      // instead of a "− 0" that reads like the code was ignored.
                      if (!isReorder &&
                          splitPlan == null &&
                          cart.discountAmount == 0 &&
                          cart.couponFreeShipping)
                        _SummaryRow(context.s.couponDiscount,
                            context.s.freeDeliveryOffer,
                            color: AppColors.success, ctx: context),
                      // Blank, not zero, until the city's rate is loaded — zero reads as
                      // free delivery. The total is unknowable for the same reason.
                      if (!cardsOnlyOrder)
                      _SummaryRow(
                          splitPlan != null
                              ? _splitFeesLabel(context, splitPlan.deliveries.length)
                              : context.s.shippingCost,
                          !deliveryKnown
                              ? '—'
                              // A split cart's fees never read «مجاني» (Emad 2026-12-06).
                              : effectiveDeliveryFee == 0 && splitPlan == null
                                  ? context.s.freeText
                                  : '${fmtPrice(effectiveDeliveryFee)} ${context.s.lydUnit}',
                          color: deliveryKnown && effectiveDeliveryFee == 0 && splitPlan == null
                              ? AppColors.success
                              : null,
                          // State 3: the old fee struck out beside the new one.
                          valueWidget: splitChanged &&
                                  deliveryKnown &&
                                  _changedFeeRow != null &&
                                  (_changedFeeRow! - effectiveDeliveryFee).abs() > 0.0001
                              ? ChangedAmount(
                                  old: fmtPrice(_changedFeeRow!),
                                  now: '${fmtPrice(effectiveDeliveryFee)} ${context.s.lydUnit}',
                                  style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: context.col.ink0))
                              : null,
                          ctx: context),
                      Divider(height: 20, color: context.col.border),
                      _SummaryRow(
                          context.s.orderTotal,
                          deliveryKnown
                              ? '${fmtPrice(effectiveTotal)} ${context.s.lydUnit}'
                              : '—',
                          bold: true,
                          valueWidget: splitChanged &&
                                  deliveryKnown &&
                                  _changedTotal != null &&
                                  (_changedTotal! - effectiveTotal).abs() > 0.0001
                              ? HighlightedAmount(
                                  text: '${fmtPrice(effectiveTotal)} ${context.s.lydUnit}',
                                  style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: context.col.ink0))
                              : null,
                          ctx: context),
                    ]),
                  ),
                  // Cashback earned on this order
                  if ((isReorder ? effectiveSubtotal : cart.productSubtotal) >= config.cashbackMinOrder &&
                      cbRate > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.transparent
                            : AppColors.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.success
                                .withValues(alpha: isDark ? 0.45 : 0.35)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.stars_rounded,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                context.s.orderCashbackEarn(
                                    fmtPrice((isReorder ? effectiveSubtotal : cart.productSubtotal) * cbRate / 100),
                                    ((isReorder ? effectiveSubtotal : cart.productSubtotal) * cbRate / 10)
                                        .round()
                                        .clamp(1, 9999)
                                        .toString()),
                                style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontFamilyFallback: ['Tajawal'],
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success))),
                      ]),
                    ),
                  // Auto-applied offer strip (currently the second-order win-back)
                  if (!isReorder &&
                      autoOffer != null &&
                      cart.couponCode?.toUpperCase() ==
                          autoOffer.code.toUpperCase())
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.transparent
                            : AppColors.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.success
                                .withValues(alpha: isDark ? 0.45 : 0.35)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.check_circle_rounded,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                '✓ ${context.tr(autoOffer.appliedAr, autoOffer.appliedEn)}',
                                style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontFamilyFallback: ['Tajawal'],
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success))),
                      ]),
                    ),
                  const SizedBox(height: 24),

                  // ── Trust badges ───────────────────────────────────────
                  // Cards only: no delivery and no returns, so no «توصيل سريع» / «إرجاع واستبدال» (Emad 23 Dec).
                  if (!cart.items.every((i) => i.product.isCard)) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: _cardFill(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.col.border),
                    ),
                    child: const _TrustRow(),
                  ),
                  const SizedBox(height: 24),
                  ],

                  // ── Notes ─────────────────────────────────────────────
                  _SectionLabel(context.s.notesOptional),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: _cardFill(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.col.border),
                    ),
                    child: TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        filled: false,
                        hintText: context.s.notesHint,
                        hintStyle:
                            TextStyle(color: context.col.ink3, fontSize: 13.5),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom bar ────────────────────────────────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: context.col.surface,
              boxShadow: AppShadows.shadowPop,
            ),
            child: Column(children: [
              // The wallet paying for everything IS a payment method: this used to stay on
              // "choose a payment method" with nothing left to choose (baahy.com fixed the same
              // dead end earlier; the app never was).
              // Restricted account: the button stays visible but cannot place the order.
              if (orderingBlocked)
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    color: context.col.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.col.border),
                  ),
                  child: Center(
                    child: Text(context.s.placeOrder,
                        style: TextStyle(
                            fontFamily: 'Manrope',
                            fontFamilyFallback: const ['Tajawal'],
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.col.ink3)),
                  ),
                )
              else if (_paymentMethod.isEmpty && !walletCoversAll && !nothingDue)
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    color: context.col.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.col.border),
                  ),
                  child: Center(
                    child: Text(
                        context.tr('اختر طريقة الدفع', 'Select payment method'),
                        style: TextStyle(
                            fontFamily: 'Manrope',
                            fontFamilyFallback: ['Tajawal'],
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.col.ink3)),
                  ),
                )
              else
                GestureDetector(
                  onTap: _loading ? null : _placeOrder,
                  child: Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_loading)
                          const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white))
                        else
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            // Prepaid cards only (board 2): «ادفع 30 د.ل» with a lock.
                            if (cardsOnlyOrder) ...[
                              const Icon(Icons.lock_outline_rounded, size: 16, color: Colors.white),
                              const SizedBox(width: 6),
                            ],
                            Text(cardsOnlyOrder
                                    ? context.tr('ادفع ${fmtPrice(amountDue)} د.ل', 'Pay ${fmtPrice(amountDue)} LD')
                                    : context.s.placeOrder,
                                style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontFamilyFallback: ['Tajawal'],
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ]),
                        if (!_loading && !cardsOnlyOrder)
                          PositionedDirectional(
                            end: 16,
                            // What is still to pay after the wallet (as baahy.com shows), and no
                            // figure at all while delivery is unknown.
                            child: Text(
                                deliveryKnown
                                    ? '${fmtPrice(amountDue)} ${context.s.lydUnit}'
                                    : '—',
                                style: const TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                          ),
                      ],
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ── Payment picker bottom sheet ───────────────────────────────────────────────

class _PaymentSheet extends StatefulWidget {
  final bool initialUseWallet;
  final String initialWalletAmount;
  final String initialPaymentMethod;
  final double walletBalance;
  final bool walletLoading;
  final double cartTotal;
  final bool codAllowed;
  /// Why COD is missing, when it is the customer's account rather than the city.
  final String? codNote;
  final List methods;
  /// Methods shown but not selectable, with the reason in place of their description (prepaid cards).
  final Map<String, String> disabledMethods;
  final VoidCallback onTopUp;
  final void Function(bool useWallet, String walletAmount, String paymentMethod)
      onConfirm;

  /// Non-null when an offer on this order can't be combined with wallet credit — the text
  /// is the server's explanation, shown on the disabled card.
  final String? walletBlockedNote;

  const _PaymentSheet({
    this.walletBlockedNote,
    required this.initialUseWallet,
    required this.initialWalletAmount,
    required this.initialPaymentMethod,
    required this.walletBalance,
    required this.walletLoading,
    required this.cartTotal,
    required this.codAllowed,
    this.codNote,
    required this.methods,
    this.disabledMethods = const {},
    required this.onTopUp,
    required this.onConfirm,
  });

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

/// Wallet amount text: whole dinars stay whole, fractions keep 2 decimals (rounding 45.50 down to 45
/// used to leave a remainder that forced a second payment method for a few piastres).
String _fmtAmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// The cash-on-delivery cap as shown to the customer: whole dinars with a thousands comma (2,000).
String _codCap(double v) => v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class _PaymentSheetState extends State<_PaymentSheet> {
  late bool _useWallet;
  late String _paymentMethod;
  late final TextEditingController _walletAmountCtrl;

  @override
  void initState() {
    super.initState();
    _useWallet = widget.initialUseWallet && widget.walletBlockedNote == null;
    _paymentMethod = widget.initialPaymentMethod;
    _walletAmountCtrl = TextEditingController(text: widget.initialWalletAmount);
  }

  @override
  void dispose() {
    _walletAmountCtrl.dispose();
    super.dispose();
  }

  void _onAmountChanged(String val) {
    final parsed = double.tryParse(val) ?? 0.0;
    final maxUse = widget.walletBalance < widget.cartTotal
        ? widget.walletBalance
        : widget.cartTotal;
    if (parsed > maxUse && maxUse > 0) {
      final clamped = _fmtAmt(maxUse);
      _walletAmountCtrl.value = TextEditingValue(
        text: clamped,
        selection: TextSelection.collapsed(offset: clamped.length),
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accent(context);
    final walletBlocked = widget.walletBlockedNote != null;
    final walletActive =
        _useWallet && widget.walletBalance > 0 && !walletBlocked;
    final maxWalletUse = walletActive
        ? (widget.walletBalance < widget.cartTotal
            ? widget.walletBalance
            : widget.cartTotal)
        : 0.0;
    final parsedAmount = double.tryParse(_walletAmountCtrl.text) ?? 0.0;
    final walletDeduct =
        walletActive ? parsedAmount.clamp(0.0, maxWalletUse) : 0.0;
    final walletCoversAll = walletDeduct >= widget.cartTotal;
    final amountDue =
        (widget.cartTotal - walletDeduct).clamp(0.0, widget.cartTotal);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            16, 8, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: context.col.border,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 16),
          Text(context.s.paymentMethod,
              style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontFamilyFallback: ['Tajawal'],
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),

          if (!widget.codAllowed) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.warn.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: AppColors.warn.withValues(alpha: 0.4)),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline_rounded,
                    size: 15, color: AppColors.warn),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(widget.codNote ?? context.s.codTripiliOnly,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.warn, height: 1.4))),
              ]),
            ),
          ],

          // Wallet card
          GestureDetector(
            onTap: widget.walletBalance > 0 && !walletBlocked
                ? () {
                    final enabling = !_useWallet;
                    if (enabling) {
                      final maxUse = widget.walletBalance < widget.cartTotal
                          ? widget.walletBalance
                          : widget.cartTotal;
                      _walletAmountCtrl.text = _fmtAmt(maxUse);
                    }
                    setState(() => _useWallet = enabling);
                  }
                : null,
            child: Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: _cardFill(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.col.border),
              ),
              child: Row(children: [
                Opacity(
                    opacity: walletBlocked ? 0.4 : 1,
                    child: _RadioDot(selected: walletActive)),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(context.s.walletTitle,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: walletBlocked ? context.col.ink3 : null)),
                      const SizedBox(height: 2),
                      if (walletBlocked)
                        Text(widget.walletBlockedNote!,
                            style: TextStyle(
                                fontSize: 11.5,
                                height: 1.45,
                                color: context.col.ink3))
                      else if (widget.walletLoading)
                        Text(context.s.loading,
                            style: TextStyle(
                                fontSize: 11.5, color: context.col.ink3))
                      else
                        Text(
                            widget.walletBalance > 0
                                ? context.s.walletBalanceLabel(
                                    fmtPrice(widget.walletBalance))
                                : context.s.walletEmpty,
                            style: TextStyle(
                                fontSize: 11.5,
                                color: widget.walletBalance > 0
                                    ? AppColors.success
                                    : context.col.ink3)),
                    ])),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onTopUp,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.col.borderStrong),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.add, size: 10, color: context.col.ink2),
                      const SizedBox(width: 2),
                      Text(context.s.topUpShort,
                          style: TextStyle(
                              fontFamily: 'Manrope',
                              fontFamilyFallback: ['Tajawal'],
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: context.col.ink2)),
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _softFill(context),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        isDark ? Border.all(color: context.col.border) : null,
                  ),
                  child: Image.asset('assets/images/payment/wallet_pay.png',
                      fit: BoxFit.contain),
                ),
              ]),
            ),
          ),

          // Combined amount input + live summary (no outline)
          if (walletActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.transparent : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(context.tr('استخدم', 'Use'),
                          style: TextStyle(
                              fontFamily: 'Manrope',
                              fontFamilyFallback: ['Tajawal'],
                              fontSize: 12,
                              color: context.col.ink2,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _walletAmountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textDirection: TextDirection.ltr,
                          onChanged: _onAmountChanged,
                          style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 16,
                              fontWeight: FontWeight.w700),
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle: TextStyle(color: context.col.ink4),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 6),
                          ),
                        ),
                      ),
                      Text('/ ${fmtPrice(maxWalletUse)} ${context.s.lydUnit}',
                          style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 11.5,
                              color: context.col.ink3,
                              fontWeight: FontWeight.w500)),
                    ]),
                    if (walletDeduct > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                          walletCoversAll
                              ? context.s
                                  .walletCoversAll(fmtPrice(walletDeduct))
                              : context.s.walletPartial(
                                  fmtPrice(walletDeduct), fmtPrice(amountDue)),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: walletCoversAll
                                  ? AppColors.success
                                  : accent)),
                    ] else ...[
                      const SizedBox(height: 4),
                      Text(
                          context.tr('أدخل مبلغاً للخصم من محفظتك',
                              'Enter an amount to deduct from your wallet'),
                          style: TextStyle(
                              fontSize: 11.5, color: context.col.ink4)),
                    ],
                  ]),
            ),
          ],

          if (!walletCoversAll) ...[
            ...widget.methods.map((m) => GestureDetector(
                  onTap: widget.disabledMethods.containsKey(m.id)
                      ? null
                      : () => setState(() => _paymentMethod = m.id),
                  child: Opacity(
                    opacity: widget.disabledMethods.containsKey(m.id) ? 0.45 : 1,
                    child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardFill(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.col.border),
                    ),
                    child: Row(children: [
                      _RadioDot(selected: _paymentMethod == m.id),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                context.isAr
                                    ? m.labelAr
                                    : (m.labelEn.isNotEmpty
                                        ? m.labelEn
                                        : m.labelAr),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            Text(
                                widget.disabledMethods[m.id] ?? (context.isAr
                                    ? (m.descriptionAr.isNotEmpty
                                        ? m.descriptionAr
                                        : (m.fee > 0
                                            ? context.s
                                                .serviceFeeN(fmtPrice(m.fee))
                                            : context.s.noFees))
                                    : (m.descriptionEn.isNotEmpty
                                        ? m.descriptionEn
                                        : (m.fee > 0
                                            ? context.s
                                                .serviceFeeN(fmtPrice(m.fee))
                                            : context.s.noFees))),
                                style: TextStyle(
                                    fontSize: 11.5, color: context.col.ink2)),
                          ])),
                      const SizedBox(width: 10),
                      Builder(builder: (_) {
                        final iconPath = _paymentIconPath(m.id);
                        final fallback = iconPath != null
                            ? Image.asset(iconPath, fit: BoxFit.contain)
                            : Icon(Icons.credit_card_outlined,
                                size: 18, color: context.col.ink3);
                        return Container(
                          width: 40,
                          height: 40,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _softFill(context),
                            borderRadius: BorderRadius.circular(12),
                            border: isDark
                                ? Border.all(color: context.col.border)
                                : null,
                          ),
                          child: m.iconUrl != null
                              ? Image.network(m.iconUrl!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => fallback)
                              : fallback,
                        );
                      }),
                    ]),
                  ),
                  ),
                )),
            // Unpaid transfers are cancelled after 60 minutes (backend orders:cancel-unpaid-transfers,
            // Emad 2026-11-01).
            if (_paymentMethod == 'lypay')
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0x1FF59E0B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0x66F59E0B)),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.schedule_outlined, size: 18, color: Color(0xFFB45309)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    context.tr('يجب تحويل المبلغ خلال 60 دقيقة، وإلا سيُلغى الطلب تلقائياً من النظام.',
                        'The payment must be transferred within 60 minutes, otherwise the order will be cancelled automatically by the system.'),
                    style: TextStyle(fontSize: 12.5, height: 1.5, fontWeight: FontWeight.w600,
                        color: context.isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E)))),
                ]),
              ),
          ],

          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => widget.onConfirm(
                  _useWallet, _walletAmountCtrl.text, _paymentMethod),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(context.tr('تأكيد', 'Confirm'),
                  style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontFamilyFallback: ['Tajawal'],
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Address picker bottom sheet ───────────────────────────────────────────────

class _AddressSheet extends StatelessWidget {
  final List<Map<String, dynamic>> addresses;
  final Map<String, dynamic>? selected;
  final void Function(Map<String, dynamic>) onSelect;
  final VoidCallback onAddNew;
  const _AddressSheet(
      {required this.addresses,
      required this.selected,
      required this.onSelect,
      required this.onAddNew});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        // Cap at 80% of the screen; the address list scrolls inside it.
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: context.col.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Text(context.s.shippingAddr,
                style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontFamilyFallback: ['Tajawal'],
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Flexible(
                child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: addresses.map((addr) {
                final isSelected = selected?['id'] == addr['id'];
                return GestureDetector(
                  onTap: () => onSelect(addr),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardFill(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: isSelected
                              ? _selBorder(context)
                              : context.col.border,
                          width: isSelected ? 1.5 : 1),
                    ),
                    child: Row(children: [
                      _RadioDot(selected: isSelected),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                context.s.translateAddrLabel(
                                    addr['label'] as String? ?? ''),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(
                                [
                                  context.s.translateCity(
                                      addr['city']?.toString() ?? ''),
                                  addr['address']?.toString() ?? '',
                                  if ((addr['phone'] as String?)?.isNotEmpty ==
                                      true)
                                    _fmtPhone(addr['phone'].toString()),
                                ].where((v) => v.isNotEmpty).join('  ·  '),
                                style: TextStyle(
                                    fontSize: 12.5, color: context.col.ink2)),
                          ])),
                    ]),
                  ),
                );
              }).toList(),
            )),
            OutlinedButton.icon(
              onPressed: onAddNew,
              icon: const Icon(Icons.add, size: 16),
              label: Text(context.s.addNewAddress),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
                side: BorderSide(color: context.col.border),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}

// ── Trust badges row ──────────────────────────────────────────────────────────

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    final greyIcon = context.col.ink0;
    final greyBorder = context.col.ink2;
    final items = [
      (Icons.verified_outlined, context.s.trustAuthentic),
      (Icons.local_shipping_outlined, context.s.trustDelivery),
      (Icons.workspace_premium_outlined, context.s.trustWarranty),
      (Icons.replay_rounded, context.s.trustReturn),
    ];
    return Row(
      children: items
          .map((item) => Expanded(
                child: Column(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.transparent,
                      border: Border.all(color: greyBorder),
                    ),
                    child: Icon(item.$1, size: 17, color: greyIcon),
                  ),
                  const SizedBox(height: 6),
                  Text(item.$2,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                          fontFamily: 'Manrope',
                          fontFamilyFallback: ['Tajawal'],
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: context.col.ink2)),
                ]),
              ))
          .toList(),
    );
  }
}

// ── Shared small widgets ──────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700));
}

class _RadioDot extends StatelessWidget {
  final bool selected;
  const _RadioDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accent(context);
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: selected
            ? null
            : Border.all(color: context.col.borderStrong, width: 1.5),
        color: selected ? accent : Colors.transparent,
      ),
      child: selected
          ? Center(
              child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? Colors.black87 : Colors.white,
              ),
            ))
          : null,
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  final double size;
  const _ImagePlaceholder({this.size = 56});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        color: context.col.surfaceSoft,
        child: Icon(Icons.image_not_supported_outlined,
            size: size * 0.36, color: context.col.ink3),
      );
}

/// What one checkout orders: see _CheckoutScreenState._selection.
class _CheckoutSel {
  /// The full cart's split (the cards); null = no split block.
  final CartSplitPlan? fullPlan;
  /// The cart to price: the real cart, or a copy holding only the selected lines and their coupon.
  final CartState cart;
  /// The split sent with the order (cart_split + split_fees); null = one delivery, no cart_split.
  final CartSplitPlan? orderPlan;
  /// The /cart/deliveries question [orderPlan] answers; a 422 cart_split_changed replaces its plan.
  final CartSplitQuery? orderQuery;
  final CartSplitQuery? fullQuery;
  /// A delivery is unselected: [cart] holds only [orderedLines].
  final bool subset;
  final List<({int productId, int? variationId, int quantity})>? orderedLines;
  /// The selected lines' fee or coupon is not known yet: no total, no order.
  final bool pending;
  final CouponQuoteQuery? couponQuery;

  const _CheckoutSel({
    required this.fullPlan,
    required this.cart,
    required this.orderPlan,
    required this.orderQuery,
    required this.fullQuery,
    this.subset = false,
    this.orderedLines,
    this.pending = false,
    this.couponQuery,
  });
}

/// The delivery line of a split cart: «رسوم التوصيلين» / «رسوم التوصيلات الثلاثة».
String _splitFeesLabel(BuildContext context, int n) => n == 2
    ? context.tr('رسوم التوصيلين', 'Fees of the two deliveries')
    : n == 3
        ? context.tr('رسوم التوصيلات الثلاثة', 'Fees of the three deliveries')
        : context.tr('رسوم التوصيلات', 'Delivery fees');

Widget _SummaryRow(String label, String value,
        {Color? color, bool bold = false, Widget? valueWidget, required BuildContext ctx}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        // [valueWidget] replaces the plain value (cart split: a changed or highlighted amount).
        valueWidget ?? Text(value,
            style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color ?? ctx.col.ink0)),
      ]),
    );

// ── Collapsible section header ────────────────────────────────────────────────

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  const _QtyBtn(
      {required this.icon, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      // 40x40 hit area around the unchanged 28x28 visual.
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: enabled
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : context.col.surfaceSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon,
                size: 15,
                color: enabled ? AppColors.primary : context.col.ink4),
          ),
        ),
      ),
    );
  }
}

/// The summary label when the applied code is the promoter offer /coupons/welcome holds for her (S8).
String? _bizDiscountLabel(WidgetRef ref, String? applied) {
  final o = ref.watch(welcomeCouponProvider).valueOrNull;
  if (o == null || applied == null || !o.isBusiness) return null;
  if (o.code.toUpperCase() != applied.toUpperCase()) return null;
  return o.appliedAr.isNotEmpty ? o.appliedAr : null;
}


/// Prepaid cards only (board 2, 17 Dec 2026): in place of the address, why none is asked for.
class _CardsNoAddressNote extends StatelessWidget {
  const _CardsNoAddressNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: context.col.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.col.border),
    ),
    child: Row(children: [
      const Icon(Icons.bolt_rounded, size: 18, color: AppColors.teal700),
      const SizedBox(width: 8),
      Expanded(
        child: Text(context.tr('الكروت: لا عنوان ولا رسوم توصيل', 'Digital cards: no address and no delivery fee'),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.col.ink1,
            fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'])),
      ),
    ]),
  );
}

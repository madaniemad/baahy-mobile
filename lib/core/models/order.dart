import 'product.dart';

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0.0;
  return 0.0;
}

// Coerce anything (int, num, numeric string, null) to an int — legacy imported
// orders sometimes return ids/quantities as strings or null, which would throw
// when assigned to a non-nullable int field.
int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

class OrderStatusEntry {
  final String toStatus;
  final DateTime? createdAt;
  const OrderStatusEntry({required this.toStatus, this.createdAt});
  factory OrderStatusEntry.fromJson(Map<String, dynamic> j) => OrderStatusEntry(
    toStatus: j['to_status'] ?? '',
    createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at']) : null,
  );
}

class Order {
  final int id;
  final String orderNumber;
  final String status;
  final double total;
  final double subtotal;
  final double shippingCost;
  final double discount;
  /// Coupon value. Lives in its own column server-side and `discount` stays 0, so a breakdown
  /// that only reads `discount` does not add up to `total`.
  final double couponDiscount;
  /// Portion of this order already settled from the customer's wallet balance.
  final double walletAmount;
  final String? couponCode;
  final String paymentMethod;
  final String paymentStatus;
  final String? paymentSlip;
  final String? notes;
  final Map<String, dynamic>? shippingAddress;
  final List<OrderVendorGroup> vendorGroups;
  final List<OrderStatusEntry> statusHistory;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool returnEligible;
  /// A prepaid cards order: nothing is delivered, never returned or rated (Emad 23 Dec).
  final bool isVoucher;
  final DateTime? returnDeadline;
  /// What is still owed, computed by the server (`GET orders/{id}` only): it subtracts the wallet
  /// AND items refused at the door. Null on the list endpoint and on older servers.
  final double? amountDue;
  /// Value of the items refused at the door; `total` deliberately keeps the placed value.
  final double doorstepDeduction;
  /// Items refused at the door, with the quantity refused.
  final List<DoorstepRejectionLine> doorstepRejections;
  /// Baahy's own driver, only while he has picked the order up or is out delivering it
  /// (`GET orders/{id}` only; null for courier deliveries and before the trip starts).
  final DeliveryDriver? deliveryDriver;
  /// Lines the customer may still «حذف» herself (`GET orders/{id}` only): the server lists the
  /// ids of lines whose store has not confirmed them yet. Empty on the list endpoint and older servers.
  final Set<int> removableItemIds;
  /// Every line of the order is removable (removing the last one cancels the order).
  final bool removableAll;
  /// Cart split (2026-12-06): one checkout made into 2+ orders. All null when the checkout made
  /// one order (and on older servers). `checkoutParts > 1` = «التوصيلة {part} من {parts}».
  final String? checkoutRef;
  final int? checkoutPart;
  final int? checkoutParts;
  /// «بزنس مع باهي»: the product the order page's share prompt offers; null = none (a cards order, an excluded
  /// product; Emad 22 Dec). Older servers do not send it.
  final int? businessShareProductId;
  final bool businessShareKnown;
  /// Every order of the checkout, this one included (`GET orders/{id}` only, when split).
  final List<CheckoutOrderRef> checkoutOrders;

  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.total,
    required this.subtotal,
    required this.shippingCost,
    required this.discount,
    this.couponDiscount = 0,
    this.walletAmount = 0,
    this.couponCode,
    required this.paymentMethod,
    required this.paymentStatus,
    this.paymentSlip,
    this.notes,
    this.shippingAddress,
    required this.vendorGroups,
    this.statusHistory = const [],
    required this.createdAt,
    this.updatedAt,
    this.returnEligible = false,
    this.isVoucher = false,
    this.returnDeadline,
    this.amountDue,
    this.doorstepDeduction = 0,
    this.doorstepRejections = const [],
    this.deliveryDriver,
    this.removableItemIds = const {},
    this.removableAll = false,
    this.checkoutRef,
    this.checkoutPart,
    this.checkoutParts,
    this.businessShareProductId,
    this.businessShareKnown = false,
    this.checkoutOrders = const [],
  });

  /// This order is one of 2+ orders of one checkout.
  bool get isSplitPart => (checkoutParts ?? 0) > 1;

  List<OrderItem> get allItems =>
      vendorGroups.expand((g) => g.items).toList();

  factory Order.fromJson(Map<String, dynamic> j) {
    final vendorGroups = (j['vendor_groups'] as List?)
        ?.map((g) => OrderVendorGroup.fromJson(g)).toList() ?? <OrderVendorGroup>[];
    return Order._fromJson(j, vendorGroups);
  }

  factory Order._fromJson(Map<String, dynamic> j, List<OrderVendorGroup> vendorGroups) => Order(
    id: _i(j['id']),
    orderNumber: j['order_number'] ?? '#${j['id']}',
    status: j['status'] ?? 'pending',
    total: _d(j['total']),
    subtotal: _d(j['subtotal'] ?? 0),
    shippingCost: _d(j['shipping_cost'] ?? 0),
    discount: _d(j['discount'] ?? 0),
    couponDiscount: _d(j['coupon_discount'] ?? 0),
    walletAmount: _d(j['wallet_amount'] ?? 0),
    couponCode: j['coupon_code'],
    paymentMethod: j['payment_method'] ?? 'cash',
    paymentStatus: j['payment_status'] ?? 'pending',
    paymentSlip: j['payment_slip']?.toString(),
    notes: j['notes'],
    shippingAddress: j['shipping_address'] is Map
        ? Map<String, dynamic>.from(j['shipping_address'])
        : null,
    vendorGroups: vendorGroups,
    statusHistory: (j['status_history'] as List?)
        ?.map((e) => OrderStatusEntry.fromJson(e)).toList() ?? [],
    createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
    updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at']) : null,
    returnEligible: j['return_eligible'] == true,
    isVoucher: j['is_voucher'] == true || j['is_voucher'] == 1,
    returnDeadline: j['return_deadline'] != null ? DateTime.tryParse(j['return_deadline']) : null,
    amountDue: j['amount_due'] != null ? _d(j['amount_due']) : null,
    doorstepDeduction: _d(j['doorstep_deduction'] ?? 0),
    doorstepRejections: DoorstepRejectionLine.parseAll(j['doorstep_rejections'], j['items'], vendorGroups),
    deliveryDriver: DeliveryDriver.tryParse(j['delivery_driver']),
    removableItemIds: (j['removable_item_ids'] is List)
        ? (j['removable_item_ids'] as List).map((v) => _i(v, -1)).where((v) => v > 0).toSet()
        : const {},
    removableAll: j['removable_all'] == true,
    checkoutRef: j['checkout_ref']?.toString(),
    checkoutPart: j['checkout_part'] == null ? null : _i(j['checkout_part']),
    checkoutParts: j['checkout_parts'] == null ? null : _i(j['checkout_parts']),
    businessShareProductId: j['business_share_product_id'] == null ? null : _i(j['business_share_product_id']),
    businessShareKnown: j.containsKey('business_share_product_id'),
    checkoutOrders: (j['checkout_orders'] is List)
        ? (j['checkout_orders'] as List).whereType<Map>()
            .map((o) => CheckoutOrderRef.fromJson(Map<String, dynamic>.from(o)))
            .where((o) => o.id > 0).toList()
        : const [],
  );
}

/// One order of a split checkout, as `GET orders/{id}` lists them (`checkout_orders`).
class CheckoutOrderRef {
  final int id;
  final String orderNumber;
  final int? checkoutPart;
  final String status;
  final double total;
  /// Still owed after the wallet (server 2d934bb0); null from an older server.
  final double? amountDue;
  final String paymentMethod;
  const CheckoutOrderRef({
    required this.id,
    required this.orderNumber,
    this.checkoutPart,
    this.status = '',
    this.total = 0,
    this.amountDue,
    this.paymentMethod = '',
  });
  factory CheckoutOrderRef.fromJson(Map<String, dynamic> j) => CheckoutOrderRef(
    id: _i(j['id']),
    orderNumber: (j['order_number'] ?? '#${j['id']}').toString(),
    checkoutPart: j['checkout_part'] == null ? null : _i(j['checkout_part']),
    status: (j['status'] ?? '').toString(),
    total: _d(j['total']),
    amountDue: j['amount_due'] == null ? null : _d(j['amount_due']),
    paymentMethod: (j['payment_method'] ?? '').toString(),
  );
}

/// The driver bringing the order: first name and photo, and (from 2026-11-28) his phone for «اتصال» / «رسالة».
/// The server sends it only to the order's own customer, only while Baahy's driver has the order
/// (collected → out for delivery); never after delivery and never for Vanex.
class DeliveryDriver {
  final String name;
  final String? photoUrl;
  /// +2189XXXXXXXX, or null (older server, or not a Libyan mobile).
  final String? phone;
  /// car | motorcycle from his profile, or null.
  final String? vehicle;
  /// He has started her delivery (`out_for_delivery`): the live map is shown (GET orders/{id}/driver-live).
  final bool live;
  const DeliveryDriver({required this.name, this.photoUrl, this.phone, this.vehicle, this.live = false});

  static DeliveryDriver? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final name = (raw['name'] ?? '').toString().trim();
    if (name.isEmpty) return null;
    final photo = raw['photo_url']?.toString().trim();
    final phone = raw['phone']?.toString().trim();
    return DeliveryDriver(
      name: name,
      photoUrl: photo != null && photo.startsWith('http') ? photo : null,
      phone: phone != null && RegExp(r'^\+?\d{9,15}$').hasMatch(phone) ? phone : null,
      vehicle: raw['vehicle']?.toString(),
      live: raw['live'] == true,
    );
  }
}

/// One item refused at the door. The server sends `doorstep_rejections` keyed by order_item_id
/// (an object), or `[]` when there are none; the item's name is resolved from the order's lines.
class DoorstepRejectionLine {
  final int orderItemId;
  final int quantity;
  final String productName;
  final String productNameAr;
  final String? variationLabel;

  const DoorstepRejectionLine({
    required this.orderItemId,
    required this.quantity,
    required this.productName,
    required this.productNameAr,
    this.variationLabel,
  });

  static List<DoorstepRejectionLine> parseAll(
      dynamic raw, dynamic flatItems, List<OrderVendorGroup> groups) {
    final entries = raw is Map ? raw.values : (raw is List ? raw : const []);
    if (entries.isEmpty) return const [];
    // The flat `items` list carries every line, including ones hidden from the vendor groups.
    final byId = <int, OrderItem>{};
    for (final g in groups) {
      for (final it in g.items) {
        byId[it.id] = it;
      }
    }
    if (flatItems is List) {
      for (final r in flatItems) {
        if (r is! Map) continue;
        try {
          final it = OrderItem.fromJson(Map<String, dynamic>.from(r));
          byId.putIfAbsent(it.id, () => it);
        } catch (_) {}
      }
    }
    final out = <DoorstepRejectionLine>[];
    for (final e in entries) {
      if (e is! Map) continue;
      final itemId = _i(e['order_item_id']);
      final qty = _i(e['qty_rejected']);
      if (qty <= 0) continue;
      final item = byId[itemId];
      out.add(DoorstepRejectionLine(
        orderItemId: itemId,
        quantity: qty,
        productName: item?.productName ?? '',
        productNameAr: item?.productNameAr ?? '',
        variationLabel: item?.variationLabel,
      ));
    }
    return out;
  }
}

class OrderVendorGroup {
  final Vendor vendor;
  final List<OrderItem> items;
  final String status;
  final String? trackingNumber;

  const OrderVendorGroup({
    required this.vendor,
    required this.items,
    required this.status,
    this.trackingNumber,
  });

  factory OrderVendorGroup.fromJson(Map<String, dynamic> j) => OrderVendorGroup(
    // A deleted/unlinked vendor comes back as null — fall back to a placeholder so it
    // doesn't crash the whole orders / tracking screen.
    vendor: j['vendor'] != null
        ? Vendor.fromJson(Map<String, dynamic>.from(j['vendor'] as Map))
        : const Vendor(id: 0, storeName: '', storeNameAr: ''),
    items: (j['items'] as List?)
        ?.map((i) => OrderItem.fromJson(i)).toList() ?? [],
    status: j['status'] ?? 'pending',
    trackingNumber: j['tracking_number'],
  );
}

/// `order_items.personal_item`: true / false / null. The server may send it as a bool or as 0/1.
bool? parsePersonalItem(dynamic v) {
  if (v == true || v == 1 || v == '1') return true;
  if (v == false || v == 0 || v == '0') return false;
  return null;
}

class OrderItem {
  final int id;
  final int productId;
  final String productName;
  final String productNameAr;
  final String? productImage;
  final int? variationId;
  final String? variationLabel;
  final int quantity;
  final double price;
  final double total;
  /// Bought as a personal item (2026-11-19): no change-of-mind return, no exchange. Null on lines
  /// bought before the rule, while it is switched off, and on older APIs.
  final bool? personalItem;

  const OrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productNameAr,
    this.productImage,
    this.variationId,
    this.variationLabel,
    required this.quantity,
    required this.price,
    required this.total,
    this.personalItem,
  });

  factory OrderItem.fromJson(Map<String, dynamic> j) {
    final product = j['product'] as Map<String, dynamic>?;
    String? productImage = j['product_image'];
    if (productImage == null && product != null) {
      final raw = product['images'];
      if (raw is List && raw.isNotEmpty) {
        productImage = raw.first.toString();
      } else if (raw is String && raw.length > 2) {
        try {
          final stripped = raw.replaceAll('[', '').replaceAll(']', '').replaceAll('"', '').split(',');
          if (stripped.isNotEmpty) productImage = stripped.first.trim();
        } catch (_) {}
      }
    }
    return OrderItem(
      id: _i(j['id']),
      productId: _i(j['product_id']),
      productName: j['product_name'] ?? product?['name'] ?? '',
      productNameAr: j['product_name_ar'] ?? product?['name_ar'] ?? j['product_name'] ?? '',
      // The snapshot is stored absolute now, but a relative '/storage/…' path is still a valid
      // thing to receive (older rows, another writer) and is NOT a URL — handed to the image
      // widget as-is it just renders a placeholder on an order whose product is perfectly fine.
      productImage: Product.resolveImageUrl(productImage),
      variationId: (j['variation_id'] as num?)?.toInt(),
      variationLabel: j['variation_label'],
      quantity: _i(j['quantity'], 1),
      price: _d(j['price']),
      total: _d(j['total'] ?? j['subtotal'] ?? (_d(j['price']) * (j['quantity'] ?? 1))),
      personalItem: parsePersonalItem(j['personal_item']),
    );
  }
}

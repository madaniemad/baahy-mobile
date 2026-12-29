// Prepaid cards «الكروت» (boards approved 17 Dec 2026): the server's /cards, /my-cards and
// /orders/{id}/cards answers. While the department is off for this account (`enabled:false`) every entry
// point stays hidden, so this code ships dark. No provider / supplier name is ever shown to customers.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/order.dart';
import '../../core/models/product.dart';
import '../../core/providers/auth_provider.dart';

Dio get _dio => ApiClient.instance.dio;

/// Debug-only preview with made-up answers (`--dart-define=CARDS_DEMO=1`), so the screens can be checked
/// without the test account. Nothing is sent to the server for it; release builds ignore the flag.
const String _cardsDemoFlag = String.fromEnvironment('CARDS_DEMO');
const bool cardsDemoOn = kDebugMode && _cardsDemoFlag != '' && _cardsDemoFlag != '0';

// ── Models ────────────────────────────────────────────────────────────────────

/// Brand art, in the order of the tile fallback rule: card_art → colours (+ logo) → plain grey.
class CardArt {
  final String? cardArt, color, colorAlt, logo;
  const CardArt({this.cardArt, this.color, this.colorAlt, this.logo});

  static String? _s(dynamic v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  factory CardArt.fromJson(dynamic j) {
    if (j is! Map) return const CardArt();
    return CardArt(
        cardArt: _s(j['card_art']), color: _s(j['color']), colorAlt: _s(j['color_alt']), logo: _s(j['logo']));
  }
}

class CardBrand {
  final int productId;
  final String name, nameEn;
  final CardArt art;
  final String? group;
  final double fromPrice;
  final bool inStock;
  const CardBrand({
    required this.productId,
    required this.name,
    required this.nameEn,
    required this.art,
    this.group,
    this.fromPrice = 0,
    this.inStock = true,
  });

  String label(bool isAr) => isAr || nameEn.isEmpty ? name : nameEn;

  factory CardBrand.fromJson(Map j) => CardBrand(
        productId: (j['product_id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        nameEn: '${j['name_en'] ?? j['name'] ?? ''}',
        art: CardArt.fromJson(j['art']),
        group: j['group']?.toString(),
        fromPrice: (j['from_price'] as num?)?.toDouble() ?? 0,
        inStock: j['in_stock'] != false,
      );
}

class CardTab {
  final String key, title, titleEn;
  const CardTab(this.key, this.title, this.titleEn);
}

class CardsCatalog {
  final bool enabled;
  final List<CardTab> tabs;
  final List<CardBrand> brands;
  final List<int> popular;
  /// The «الكروت» tile's picture on the categories page (the department category's image in the admin), or null.
  final String? tileImage;
  /// The cards store (Solo Card): its store page shows the card types, not a product grid (Emad 21 Dec 2026).
  final int? vendorId;
  const CardsCatalog(
      {this.enabled = false,
      this.tabs = const [],
      this.brands = const [],
      this.popular = const [],
      this.tileImage,
      this.vendorId});

  factory CardsCatalog.fromJson(Map j) => CardsCatalog(
        enabled: j['enabled'] == true,
        tabs: [
          for (final t in (j['tabs'] as List? ?? const []))
            if (t is Map) CardTab('${t['key']}', '${t['title'] ?? ''}', '${t['title_en'] ?? t['title'] ?? ''}'),
        ],
        brands: [
          for (final b in (j['brands'] as List? ?? const []))
            if (b is Map) CardBrand.fromJson(b)
        ],
        popular: [
          for (final p in (j['popular'] as List? ?? const []))
            if (p is num) p.toInt()
        ],
        tileImage: (j['tile_image'] is String && (j['tile_image'] as String).isNotEmpty) ? j['tile_image'] as String : null,        vendorId: j['vendor_id'] is num ? (j['vendor_id'] as num).toInt() : null,
      );
}

class CardValue {
  final int variationId;
  final double value, price;
  final bool inStock;
  /// The card's own face value when it is not in dinars («1$», «50 SAR»; international cards, 29 Dec 2026).
  final String? label;
  const CardValue({required this.variationId, required this.value, required this.price, required this.inStock, this.label});

  factory CardValue.fromJson(Map j) => CardValue(
        variationId: (j['variation_id'] as num).toInt(),
        value: (j['value'] as num?)?.toDouble() ?? 0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        inStock: j['in_stock'] == true,
        label: j['label'] is String && (j['label'] as String).trim().isNotEmpty ? (j['label'] as String).trim() : null,
      );
}

class CardDetail {
  final CardBrand brand;
  final String? subtitle;
  final List<CardValue> values;
  final int maxCards;
  final String? howToUse;
  final bool canDial;
  const CardDetail({
    required this.brand,
    this.subtitle,
    required this.values,
    this.maxCards = 10,
    this.howToUse,
    this.canDial = false,
  });

  factory CardDetail.fromJson(Map j) => CardDetail(
        brand: CardBrand.fromJson(j),
        subtitle: j['subtitle']?.toString(),
        values: [
          for (final v in (j['values'] as List? ?? const []))
            if (v is Map) CardValue.fromJson(v)
        ],
        maxCards: (j['max_cards'] as num?)?.toInt() ?? 10,
        howToUse: j['how_to_use']?.toString().trim(),
        canDial: j['can_dial'] == true,
      );
}

/// One card she bought. The code itself only comes from [CardsApi.reveal].
class CardRow {
  final int id;
  final int? orderId;
  final String status; // pending | reserved (issuing) | issued | failed | refunded
  final double value;
  /// Face value of an international card («1$»); null for dinar cards (the value is then the amount).
  final String? label;
  final bool used, canDial;
  final String? howToUse;
  final DateTime? boughtAt;
  final CardBrand? brand;
  const CardRow({
    required this.id,
    this.orderId,
    required this.status,
    required this.value,
    this.label,
    this.used = false,
    this.canDial = false,
    this.howToUse,
    this.boughtAt,
    this.brand,
  });

  bool get issuing => status == 'pending' || status == 'reserved';
  bool get issued => status == 'issued';
  bool get failed => status == 'failed' || status == 'refunded';

  CardRow withUsed(bool u) => CardRow(
        id: id,
        orderId: orderId,
        status: status,
        value: value,
        label: label,
        used: u,
        canDial: canDial,
        howToUse: howToUse,
        boughtAt: boughtAt,
        brand: brand,
      );

  factory CardRow.fromJson(Map j) => CardRow(
        id: (j['id'] as num).toInt(),
        orderId: (j['order_id'] as num?)?.toInt(),
        status: '${j['status'] ?? 'pending'}',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        label: j['label'] is String && (j['label'] as String).trim().isNotEmpty ? (j['label'] as String).trim() : null,
        used: j['used'] == true,
        canDial: j['can_dial'] == true,
        howToUse: j['how_to_use']?.toString().trim(),
        boughtAt: DateTime.tryParse('${j['bought_at'] ?? ''}')?.toLocal(),
        brand: j['brand'] is Map ? CardBrand.fromJson(j['brand'] as Map) : null,
      );
}

class OrderCards {
  final bool issuing;
  final List<CardRow> cards;
  const OrderCards({this.issuing = false, this.cards = const []});

  factory OrderCards.fromJson(Map j) => OrderCards(
        issuing: j['issuing'] == true,
        cards: [
          for (final c in (j['cards'] as List? ?? const []))
            if (c is Map) CardRow.fromJson(c)
        ],
      );
}

class CardSecret {
  final String code;
  final String? serial, dial;
  const CardSecret({required this.code, this.serial, this.dial});
}

// ── API ───────────────────────────────────────────────────────────────────────

class CardsApi {
  static Future<CardsCatalog> catalog() async {
    if (cardsDemoOn) return CardsCatalog.fromJson(_demoCatalog);
    // intl=1: this app shows a non-dinar card's face value, so the server may list international cards.
    final r = await _dio.get('/cards', queryParameters: {'intl': 1});
    return CardsCatalog.fromJson(r.data as Map);
  }

  static Future<CardDetail> detail(int productId) async {
    if (cardsDemoOn) {
      await Future.delayed(const Duration(milliseconds: 250));
      return CardDetail.fromJson(_demoDetail(productId));
    }
    final r = await _dio.get('/cards/$productId');
    return CardDetail.fromJson(r.data as Map);
  }

  static Future<({List<CardRow> rows, bool more})> mine(String filter, {int page = 1}) async {
    if (cardsDemoOn) {
      await Future.delayed(const Duration(milliseconds: 250));
      final all = _demoMine();
      final rows = switch (filter) {
        'used' => all.where((c) => c.used).toList(),
        'unused' => all.where((c) => !c.used && c.issued).toList(),
        _ => all,
      };
      return (rows: rows, more: false);
    }
    final r = await _dio.get('/my-cards', queryParameters: {'filter': filter, 'page': page});
    final d = r.data as Map;
    return (
      rows: [
        for (final c in (d['data'] as List? ?? const []))
          if (c is Map) CardRow.fromJson(c)
      ],
      more: d['has_more'] == true,
    );
  }

  static Future<OrderCards> forOrder(int orderId) async {
    if (cardsDemoOn) return _demoOrderCards(orderId);
    final r = await _dio.get('/orders/$orderId/cards');
    return OrderCards.fromJson(r.data as Map);
  }

  /// [show] = she asked to see it («إظهار الرمز»). Copy and recharge fetch it without showing it.
  static Future<CardSecret> reveal(int id, {bool show = false}) async {
    if (cardsDemoOn) {
      await Future.delayed(const Duration(milliseconds: 200));
      final code = _demoCodes[id % _demoCodes.length];
      return CardSecret(code: code, serial: 'LY-0093-${55120 + id % 10}', dial: '*121*$code#');
    }
    final r = await _dio.post('/my-cards/$id/reveal', data: show ? {'reveal': 1} : null);
    final d = r.data as Map;
    return CardSecret(code: '${d['code'] ?? ''}', serial: d['serial']?.toString(), dial: d['dial']?.toString());
  }

  static Future<bool> markUsed(int id, bool used) async {
    if (cardsDemoOn) {
      _demoUsed[id] = used;
      return used;
    }
    final r = await _dio.post('/my-cards/$id/used', data: {'used': used});
    return (r.data as Map)['used'] == true;
  }

  /// The order behind «بطاقاتك جاهزة»: its number and, on a mixed order, the products part.
  static Future<Order?> order(int orderId) async {
    if (cardsDemoOn) return _demoOrder(orderId);
    try {
      final r = await _dio.get('/orders/$orderId');
      return Order.fromJson(r.data['data'] as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// The product to put in the cart for one brand: the catalogue's own copy when it carries every value,
  /// else one built from the card answer (each value is a variation of the brand's product).
  static Future<Product> cartProduct(CardDetail d) async {
    if (!cardsDemoOn) {
      try {
        final r = await _dio.get('/products/${d.brand.productId}');
        final p = Product.fromJson(r.data['data'] as Map<String, dynamic>);
        final ids = p.variations.map((v) => v.id).toSet();
        // Flagged as a card so the cart keeps it out of delivery, fees and cash on delivery.
        if (d.values.every((v) => ids.contains(v.variationId))) return Product.fromJson({...p.toJson(), 'is_card': true});
      } catch (_) {}
    }
    return Product(
      isCard: true,
      id: d.brand.productId,
      name: d.brand.nameEn,
      nameAr: d.brand.name,
      price: d.values.isEmpty ? 0 : d.values.map((v) => v.price).reduce((a, b) => a < b ? a : b),
      inStock: d.values.any((v) => v.inStock),
      status: 'active',
      productType: 'variable',
      images: [if (d.brand.art.cardArt != null) d.brand.art.cardArt!],
      variations: [
        for (final v in d.values)
          ProductVariation(
            id: v.variationId,
            price: v.price,
            stockQuantity: v.inStock ? 99 : 0,
            inStock: v.inStock,
            attributes: [
              VariationAttribute(
                typeName: 'Value',
                typeNameAr: 'القيمة',
                value: v.label ?? '${cardAmount(v.value)} LD',
                valueAr: v.label ?? '${cardAmount(v.value)} د.ل',
              ),
            ],
          ),
      ],
    );
  }
}

String cardAmount(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2);

// ── Providers ─────────────────────────────────────────────────────────────────

/// The department and its brands. Re-read when she signs in or out (the test switch is per account).
/// Also re-read when the app comes back to the front (the server switch can change), and a minute after a failed
/// read (a blip at launch must not hide the department for the whole session; audit 17 Dec).
final cardsCatalogProvider = FutureProvider<CardsCatalog>((ref) async {
  ref.watch(authProvider.select((a) => a.isLoggedIn));
  final life = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(life.dispose);
  try {
    return await CardsApi.catalog();
  } catch (_) {
    final retry = Timer(const Duration(minutes: 1), ref.invalidateSelf);
    ref.onDispose(retry.cancel);
    return const CardsCatalog();
  }
});

/// False until the server says the department is on for her: every entry point hides on false.
final cardsEnabledProvider = Provider<bool>((ref) => ref.watch(cardsCatalogProvider).valueOrNull?.enabled ?? false);

final cardDetailProvider = FutureProvider.autoDispose.family<CardDetail, int>((ref, id) => CardsApi.detail(id));

/// The cards of one order for its details page. Empty list = no «البطاقات» section.
final orderCardsProvider = FutureProvider.autoDispose.family<OrderCards, int>((ref, id) async {
  try {
    return await CardsApi.forOrder(id);
  } catch (_) {
    return const OrderCards();
  }
});

// ── Demo fixtures (debug only) ────────────────────────────────────────────────

const _demoCodes = ['48291736054218', '73105528904603', '19284756301937', '55021938476120'];
final _demoUsed = <int, bool>{};
final _demoPolls = <int, int>{};

Map<String, dynamic> _b(int id, String name, String en, String group,
        {String? c1, String? c2, double from = 5, bool stock = true}) =>
    {
      'product_id': id,
      'name': name,
      'name_en': en,
      'art': {'card_art': null, 'color': c1, 'color_alt': c2, 'logo': null},
      'group': group,
      'from_price': from,
      'in_stock': stock,
    };

final _demoCatalog = <String, dynamic>{
  'enabled': true,
  'tabs': [
    {'key': 'telecom', 'title': 'اتصالات', 'title_en': 'Mobile'},
    {'key': 'internet', 'title': 'إنترنت', 'title_en': 'Internet'},
    {'key': 'education', 'title': 'تعليم ومنصات', 'title_en': 'Learning & apps'},
  ],
  'brands': [
    _b(9001, 'ليبيانا', 'Libyana', 'telecom', c1: '#5B2A86', c2: '#8E3FB0', from: 3),
    _b(9002, 'المدار', 'Almadar', 'telecom', c1: '#E8622A', c2: '#F39A3D'),
    _b(9003, 'LTT', 'LTT', 'telecom'),
    _b(9004, 'هاتف ليبيا', 'Hatif Libya', 'telecom', c1: '#1C4E9A', c2: '#2F74D0'),
    _b(9005, 'ليبيانا 4G', 'Libyana 4G', 'telecom', c1: '#5B2A86'),
    _b(9006, 'المدار نت', 'Almadar Net', 'telecom'),
    _b(9011, 'Giga', 'Giga', 'internet', c1: '#101828', c2: '#3A4556'),
    _b(9012, 'Connect', 'Connect', 'internet'),
    _b(9013, 'أورنج ليبيا', 'Orange Libya', 'internet', c1: '#FF7900', c2: '#FFA040'),
    _b(9014, 'Speedly', 'Speedly', 'internet', c1: '#0E7BD6', c2: '#3C5BE0'),
    _b(9015, 'زاجل نت', 'Zajil Net', 'internet'),
    _b(9016, 'ليبيا ماكس', 'Libya Max', 'internet', c1: '#6D3FD6', c2: '#A160E8'),
    _b(9017, 'ليبيا تيليكوم نت', 'LT Net', 'internet'),
    _b(9018, 'Speedly Pro', 'Speedly Pro', 'internet', c1: '#0E7BD6'),
    _b(9019, 'Nova', 'Nova', 'internet', c1: '#C2185B', c2: '#E2457A'),
    _b(9021, 'منصة المعرفة', 'Maarifa', 'education', c1: '#B45309', c2: '#D97706'),
    _b(9022, 'Learnly', 'Learnly', 'education'),
  ],
  'popular': [9001, 9002, 9011],
};

Map<String, dynamic> _demoDetail(int id) {
  final b = (_demoCatalog['brands'] as List).cast<Map<String, dynamic>>().firstWhere(
        (x) => x['product_id'] == id,
        orElse: () => (_demoCatalog['brands'] as List).first as Map<String, dynamic>,
      );
  final tel = b['group'] == 'telecom';
  return {
    ...b,
    'subtitle': tel ? 'اتصالات' : (b['group'] == 'internet' ? 'إنترنت' : 'تعليم ومنصات'),
    'values': [
      for (final (i, v) in [3, 5, 10, 20, 40, 100].indexed)
        {'variation_id': id * 10 + i, 'value': v, 'price': v, 'in_stock': v != 40},
    ],
    'max_cards': 10,
    // How to USE the code (shown after purchase too): never a «pay» step (Emad 22 Dec).
    'how_to_use': tel
        ? 'اضغط «اشحن الآن»، أو اطلب كود الشحن وأدخل الكود.\nتصلك رسالة من ${b['name']} بإضافة الرصيد.'
        : 'أدخل الكود في صفحة الشحن لدى ${b['name']}.',
    'can_dial': tel,
  };
}

Map<String, dynamic> _brandJson(int id) {
  final b = (_demoCatalog['brands'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['product_id'] == id);
  return {'product_id': b['product_id'], 'name': b['name'], 'name_en': b['name_en'], 'art': b['art']};
}

CardRow _demoRow(int id, int order, int brand, double value, String status, {DateTime? at, bool used = false}) =>
    CardRow.fromJson({
      'id': id,
      'order_id': order,
      'status': status,
      'value': value,
      'used': _demoUsed[id] ?? used,
      'can_dial': brand < 9010,
      'how_to_use': _demoDetail(brand)['how_to_use'],
      'bought_at': (at ?? DateTime(2026, 12, 17, 14, 20)).toIso8601String(),
      'brand': _brandJson(brand),
    });

List<CardRow> _demoMine() => [
      _demoRow(1, 48213, 9001, 10, 'issued'),
      _demoRow(2, 48213, 9011, 10, 'issued'),
      _demoRow(3, 47790, 9002, 5, 'issued', at: DateTime(2026, 12, 9, 11, 5), used: true),
    ];

/// 48213: issues one card per poll · 48214: mixed order · 48215: one card failed · 48216: never finishes.
/// Any other id (the order page preview): two issued cards.
OrderCards _demoOrderCards(int orderId) {
  final n = (_demoPolls[orderId] = (_demoPolls[orderId] ?? 0) + 1);
  switch (orderId) {
    case 48213:
      final done = (n - 1).clamp(0, 3);
      final rows = [
        _demoRow(1, orderId, 9001, 10, done >= 1 ? 'issued' : 'pending'),
        _demoRow(2, orderId, 9001, 10, done >= 2 ? 'issued' : 'pending'),
        _demoRow(3, orderId, 9011, 10, done >= 3 ? 'issued' : 'pending'),
      ];
      return OrderCards(issuing: done < 3, cards: rows);
    case 48214:
      return OrderCards(cards: [_demoRow(1, orderId, 9001, 10, 'issued')]);
    case 48215:
      return OrderCards(cards: [
        _demoRow(1, orderId, 9001, 10, 'issued'),
        _demoRow(2, orderId, 9001, 10, 'issued'),
        _demoRow(3, orderId, 9011, 10, 'refunded'),
      ]);
    case 48216:
      return OrderCards(issuing: true, cards: [
        _demoRow(1, orderId, 9001, 10, 'issued'),
        _demoRow(2, orderId, 9001, 10, 'pending'),
        _demoRow(3, orderId, 9011, 10, 'pending'),
      ]);
    default:
      return OrderCards(cards: [
        _demoRow(1, orderId, 9001, 10, 'issued'),
        _demoRow(2, orderId, 9011, 10, 'issued'),
      ]);
  }
}

Order _demoOrder(int orderId) => Order.fromJson({
      'id': orderId,
      'order_number': '#$orderId',
      'status': 'processing',
      'total': 0,
      'vendor_groups': [
        if (orderId == 48214)
          {
            'vendor': {'id': 1, 'store_name': 'Baahy', 'store_name_ar': 'باهي'},
            'items': [
              {
                'id': 1,
                'product_id': 60074,
                'product_name': 'Adidas women sneakers',
                'product_name_ar': 'حذاء رياضي أديداس للنساء',
                'product_image': 'products/V344IH1684/1.webp',
                'quantity': 1,
                'price': 354,
                'total': 354,
              },
            ],
          },
      ],
    });

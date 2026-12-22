// «ابدأ متجرك الإلكتروني» (Track B, Emad 16 Dec 2026): her store on shopy.ly is run ONLY from here.
//
// The server's /reseller/* answers. Off for this account (admin switch business_reseller_enabled, testers in
// business_test_user_ids) → GET /reseller answers 403 and every entry point stays hidden.
// Her orders are final once paid (Emad 16 Dec): nothing here ever mentions returns.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product.dart' show Category;
import '../../core/providers/auth_provider.dart';
import '../../core/providers/home_provider.dart';
import 'business_api.dart' show bizCleanName, bizDemoOn, kBizDemo;

Dio get _dio => ApiClient.instance.dio;

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String? _s(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
Map _data(Response r) => ((r.data as Map)['data'] as Map?) ?? const {};

class RsShop {
  final bool live, suspended;
  final String? problem;
  const RsShop({this.live = false, this.suspended = false, this.problem});
  factory RsShop.fromJson(Map? j) => RsShop(live: j?['live'] == true, suspended: j?['suspended'] == true, problem: _s(j?['problem']));
}

class RsStore {
  final int id, defaultMarkup, slugChangesLeft, featuredMax;
  final String slug, name, color, url, status, theme;
  final String? logo, statusReason, city, fbLink, igLink, tiktokLink, tagline, about, whatsappPhone;
  final List<String> themes;
  final Map<String, String> pixels;
  final bool test;
  final RsShop shop;
  const RsStore(
      {required this.id,
      required this.defaultMarkup,
      required this.slugChangesLeft,
      required this.featuredMax,
      required this.slug,
      required this.name,
      required this.color,
      required this.url,
      required this.status,
      required this.theme,
      this.logo,
      this.statusReason,
      this.city,
      this.fbLink,
      this.igLink,
      this.tiktokLink,
      this.tagline,
      this.about,
      this.whatsappPhone,
      this.themes = const [],
      this.pixels = const {},
      this.test = false,
      this.shop = const RsShop()});
  factory RsStore.fromJson(Map j) => RsStore(
        id: _i(j['id']),
        defaultMarkup: _i(j['default_markup']),
        slugChangesLeft: _i(j['slug_changes_left']),
        featuredMax: j['featured_max'] == null ? 8 : _i(j['featured_max']),
        slug: '${j['slug'] ?? ''}',
        name: '${j['name'] ?? ''}',
        color: '${j['color'] ?? '#6D3FD6'}',
        url: '${j['url'] ?? ''}',
        status: '${j['status'] ?? 'applied'}',
        theme: '${j['theme'] ?? 'general'}',
        logo: _s(j['logo']),
        statusReason: _s(j['status_reason']),
        city: _s(j['city']),
        fbLink: _s(j['fb_link']),
        igLink: _s(j['ig_link']),
        tiktokLink: _s(j['tiktok_link']),
        tagline: _s(j['tagline']),
        about: _s(j['about']),
        whatsappPhone: _s(j['whatsapp_phone']),
        themes: ((j['themes'] as List?) ?? const []).map((e) => '$e').toList(),
        pixels: j['pixels'] is Map ? (j['pixels'] as Map).map((k, v) => MapEntry('$k', '$v')) : const {},
        test: j['test'] == true,
        shop: RsShop.fromJson(j['shop'] as Map?),
      );
  bool get active => status == 'active';
  bool get paused => status == 'paused';
  bool get applied => status == 'applied';
  bool get refused => status == 'refused';
}

class RsMe {
  final bool enabled;
  final RsStore? store;
  final String domain;
  final int maxMarkup, picks, orders, delivered, monthProfit, balance, pending, paidOut, bankMin, walletBonus;
  final List<String> colors;
  final String? suggestedSlug, ibanLast4;

  /// The saved account's holder, when the server sends it (`bank_holder`).
  final String? bankHolder;
  final bool hasBank;
  final num refusalRate;
  final int refusalWarn, refusalLimit, refusalOrders, refusalWindow;

  /// Counted orders before any refusal fee applies (server business_reseller_refusal_min).
  final int refusalMin;
  const RsMe(
      {required this.enabled,
      this.store,
      this.domain = 'shopy.ly',
      this.maxMarkup = 15,
      this.picks = 0,
      this.orders = 0,
      this.delivered = 0,
      this.monthProfit = 0,
      this.balance = 0,
      this.pending = 0,
      this.paidOut = 0,
      this.bankMin = 50,
      this.walletBonus = 20,
      this.colors = const [],
      this.suggestedSlug,
      this.ibanLast4,
      this.bankHolder,
      this.hasBank = false,
      this.refusalRate = 0,
      this.refusalWarn = 20,
      this.refusalLimit = 30,
      this.refusalOrders = 0,
      this.refusalWindow = 20,
      this.refusalMin = 5});
  static const off = RsMe(enabled: false);
  factory RsMe.fromJson(Map j) {
    final b = (j['balances'] as Map?) ?? const {};
    final r = (j['refusal'] as Map?) ?? const {};
    return RsMe(
      enabled: true,
      store: j['store'] is Map ? RsStore.fromJson(j['store'] as Map) : null,
      domain: '${j['domain'] ?? 'shopy.ly'}',
      maxMarkup: j['max_markup'] == null ? 15 : _i(j['max_markup']),
      picks: _i(j['picks']),
      orders: _i(j['orders']),
      delivered: _i(j['delivered']),
      monthProfit: _i(j['month_profit']),
      balance: _i(b['balance']),
      pending: _i(b['pending']),
      paidOut: _i(b['paid_out']),
      bankMin: j['bank_min'] == null ? 50 : _i(j['bank_min']),
      walletBonus: j['wallet_bonus'] == null ? 20 : _i(j['wallet_bonus']),
      colors: ((j['colors'] as List?) ?? const []).map((e) => '$e').toList(),
      suggestedSlug: _s(j['suggested_slug']),
      hasBank: j['has_bank'] == true,
      ibanLast4: _s(j['iban_last4']),
      bankHolder: _s(j['bank_holder']),
      refusalRate: (r['rate'] as num?) ?? 0,
      refusalWarn: r['warn_at'] == null ? 20 : _i(r['warn_at']),
      refusalLimit: r['limit'] == null ? 30 : _i(r['limit']),
      refusalWindow: r['window'] == null ? 20 : _i(r['window']),
      refusalOrders: _i(r['orders']),
      refusalMin: r['min'] == null ? 5 : _i(r['min']),
    );
  }
}

// ── Debug preview (`--dart-define=BIZ_DEMO=store` dashboard, `storeapply` the form): made-up data, nothing sent. ──
const _img = 'https://api.baahy.com/storage/products/';
final _demoPicks = [
  for (final (i, n, f, b, m) in [
    (67895, 'حقيبة لون اسبريسو Emporio Armani', '0aa6a8541f12bdcb', 1680, 10),
    (67894, 'حذاء Tommy Hilfiger', 'dda68fb043f33543', 1150, 15),
    (67892, 'حقيبة KARL LAGERFELD', '99c4ea05a701c0bc', 980, 10),
    (67889, 'حقيبة Valentino ذهبية', '17a20b50c9f322fb', 1100, 5),
  ])
    RsProduct(
        id: i,
        name: n,
        image: '$_img$f.webp',
        basePrice: b,
        markup: m,
        profit: (b * m / 100).round(),
        price: b + (b * m / 100).round(),
        ownMarkup: m != 10,
        featured: i == 67895),
];
// Demo catalogue for the add screen: real products, each with its department path (root, sub, leaf) so the
// department → sub-department → products cascade, filters and brand chips all have something to show.
final _demoCatalogue = [
  for (final (i, n, brand, base, was, image, cats) in [
    // Women's shoes first, in the approved board's order (17 Dec), so the demo reads like the board.
    (60074, 'حذاء رياضي أديداس للنساء', 'ADIDAS', 354, 506, 'https://api.baahy.com/storage/products/V344IH1684/1.webp', {1, 14, 15}),
    (297, 'حذاء كعب نسائي مدبب بحزام خلفي باللون البيج', 'Gazal', 160, 240,
        'https://images.baahy.com/wp-content/uploads/2025/07/16014534/WhatsApp-Image-2023-05-14-at-9.31.44-AM.jpeg', {1, 14, 18}),
    (9357, 'حذاء رياضي كونفرس للنساء', 'CONVERSE', 610, 0, 'https://api.baahy.com/storage/products/V344168816C/1.webp', {1, 14, 15}),
    (323, 'حذاء جري نسائي محبوك باللون الأزرق الفاتح', 'SHEIN', 144, 200,
        'https://images.baahy.com/wp-content/uploads/2025/07/19001156/1639999467648ad60f7f0e7132a98d924450c1c308.webp', {1, 14, 15}),
    (60280, 'حذاء رياضي أديداس للنساء', 'ADIDAS', 468, 671, 'https://api.baahy.com/storage/products/V344IH8210/1.webp', {1, 14, 15}),
    (5110, 'شبشب كونفرس للنساء', 'CONVERSE', 490, 0, 'https://api.baahy.com/storage/products/V344A13895C/1.webp', {1, 14, 20}),
    (322, 'حذاء رياضي نسائي محبوك بخطوط لامعة باللون الوردي', 'SHEIN', 128, 192,
        'https://images.baahy.com/wp-content/uploads/2025/07/19212221/1639046163ac7825c8cdc447e7de649924f2b655aa.webp', {1, 14, 15}),
    (686, 'عطر Balmain Extatic للنساء أو دو تواليت - 90 مل', 'Balmain', 280, 400,
        'https://images.baahy.com/wp-content/uploads/2022/06/07141001/71wRAqlOUL._AC_UF10001000_QL80_.jpg', {61, 62}),
    (491, 'معطف ترنش نسائي بحزام وأكمام مكشكشة باللون الكريمي', 'Jaga', 126, 264,
        'https://images.baahy.com/wp-content/uploads/2023/10/03231840/IMG_7313-e1730497132799.jpg', {1, 2, 9}),
    (640, 'سماعة رأس سلكية للألعاب مع ميكروفون باللونين الأسود والأحمر', 'Game Pro', 88, 150,
        'https://api.baahy.com/storage/fbb-photos/640-1.webp', {90, 101, 102}),
    (683, 'عطر Nina Ricci Luna Blossom للنساء أو دو تواليت - 80 مل', 'Nina Ricci', 304, 432,
        'https://images.baahy.com/wp-content/uploads/2022/06/25125057/NinaRicciLunaBlossomEauDeToiletteForWomen-80ml1.webp', {61, 62}),
    (776, 'سويت شيرت رجالي أسود برقبة مرتفعة', 'Mext', 112, 176,
        'https://images.baahy.com/wp-content/uploads/2022/03/01010912/20.png', {25, 26, 29}),
    (707, 'قميص نسائي طويل أبيض ووردي بحزام للربط', 'SHEIN', 128, 224,
        'https://images.baahy.com/wp-content/uploads/2022/04/10222646/1fb3d96a-549b-43a1-b94b-69328bc4a4b5-e1722085648369.png', {1, 2, 5}),
    (669, 'سماعة رأس لاسلكية بلوتوث قابلة للطي P47 - أزرق', 'ONIKUMA', 48, 88,
        'https://images.baahy.com/wp-content/uploads/2022/10/31211531/P47-Wireless-Bluetooth-Earphones-1-1.jpg', {90, 101, 102}),
    (691, 'عطر Porsche Design Palladium للرجال أو دو تواليت - 100 مل', 'Porsche Design', 288, 440,
        'https://images.baahy.com/wp-content/uploads/2022/06/25111146/porsche-palladium_1024x1024.webp', {61, 63}),
    (660, 'عطر Flower by Kenzo للنساء أو دو تواليت - 100 مل', 'Kenzo', 440, 592,
        'https://images.baahy.com/wp-content/uploads/2022/11/08134139/0-kenzo-flower-by-kenzo-edt-100ml402665.jpg', {61, 62}),
    (288, 'حذاء كعب نسائي مدبب بحزام خلفي وعقدة أمامية باللون الأخضر', 'Gazal', 144, 228,
        'https://images.baahy.com/wp-content/uploads/2025/07/16014640/WhatsApp-Image-2023-05-07-at-11.51.35-AM-1.jpeg', {1, 14, 18}),
    (671, 'هودي نسائي بطباعة عبارة FUN FACT باللون الأسود', 'SHEIN', 144, 224,
        'https://images.baahy.com/wp-content/uploads/2025/10/20221316/122-1.png', {1, 2, 6}),
    (593, "ماسكارا Glam's Brush to Build Ultra Curved للتكثيف والتقويس باللون الأسود", "Glam's", 32, 48,
        'https://images.baahy.com/wp-content/uploads/2023/06/17225400/AGXF33ljOuYaGYdx52EsE6IPNjwlp0Qqo2OdJ3VX.jpg', {64, 65, 66}),
    (62150, 'شاحن سيارة قوي ديو PD بمنفذي USB-C وUSB-A بقدرة 36 واط', 'Goui', 160, 0,
        'https://api.baahy.com/storage/products/GOUI-L179/803f1ce7462adb57.webp', {90, 95, 97}),
    (779, 'تي شيرت رجالي زيتوني واسع برقبة دائرية', 'OUTFIT', 76, 88,
        'https://images.baahy.com/wp-content/uploads/2022/03/09163551/LS2MCE2053-4-1.jpg', {25, 26, 201}),
    (602, "كونسيلر للعين والكونتور من Glam's Conceal It، درجة 274", "Glam's", 24, 40,
        'https://images.baahy.com/wp-content/uploads/2023/06/17224921/Concealer-Tube-274-8058647022284-1-scaled-1.jpg', {64, 65, 66}),
    for (final p in _demoPicks)
      (p.id, p.name, const {67895: 'Emporio Armani', 67894: 'Tommy Hilfiger', 67892: 'KARL LAGERFELD'}[p.id] ?? 'Valentino', p.basePrice!, 0, p.image!, {1, 21}),
  ])
    (
      cats: cats,
      p: RsProduct(
          id: i,
          name: n,
          image: image,
          brand: brand,
          basePrice: base,
          markup: 10,
          profit: (base / 10).round(),
          price: base + (base / 10).round(),
          compareAt: was > base ? was + (base / 10).round() : null,
          picked: i == 67895 || i == 322), // 322: a shoe already in her store, for «في متجرك»
    ),
];

({RsPage<RsProduct> page, List<String>? brands}) _demoCatalog(
    {String? search,
    required String collection,
    int? categoryId,
    int? minPrice,
    int? maxPrice,
    required bool onSale,
    required List<String> brands,
    required bool facets}) {
  final q = (search ?? '').trim().toLowerCase();
  final base = [
    for (final e in _demoCatalogue)
      if ((categoryId == null || e.cats.contains(categoryId)) &&
          (q.isEmpty || e.p.name.toLowerCase().contains(q) || (e.p.brand ?? '').toLowerCase().contains(q)) &&
          (minPrice == null || e.p.price >= minPrice) &&
          (maxPrice == null || e.p.price <= maxPrice) &&
          (!onSale || e.p.compareAt != null))
        e.p
  ];
  final wanted = brands.map((b) => b.toLowerCase()).toSet();
  final items = [for (final p in base) if (wanted.isEmpty || wanted.contains((p.brand ?? '').toLowerCase())) p];
  switch (collection) {
    case 'new':
      items.sort((a, b) => b.id.compareTo(a.id));
    case 'price_asc':
      items.sort((a, b) => a.price.compareTo(b.price));
    case 'price_desc':
      items.sort((a, b) => b.price.compareTo(a.price));
  }
  items.sort((a, b) => (a.picked ? 1 : 0).compareTo(b.picked ? 1 : 0)); // stable: what she sells goes last
  return (page: RsPage(items, 1, 1, items.length), brands: facets ? {for (final p in items) if (p.brand != null) p.brand!}.toList() : null);
}

RsMe _demoMe() => kBizDemo == 'storeapply'
    ? RsMe.fromJson({'store': null, 'suggested_slug': 'noor', 'colors': []})
    : RsMe.fromJson({
        'store': {
          'id': 19,
          'slug': 'noor',
          'name': 'متجر نور',
          'color': '#6D3FD6',
          'url': 'https://noor.shopy.ly',
          'status': 'active',
          'default_markup': 10,
          'theme': 'fashion',
          'themes': ['general', 'fashion', 'beauty', 'electronics', 'home', 'kids'],
          'slug_changes_left': 1,
          'featured_max': 8,
          'tagline': 'حقائب وأحذية أصلية',
          'ig_link': 'https://instagram.com/noor.store',
          'shop': {'live': true},
        },
        'picks': 4,
        'orders': 12,
        'delivered': 9,
        'month_profit': 286,
        'balances': {'balance': 214, 'pending': 72, 'paid_out': 150},
        'refusal': {'rate': 8, 'orders': 12, 'warn_at': 20, 'limit': 30},
        'colors': ['#6D3FD6', '#0E98A1', '#E2553F', '#13234A', '#D4A82E', '#1F8A5B', '#C2185B', '#37474F'],
      });
List<RsOrder> _demoOrders() {
  final now = DateTime.now();
  RsOrderItem it(int i) => RsOrderItem(i, _demoPicks[i % 4].name, _demoPicks[i % 4].image, 1, 1);
  return [
    RsOrder(
        id: 1,
        number: '113543101',
        shopOrderNumber: '1042',
        status: 'pending_confirmation',
        total: 1209,
        profit: 109,
        profitStatus: 'expected',
        paymentMethod: 'cash_on_delivery',
        customer: 'سارة',
        phone: '0912345678',
        city: 'طرابلس',
        date: now.subtract(const Duration(minutes: 25)),
        needsConfirm: true,
        confirmBy: now.add(const Duration(minutes: 155)),
        items: [it(2)]),
    RsOrder(
        id: 2,
        number: '113543090',
        shopOrderNumber: '1041',
        status: 'out_for_delivery',
        total: 1868,
        profit: 168,
        profitStatus: 'expected',
        paymentMethod: 'moamlat',
        customer: 'مريم',
        phone: '0923456789',
        city: 'طرابلس',
        date: now.subtract(const Duration(hours: 5)),
        items: [it(0)]),
    RsOrder(
        id: 3,
        number: '113543055',
        shopOrderNumber: '1040',
        status: 'delivered',
        total: 1343,
        profit: 173,
        profitStatus: 'pending',
        paymentMethod: 'cash_on_delivery',
        customer: 'هدى',
        phone: '0934567890',
        city: 'طرابلس',
        date: now.subtract(const Duration(days: 1)),
        items: [it(1)],
        issue: RsIssue(canReport: true, reportBy: now.add(const Duration(hours: 9)))),
    RsOrder(
        id: 4,
        number: '113542990',
        shopOrderNumber: '1039',
        status: 'delivered',
        total: 1100,
        profit: 55,
        profitStatus: 'ready',
        paymentMethod: 'cash_on_delivery',
        customer: 'أسماء',
        phone: '0945678901',
        city: 'جنزور',
        date: now.subtract(const Duration(days: 3)),
        items: [it(3)],
        issue: const RsIssue(requestId: 70, status: 'approved', replacementNumber: '113543088')),
  ];
}

/// Her store and numbers. Off, signed out or unreachable → [RsMe.off] (entry points check `enabled`).
final rsMeProvider = FutureProvider<RsMe>((ref) async {
  if (bizDemoOn && kBizDemo.startsWith('store')) return _demoMe();
  final signedIn = ref.watch(authProvider.select((a) => a.isLoggedIn));
  if (!signedIn) return _lastRsMe = RsMe.off;
  try {
    return _lastRsMe = RsMe.fromJson(_data(await _dio.get('/reseller')));
  } on DioException catch (e) {
    // Only the server saying no (off / not allowed) turns the store off. A blip, a timeout or a 429 after an action keeps
    // what she was looking at, instead of swapping the dashboard for «غير متاح حالياً» (audit 2026-12-16).
    final code = e.response?.statusCode;
    if (code == 401 || code == 403 || code == 404) return _lastRsMe = RsMe.off;
    // Nothing seen yet (first open offline): an error the store screen offers to retry, not «غير متاح» (audit 22 Dec).
    // The hub's entry points read valueOrNull, so they simply stay hidden meanwhile.
    if (_lastRsMe == null) rethrow;
    return _lastRsMe!;
  } catch (_) {
    if (_lastRsMe == null) rethrow;
    return _lastRsMe!;
  }
});
RsMe? _lastRsMe;

class RsProduct {
  final int id, price, profit, markup;
  final int? compareAt, basePrice;
  final String name;
  final String? image, brand, category;
  final bool inStock, hasSizes, ownMarkup, featured, picked;
  const RsProduct(
      {required this.id,
      required this.price,
      required this.profit,
      required this.markup,
      this.compareAt,
      this.basePrice,
      required this.name,
      this.image,
      this.brand,
      this.category,
      this.inStock = true,
      this.hasSizes = false,
      this.ownMarkup = false,
      this.featured = false,
      this.picked = false});
  factory RsProduct.fromJson(Map j) => RsProduct(
        id: _i(j['id']),
        price: _i(j['price']),
        profit: _i(j['profit']),
        markup: _i(j['markup']),
        compareAt: j['compare_at'] == null ? null : _i(j['compare_at']),
        basePrice: j['base_price'] == null ? null : _i(j['base_price']),
        name: bizCleanName('${j['name'] ?? ''}'),
        image: _s(j['image']),
        brand: _s(j['brand']),
        category: j['category'] is Map ? _s((j['category'] as Map)['name']) : null,
        inStock: j['in_stock'] != false,
        hasSizes: j['has_sizes'] == true,
        ownMarkup: j['own_markup'] == true,
        featured: j['featured'] == true,
        picked: j['picked'] == true,
      );
}

class RsPage<T> {
  final List<T> items;
  final int page, lastPage, total, unavailable;
  const RsPage(this.items, this.page, this.lastPage, this.total, [this.unavailable = 0]);
  bool get hasMore => page < lastPage;
}

class RsOrderItem {
  final int id, qty, returnable;
  final String name;
  final String? image;
  const RsOrderItem(this.id, this.name, this.image, this.qty, this.returnable);
}

/// Her exchange request for a wrong / faulty / damaged item (Emad 16 Dec: the only exception to «final sale»).
class RsIssue {
  final bool canReport;
  final DateTime? reportBy;
  final int? requestId;
  final String? status, reason, note, replacementNumber, replacementStatus;

  /// Why a request was refused, written for her (server `reason_text`). [note] is the staff record: older servers
  /// sent it in its place.
  final String? reasonText;
  const RsIssue(
      {this.canReport = false,
      this.reportBy,
      this.requestId,
      this.status,
      this.reason,
      this.note,
      this.reasonText,
      this.replacementNumber,
      this.replacementStatus});
  factory RsIssue.fromJson(Map? j) {
    final r = j?['request'] as Map?;
    final x = r?['replacement'] as Map?;
    return RsIssue(
      canReport: j?['can_report'] == true,
      reportBy: DateTime.tryParse('${j?['report_by'] ?? ''}')?.toLocal(),
      requestId: r == null ? null : _i(r['id']),
      status: _s(r?['status']),
      reason: _s(r?['reason']),
      note: _s(r?['note']),
      reasonText: _s(r?['reason_text']),
      replacementNumber: _s(x?['number']),
      replacementStatus: _s(x?['status']),
    );
  }
}

class RsOrder {
  final int id, total, profit;
  final String number, status, profitStatus, paymentMethod;
  final String? customer, phone, city, shopOrderNumber;
  final DateTime? date, confirmBy;
  final bool needsConfirm;
  final List<RsOrderItem> items;
  final RsIssue issue;
  const RsOrder(
      {this.issue = const RsIssue(),
      required this.id,
      required this.total,
      required this.profit,
      required this.number,
      required this.status,
      required this.profitStatus,
      required this.paymentMethod,
      this.customer,
      this.phone,
      this.city,
      this.shopOrderNumber,
      this.date,
      this.confirmBy,
      this.needsConfirm = false,
      this.items = const []});
  factory RsOrder.fromJson(Map j) => RsOrder(
        id: _i(j['id']),
        total: (j['total'] as num? ?? 0).round(),
        profit: _i(j['profit']),
        number: '${j['number'] ?? ''}',
        status: '${j['status'] ?? ''}',
        profitStatus: '${j['profit_status'] ?? 'expected'}',
        paymentMethod: '${j['payment_method'] ?? ''}',
        customer: _s(j['customer']),
        phone: _s(j['phone']),
        city: _s(j['city']),
        shopOrderNumber: _s(j['shop_order_number']),
        date: DateTime.tryParse('${j['date'] ?? ''}')?.toLocal(),
        confirmBy: DateTime.tryParse('${j['confirm_by'] ?? ''}')?.toLocal(),
        needsConfirm: j['needs_confirm'] == true,
        items: ((j['items'] as List?) ?? const []).map((e) {
          final m = e as Map;
          return RsOrderItem(_i(m['id']), bizCleanName('${m['name'] ?? ''}'), _s(m['image']), _i(m['qty']),
              m['returnable'] == null ? _i(m['qty']) : _i(m['returnable']));
        }).toList(),
        issue: RsIssue.fromJson(j['issue'] as Map?),
      );
}

RsPage<T> _page<T>(Response r, T Function(Map) f) {
  final m = r.data as Map;
  final meta = (m['meta'] as Map?) ?? const {};
  return RsPage(((m['data'] as List?) ?? const []).map((e) => f(e as Map)).toList(), _i(meta['page'] ?? 1), _i(meta['last_page'] ?? 1),
      _i(meta['total']), _i(meta['unavailable']));
}

class RsApi {
  static bool get _demo => bizDemoOn && kBizDemo.startsWith('store');

  static Future<({bool ok, String? message, String? url})> slugCheck(String slug) async {
    if (_demo) return (ok: slug.length >= 3, message: slug.length >= 3 ? null : 'قصير جداً', url: 'https://$slug.shopy.ly');
    final d = _data(await _dio.get('/reseller/slug-check', queryParameters: {'slug': slug}));
    return (ok: d['ok'] == true, message: _s(d['message']), url: _s(d['url']));
  }

  static Future<void> apply({required String name, required String slug, required String city, String? fb, String? ig}) =>
      _dio.post('/reseller/apply',
          data: {'name': name, 'slug': slug, 'city': city, if (fb != null) 'fb_link': fb, if (ig != null) 'ig_link': ig});

  /// Store design. [logoPath] uploads a new logo (multipart).
  static Future<RsStore> update(Map<String, dynamic> fields, {String? logoPath}) async {
    final Object body = logoPath == null
        ? fields
        : FormData.fromMap({
            ...fields.map((k, v) => MapEntry(k, v is bool ? (v ? '1' : '0') : v)),
            'logo': await MultipartFile.fromFile(logoPath),
          });
    return RsStore.fromJson(_data(await _dio.post('/reseller/store', data: body)));
  }

  static Future<RsPage<RsProduct>> picks({int page = 1, int perPage = 48}) async => _demo
      ? RsPage(_demoPicks, 1, 1, 4, 1)
      : _page(await _dio.get('/reseller/picks', queryParameters: {'page': page, 'per_page': perPage}), RsProduct.fromJson);

  /// Every pick, in her order (≤ 300), so she can drag them around.
  static Future<({List<RsProduct> items, int unavailable})> allPicks() async {
    final out = <RsProduct>[];
    var p = await picks();
    out.addAll(p.items);
    while (p.hasMore && out.length < 400) {
      p = await picks(page: p.page + 1);
      out.addAll(p.items);
    }
    return (items: out, unavailable: p.unavailable);
  }

  /// What she can add (GET /reseller/catalog, server 839d92c5). [categoryId] includes its sub-departments;
  /// [collection] best | new | price_asc | price_desc; [minPrice] / [maxPrice] are HER selling price (as the list
  /// shows it); [facets] asks for the brands of the current filters (≤ 40), returned in [brands].
  static Future<({RsPage<RsProduct> page, List<String>? brands})> catalog({
    int page = 1,
    String? search,
    String collection = 'best',
    int? categoryId,
    int? minPrice,
    int? maxPrice,
    bool onSale = false,
    List<String> brands = const [],
    bool facets = false,
  }) async {
    if (_demo) {
      return _demoCatalog(
          search: search,
          collection: collection,
          categoryId: categoryId,
          minPrice: minPrice,
          maxPrice: maxPrice,
          onSale: onSale,
          brands: brands,
          facets: facets);
    }
    final r = await _dio.get('/reseller/catalog', queryParameters: {
      'page': page,
      'per_page': 24,
      'collection': collection,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (categoryId != null) 'category_id': categoryId,
      if (minPrice != null) 'min_price': minPrice,
      if (maxPrice != null) 'max_price': maxPrice,
      if (onSale) 'on_sale': 1,
      if (brands.isNotEmpty) 'brands': brands.join(','),
      if (facets) 'facets': 1,
    });
    final b = (r.data as Map)['brands'];
    return (page: _page(r, RsProduct.fromJson), brands: b is List ? b.map((e) => '$e').where((e) => e.isNotEmpty).toList() : null);
  }

  static Future<int> addPicks(List<int> ids) async => _i(_data(await _dio.post('/reseller/picks', data: {'product_ids': ids}))['added']);

  /// [markup] null = follow the store-wide markup.
  static Future<void> setMarkup(int productId, int? markup) => _dio.post('/reseller/picks/$productId', data: {'markup': markup});

  static Future<void> remove(int productId) => _dio.delete('/reseller/picks/$productId');

  static Future<void> arrange({List<int>? order, List<int>? featured}) =>
      _dio.post('/reseller/picks/arrange', data: {if (order != null) 'order': order, if (featured != null) 'featured': featured});

  static Future<RsPage<RsOrder>> orders({int page = 1}) async =>
      _demo ? RsPage(_demoOrders(), 1, 1, 4) : _page(await _dio.get('/reseller/orders', queryParameters: {'page': page}), RsOrder.fromJson);

  static Future<void> confirm(int orderId) => _dio.post('/reseller/orders/$orderId/confirm');
  static Future<void> decline(int orderId) => _dio.post('/reseller/orders/$orderId/decline');

  /// Wrong / faulty / damaged item → exchange request (staff approve). [lines] = order item id → qty; 1–5 photos.
  static Future<void> reportIssue(int orderId,
      {required String reason, required String note, required Map<int, int> lines, required List<String> photos}) async {
    final form = FormData();
    form.fields
      ..add(MapEntry('reason_key', reason))
      ..add(MapEntry('description', note));
    var i = 0;
    lines.forEach((id, qty) {
      form.fields
        ..add(MapEntry('items[$i][order_item_id]', '$id'))
        ..add(MapEntry('items[$i][qty]', '$qty'));
      i++;
    });
    for (final p in photos) {
      form.files.add(MapEntry('images[]', await MultipartFile.fromFile(p)));
    }
    await _dio.post('/reseller/orders/$orderId/issue', data: form);
  }

  /// «حسابي المصرفي»: saves or changes her bank account without withdrawing (POST /business/bank, resellers and
  /// promoters alike). A wrong IBAN answers 422 with the reason in Arabic.
  static Future<void> saveBank({required String iban, required String holder, String? bank}) => _dio.post('/business/bank',
      data: {'iban': iban, 'holder': holder, if (bank != null && bank.isNotEmpty) 'bank': bank});

  static Future<void> withdraw({required String method, String? iban, String? holder, String? bank}) => _dio.post('/reseller/withdraw',
      data: {'method': method, if (iban != null) 'iban': iban, if (holder != null) 'holder': holder, if (bank != null) 'bank': bank});
}

/// The app's department tree: the same GET /categories the browse screen reads; the home screen's copy if it fails.
final rsCategoriesProvider = FutureProvider<List<Category>>((ref) async {
  try {
    final res = await _dio.get('/categories');
    final list = (((res.data as Map?)?['data'] as List?) ?? const [])
        .map((c) => Category.fromJson(Map<String, dynamic>.from(c as Map)))
        .toList();
    if (list.isNotEmpty) return list;
  } catch (_) {
    final cached = ref.read(homeProvider).categories;
    if (cached.isNotEmpty) return cached;
    rethrow;
  }
  return ref.read(homeProvider).categories;
});

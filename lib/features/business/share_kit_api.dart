// «بزنس مع باهي» share kit, stage 1 (boards kit-1…kit-7, approved by Emad 16 Dec 2026,
// ~/baahy Marketing/business-with-baahy-2026-12/share-kit/).
//
// «مختاراتي»: a promoter's named lists («قوائم», up to 10 products) and the categories, brands and stores she saved,
// and the data every post is drawn from (/business/kit). Posts never carry her reward («اربح», margin): nothing here
// reads them.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import 'business_api.dart';

Dio get _dio => ApiClient.instance.dio;

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String? _s(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
int _r(dynamic v) => v is num ? v.round() : (double.tryParse('${v ?? ''}') ?? 0).round();

/// One product as a post draws it: whole dinars, the old price only with a live sale price.
class KitProduct {
  final int id, price;
  final int? oldPrice;
  final String name;
  final String? image;
  final List<String> images;
  final bool available;
  const KitProduct(
      {required this.id,
      required this.price,
      this.oldPrice,
      required this.name,
      this.image,
      this.images = const [],
      this.available = true});
  factory KitProduct.fromJson(Map j) => KitProduct(
        id: _i(j['id']),
        price: _i(j['price']),
        oldPrice: j['old_price'] == null ? null : _i(j['old_price']),
        name: '${j['name'] ?? ''}'.trim(),
        image: _s(j['image']),
        images: ((j['images'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
        available: j['available'] != false,
      );
}

class KitList {
  final int id;
  final String name;
  final List<KitProduct> items;
  const KitList({required this.id, required this.name, required this.items});
  factory KitList.fromJson(Map j) => KitList(
        id: _i(j['id']),
        name: '${j['name'] ?? ''}',
        items: ((j['items'] as List?) ?? const []).map((e) => KitProduct.fromJson(e as Map)).toList(),
      );
  bool has(int productId) => items.any((p) => p.id == productId);
  List<KitProduct> get available => items.where((p) => p.available).toList();
}

/// A saved category / brand / store page.
class KitSaved {
  final int id;
  final String kind, ref, label;
  const KitSaved({required this.id, required this.kind, required this.ref, required this.label});
  factory KitSaved.fromJson(Map j) =>
      KitSaved(id: _i(j['id']), kind: '${j['kind'] ?? ''}', ref: '${j['ref'] ?? ''}', label: '${j['label'] ?? ''}');

  /// «قسم: عطور نسائية» (board kit-1 chips).
  String get chip => '${kitKindWord(kind)}: $label';
}

String kitKindWord(String kind) => switch (kind) { 'category' => 'قسم', 'brand' => 'علامة', 'store' => 'متجر', _ => '' };

class KitMine {
  final List<KitList> lists;
  final List<KitSaved> saved;
  final int maxItems;
  const KitMine({this.lists = const [], this.saved = const [], this.maxItems = 10});
  factory KitMine.fromJson(Map j) => KitMine(
        lists: ((j['lists'] as List?) ?? const []).map((e) => KitList.fromJson(e as Map)).toList(),
        saved: ((j['saved'] as List?) ?? const []).map((e) => KitSaved.fromJson(e as Map)).toList(),
        maxItems: j['max_items'] == null ? 10 : _i(j['max_items']),
      );
  KitSaved? savedPage(String kind, String ref) {
    for (final s in saved) {
      if (s.kind == kind && s.ref.toLowerCase() == ref.toLowerCase()) return s;
    }
    return null;
  }

  KitList? list(int id) {
    for (final l in lists) {
      if (l.id == id) return l;
    }
    return null;
  }
}

/// A live reduction for the «download Baahy» advert (kind 'app'): whole dinars, [pct] off.
class KitDeal {
  final int id, price, oldPrice, pct;
  final String? image;
  const KitDeal({required this.id, required this.price, required this.oldPrice, required this.pct, this.image});
  factory KitDeal.fromJson(Map j) {
    final price = _r(j['price']), old = _r(j['old_price']);
    final p = j['pct'] != null ? _r(j['pct']) : (old > 0 ? (100 * (1 - price / old)).round() : 0);
    return KitDeal(id: _i(j['id']), price: price, oldPrice: old, pct: p, image: _s(j['image']));
  }
  bool get valid => price > 0 && oldPrice > price;
}

/// A top-level department for the advert (kind 'app'), in app order.
class KitCat {
  final int id;
  final String name;
  final String? image;
  const KitCat({required this.id, required this.name, this.image});
  factory KitCat.fromJson(Map j) =>
      KitCat(id: _i(j['id']), name: '${j['name'] ?? j['name_ar'] ?? ''}'.trim(), image: _s(j['image']));
}

/// What one post is drawn from.
class KitData {
  final String kind, title, link, code, firstName;
  final String? ref, label, subtitle;
  final List<KitProduct> products;
  final List<String> hashtags;
  final num discount;

  /// Kind 'app' only: the advert's live reductions (up to 6, a different pick daily) and departments (up to 9).
  final List<KitDeal> deals;
  final List<KitCat> categories;

  /// The most the first-order discount takes off (39 د.ل today): every post says it (audit 16 Dec).
  final num discountCap;
  const KitData(
      {required this.kind,
      required this.title,
      required this.link,
      required this.code,
      this.firstName = '',
      this.ref,
      this.label,
      this.subtitle,
      required this.products,
      this.hashtags = const [],
      this.discount = 10,
      this.discountCap = 39,
      this.deals = const [],
      this.categories = const []});
  factory KitData.fromJson(Map j) => KitData(
        kind: '${j['kind'] ?? ''}',
        title: '${j['title'] ?? ''}',
        link: '${j['link'] ?? ''}',
        code: '${j['code'] ?? ''}',
        firstName: '${j['first_name'] ?? ''}',
        ref: _s(j['ref']),
        label: _s(j['label']),
        subtitle: _s(j['subtitle']),
        products: ((j['products'] as List?) ?? const []).map((e) => KitProduct.fromJson(e as Map)).toList(),
        hashtags: ((j['hashtags'] as List?) ?? const []).map((e) => '$e').toList(),
        discount: j['discount'] is num ? j['discount'] as num : 10,
        discountCap: j['discount_cap'] is num ? j['discount_cap'] as num : (bizHubCap ?? 39),
        deals: ((j['deals'] as List?) ?? const []).map((e) => KitDeal.fromJson(e as Map)).where((x) => x.valid).toList(),
        categories: ((j['categories'] as List?) ?? const [])
            .map((e) => KitCat.fromJson(e as Map))
            .where((c) => c.name.isNotEmpty)
            .toList(),
      );

  bool get isSet => kind == 'list';
  bool get isCollection => const ['category', 'brand', 'store', 'app', 'offer'].contains(kind);
}

/// What to share: (kind, ref). ref = product id, list id, category id, brand name, store id; null for app / offer.
typedef KitWhat = ({String kind, String? ref});

// ── Demo (debug preview, BIZ_DEMO=member) ─────────────────────────────────────────────────────────────────────────

KitMine? _demoMine;
List<KitProduct>? _demoProducts;

Future<List<KitProduct>> _demoLoad() async {
  if (_demoProducts != null) return _demoProducts!;
  try {
    final res = await _dio.get('/products', queryParameters: {'per_page': 12, 'sort': 'popular'});
    final raw = (res.data as Map)['data'];
    final list = raw is Map ? raw['data'] as List : raw as List;
    _demoProducts = list
        .map((e) {
          final m = e as Map;
          final imgs = (m['images'] is List ? m['images'] as List : const []).map((x) => '$x').toList();
          final price = (m['price'] as num?)?.round() ?? 0;
          final sale = (m['sale_price'] as num?)?.round();
          final onSale = sale != null && sale > 0 && sale < price;
          return KitProduct(
              id: _i(m['id']),
              price: onSale ? sale : price,
              oldPrice: onSale ? price : null,
              name: '${m['name_ar'] ?? m['name'] ?? ''}',
              image: imgs.isNotEmpty ? imgs.first : null,
              images: imgs.take(4).toList());
        })
        .where((p) => p.price > 0 && p.image != null)
        .toList();
  } catch (_) {
    _demoProducts = const [];
  }
  return _demoProducts!;
}

Future<KitMine> _demo() async {
  if (_demoMine != null) return _demoMine!;
  final ps = await _demoLoad();
  return _demoMine = KitMine(lists: [
    KitList(id: 1, name: 'هدايا الشتاء', items: ps.take(6).toList()),
    KitList(id: 2, name: 'عطور نسائية', items: ps.skip(6).take(4).toList()),
  ], saved: const [
    KitSaved(id: 1, kind: 'brand', ref: 'adidas', label: 'adidas'),
    KitSaved(id: 2, kind: 'category', ref: '62', label: 'عطور نسائية'),
    KitSaved(id: 3, kind: 'store', ref: '7', label: 'ريناس للعطور'),
  ]);
}

Future<KitData> _demoKit(KitWhat w) async {
  final ps = await _demoLoad();
  final mine = await _demo();
  const code = 'NOOR25';
  switch (w.kind) {
    case 'product':
      final p = ps.firstWhere((x) => '${x.id}' == w.ref, orElse: () => ps.first);
      return KitData(
          kind: 'product',
          ref: w.ref,
          title: p.name,
          link: 'https://baahy.com/r/$code?p=${p.id}',
          code: code,
          firstName: 'نور',
          products: [p],
          hashtags: const ['#باهي', '#عطور', '#ليبيا']);
    case 'list':
      final l = mine.list(int.tryParse(w.ref ?? '') ?? 0) ?? mine.lists.first;
      return KitData(
          kind: 'list',
          ref: '${l.id}',
          title: l.name,
          subtitle: '${l.items.length} منتجات مختارة من تطبيق باهي',
          link: 'https://baahy.com/r/$code/s/${l.id}',
          code: code,
          firstName: 'نور',
          products: l.items,
          hashtags: const ['#باهي', '#هدايا', '#ليبيا', '#تسوق_اونلاين']);
    default:
      final t = switch (w.kind) {
        'category' => ('قسم', 'عطور نسائية', 'أكثر من 120 منتجاً في تطبيق باهي'),
        'brand' => ('علامة تجارية', 'adidas', 'أكثر من 40 منتجاً من adidas في تطبيق باهي'),
        'store' => ('متجر', 'ريناس للعطور', '120 منتجاً من ريناس للعطور في تطبيق باهي'),
        'app' => (null, 'كل ما تحتاجه في تطبيق واحد', 'كل الأقسام من متاجر متعددة في مكان واحد'),
        _ => (null, 'خصم على طلبك الأول', 'من تطبيق باهي'),
      };
      return KitData(
          kind: w.kind,
          ref: w.ref,
          label: t.$1,
          title: t.$2,
          subtitle: t.$3,
          link: 'https://baahy.com/r/$code',
          code: code,
          firstName: 'نور',
          products: ps.take(6).toList(),
          hashtags: const ['#باهي', '#ليبيا', '#تسوق_اونلاين'],
          deals: w.kind == 'app' ? _demoDeals : const [],
          categories: w.kind == 'app' ? await _demoCats() : const []);
  }
}

// The advert's sample (the deals on the approved renders, api.baahy.com 16 Dec 2026). BIZ_DEMO_DEALS=n keeps the
// first n only, to check the fewer-deals layouts.
const _kDemoDealsN = int.fromEnvironment('BIZ_DEMO_DEALS', defaultValue: 6);
final _demoDeals = const [
  KitDeal(id: 686, price: 280, oldPrice: 400, pct: 30,
      image: 'https://images.baahy.com/wp-content/uploads/2022/06/07141001/71wRAqlOUL._AC_UF10001000_QL80_.jpg'),
  KitDeal(id: 60074, price: 354, oldPrice: 506, pct: 30, image: 'products/V344IH1684/1.webp'),
  KitDeal(id: 335, price: 224, oldPrice: 320, pct: 30, image: 'https://images.baahy.com/wp-content/uploads/2025/07/20222537/89.png'),
  KitDeal(id: 669, price: 48, oldPrice: 88, pct: 45,
      image: 'https://images.baahy.com/wp-content/uploads/2022/10/31211531/P47-Wireless-Bluetooth-Earphones-1-1.jpg'),
  KitDeal(id: 796, price: 128, oldPrice: 200, pct: 36,
      image: 'https://images.baahy.com/wp-content/uploads/2021/09/06165548/Gemini_Generated_Image_vke7vwvke7vwvke7-e1773770575184.png'),
  KitDeal(id: 647, price: 104, oldPrice: 144, pct: 28, image: 'https://images.baahy.com/wp-content/uploads/2022/12/16230021/71qfWHNa9cL.jpg'),
].take(_kDemoDealsN).toList();

List<KitCat>? _demoCatList;
Future<List<KitCat>> _demoCats() async {
  if (_demoCatList != null) return _demoCatList!;
  try {
    final res = await _dio.get('/categories');
    final raw = res.data is Map ? (res.data as Map)['data'] : res.data;
    _demoCatList = (raw as List)
        .map((e) => e as Map)
        .where((m) => m['parent_id'] == null)
        .map((m) => KitCat(id: _i(m['id']), name: '${m['name_ar'] ?? m['name'] ?? ''}', image: _s(m['image'])))
        .take(9)
        .toList();
  } catch (_) {
    _demoCatList = const [];
  }
  return _demoCatList!;
}

// ── «مختاراتي» ───────────────────────────────────────────────────────────────────────────────────────────────────

class KitMineNotifier extends StateNotifier<AsyncValue<KitMine>> {
  KitMineNotifier() : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    try {
      if (bizDemoOn) {
        state = AsyncValue.data(await _demo());
        return;
      }
      final res = await _dio.get('/business/lists');
      state = AsyncValue.data(KitMine.fromJson(res.data as Map));
    } catch (e, st) {
      if (state.valueOrNull == null) state = AsyncValue.error(e, st);
    }
  }

  KitMine _take(Response res) {
    final m = KitMine.fromJson(res.data as Map);
    state = AsyncValue.data(m);
    return m;
  }

  /// New list; returns its id.
  Future<int> create(String name) async {
    if (bizDemoOn) {
      final m = await _demo();
      final id = DateTime.now().millisecondsSinceEpoch % 100000;
      _demoMine = KitMine(lists: [KitList(id: id, name: name.trim(), items: const []), ...m.lists], saved: m.saved);
      state = AsyncValue.data(_demoMine!);
      return id;
    }
    final res = await _dio.post('/business/lists', data: {'name': name});
    _take(res);
    return _i((res.data as Map)['id']);
  }

  /// The save sheet: [productId] ends up in exactly [listIds].
  Future<void> setProductLists(int productId, List<int> listIds, {KitProduct? product}) async {
    if (bizDemoOn) {
      final m = await _demo();
      final p = product ?? (await _demoLoad()).firstWhere((x) => x.id == productId, orElse: () => (_demoProducts ?? const []).first);
      _demoMine = KitMine(saved: m.saved, lists: [
        for (final l in m.lists)
          KitList(
              id: l.id,
              name: l.name,
              items: listIds.contains(l.id)
                  ? (l.has(productId) ? l.items : [...l.items, p])
                  : l.items.where((x) => x.id != productId).toList()),
      ]);
      state = AsyncValue.data(_demoMine!);
      return;
    }
    _take(await _dio.post('/business/lists/product/$productId', data: {'list_ids': listIds}));
  }

  Future<void> updateList(int id, {String? name, List<int>? order, List<int>? remove}) async {
    if (bizDemoOn) {
      final m = await _demo();
      _demoMine = KitMine(saved: m.saved, lists: [
        for (final l in m.lists)
          if (l.id != id)
            l
          else
            KitList(
              id: l.id,
              name: name ?? l.name,
              items: () {
                var items = l.items.where((x) => !(remove ?? const []).contains(x.id)).toList();
                if (order != null) {
                  items = [
                    for (final pid in order) ...items.where((x) => x.id == pid),
                    ...items.where((x) => !order.contains(x.id)),
                  ];
                }
                return items;
              }(),
            ),
      ]);
      state = AsyncValue.data(_demoMine!);
      return;
    }
    _take(await _dio.post('/business/lists/$id', data: {
      if (name != null) 'name': name,
      if (order != null) 'order': order,
      if (remove != null) 'remove': remove,
    }));
  }

  Future<void> deleteList(int id) async {
    if (bizDemoOn) {
      final m = await _demo();
      _demoMine = KitMine(saved: m.saved, lists: m.lists.where((l) => l.id != id).toList());
      state = AsyncValue.data(_demoMine!);
      return;
    }
    _take(await _dio.delete('/business/lists/$id'));
  }

  /// Save a category / brand / store page. Returns the saved row (its label is the server's).
  Future<KitSaved> savePage(String kind, String ref) async {
    if (bizDemoOn) {
      final m = await _demo();
      final row = KitSaved(id: DateTime.now().millisecondsSinceEpoch % 100000, kind: kind, ref: ref, label: ref);
      _demoMine = KitMine(lists: m.lists, saved: [row, ...m.saved]);
      state = AsyncValue.data(_demoMine!);
      return row;
    }
    final res = await _dio.post('/business/saved', data: {'kind': kind, 'ref': ref});
    _take(res);
    return KitSaved.fromJson((res.data as Map)['saved'] as Map);
  }

  Future<void> unsavePage(int id) async {
    if (bizDemoOn) {
      final m = await _demo();
      _demoMine = KitMine(lists: m.lists, saved: m.saved.where((s) => s.id != id).toList());
      state = AsyncValue.data(_demoMine!);
      return;
    }
    _take(await _dio.delete('/business/saved/$id'));
  }
}

final kitMineProvider = StateNotifierProvider<KitMineNotifier, AsyncValue<KitMine>>((ref) {
  // A new account (or signing out) starts again from the server.
  ref.watch(bizHubProvider.select((h) => h.valueOrNull?.member?.code));
  return KitMineNotifier();
});

/// Whether this account can use the kit: an active member of a programme that is on.
final kitOnProvider = Provider<bool>((ref) {
  final hub = ref.watch(bizHubProvider).valueOrNull;
  return hub != null && hub.enabled && (hub.member?.active ?? false);
});

/// What one post is drawn from. Throws the server's Arabic reason (e.g. an empty list).
final kitDataProvider = FutureProvider.autoDispose.family<KitData, KitWhat>((ref, w) async {
  if (bizDemoOn) return _demoKit(w);
  final res = await _dio.get('/business/kit', queryParameters: {'kind': w.kind, if (w.ref != null) 'ref': w.ref});
  return KitData.fromJson(res.data as Map);
});

/// Counted for the weekly report; never blocks the share.
void kitShared(String format, KitWhat w) {
  if (bizDemoOn) return;
  _dio.post('/business/shared', data: {
    'format': format,
    'kind': w.kind,
    if (w.ref != null) 'ref': w.ref,
    if (w.kind == 'product' && w.ref != null) 'product_id': int.tryParse(w.ref!),
  }).ignore();
}

// ── The shared list, seen by the customer (public) ────────────────────────────────────────────────────────────────

class KitPublicSet {
  final String code, bar, name, subtitle;
  final List<KitProduct> products;
  const KitPublicSet({required this.code, required this.bar, required this.name, required this.subtitle, required this.products});
}

final kitPublicSetProvider = FutureProvider.autoDispose.family<KitPublicSet?, ({String code, int id})>((ref, k) async {
  if (bizDemoOn) {
    final m = await _demo();
    final l = m.lists.first;
    return KitPublicSet(
        code: 'NOOR25',
        bar: 'رمز NOOR25 مُفعّل: خصم 10% على طلبك الأول',
        name: l.name,
        subtitle: '${l.items.length} منتجات مختارة',
        products: l.items);
  }
  try {
    final res = await _dio.get('/business/set/${Uri.encodeComponent(k.code)}/${k.id}');
    final d = res.data as Map;
    return KitPublicSet(
        code: '${d['code'] ?? k.code}',
        bar: '${d['bar'] ?? ''}',
        name: '${d['name'] ?? ''}',
        subtitle: '${d['subtitle'] ?? ''}',
        products: ((d['products'] as List?) ?? const []).map((e) => KitProduct.fromJson(e as Map)).toList());
  } on DioException catch (e) {
    if (e.response?.statusCode == 404) return null;
    rethrow;
  }
});

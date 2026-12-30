import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/product.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/optimized_network_image.dart';
import '../../../shared/widgets/product_card.dart';
import '../../business/reseller_api.dart' show rsCategoriesProvider;
import '../../product/screens/product_detail_screen.dart' show VariationPicker;

/// «اختر البديل» (Emad 30 Dec 2026, board app-design-2026-12-30-exchange screens 02–03): the customer picks ANY Baahy
/// product as the replacement for an item she sends back, with its size and colour. The departments and the product
/// grid are the shop's own (the promoter picker's layout, the categories page's cards). The list asks /products, so
/// her delivery pin rides along (ApiClient) and only sellers that reach her are shown; the server checks it all
/// again when she sends the exchange.
class ExchangePickArgs {
  /// The returned line: its category (the screen opens there), name, option and what she paid for it.
  final int? categoryId;
  final String returnedName;
  final String? returnedLabel;
  final double? paid; // null until the server has quoted it
  const ExchangePickArgs({this.categoryId, required this.returnedName, this.returnedLabel, this.paid});
}

/// What she chose: the product (as the list and the sheet loaded it) and the variation (null = no options).
class ExchangePickResult {
  final Product product;
  final ProductVariation? variation;
  const ExchangePickResult(this.product, this.variation);

  double get unitPrice {
    final v = variation;
    if (v != null) return v.salePrice != null && v.salePrice! > 0 ? v.salePrice! : v.price;
    return product.salePrice != null && product.salePrice! > 0 ? product.salePrice! : product.price;
  }

  String get optionLabel => variationLabel(variation, true);
  String? get image => product.firstImage;
}

/// «المقاس: 38 · اللون: أبيض» for a variation.
String variationLabel(ProductVariation? v, bool isAr) {
  if (v == null) return '';
  return v.attributes.map((a) {
    final type = isAr && a.typeNameAr.isNotEmpty ? a.typeNameAr : a.typeName;
    final val = isAr && a.valueAr.isNotEmpty ? a.valueAr : a.value;
    return '$type: $val';
  }).join(' · ');
}

TextStyle _t(double size, FontWeight w, Color c, {double? h}) =>
    TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c, height: h);

/// One step down the departments: a department's grid ([list] false) or its products ([list] true).
class _Lvl {
  final Category cat;
  final bool list;
  const _Lvl(this.cat, {this.list = false});
}

const _sorts = [
  ('popular', 'الأكثر مبيعاً', 'Best selling'),
  ('latest', 'الأحدث', 'Newest'),
  ('price_asc', 'الأرخص', 'Price: low to high'),
  ('price_desc', 'الأغلى', 'Price: high to low'),
];

class ExchangePickScreen extends ConsumerStatefulWidget {
  final ExchangePickArgs args;
  const ExchangePickScreen({super.key, required this.args});
  @override
  ConsumerState<ExchangePickScreen> createState() => _ExchangePickScreenState();
}

class _ExchangePickScreenState extends ConsumerState<ExchangePickScreen> {
  final _q = TextEditingController();
  final _levels = <_Lvl>[];
  final _items = <Product>[];
  Category? _leaf; // the 3rd-level chip on (null = «الكل»)
  String _sort = 'popular';
  int _page = 0, _total = 0, _gen = 0;
  bool _hasMore = true, _loading = false, _failed = false, _placed = false;
  Timer? _deb;

  _Lvl? get _level => _levels.isEmpty ? null : _levels.last;
  bool get _searching => _q.text.trim().isNotEmpty;
  bool get _listing => _searching || (_level?.list ?? false);
  int? get _catId => _leaf?.id ?? _level?.cat.id;

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  /// Open on the returned item's department, with its own sub-department chip on (board 02).
  void _placeStart(List<Category> tree) {
    if (_placed) return;
    _placed = true;
    final id = widget.args.categoryId;
    if (id == null) return;
    List<Category>? path;
    bool find(List<Category> list, List<Category> acc) {
      for (final c in list) {
        final next = [...acc, c];
        if (c.id == id) {
          path = next;
          return true;
        }
        if (find(c.children, next)) return true;
      }
      return false;
    }

    find(tree, const []);
    final p = path;
    if (p == null) return;
    if (p.length >= 3) {
      _levels.addAll([_Lvl(p[0]), _Lvl(p[1], list: true)]);
      _leaf = p[2];
    } else if (p.length == 2) {
      _levels.add(_Lvl(p[0]));
      if (p[1].children.isEmpty) {
        _levels.add(_Lvl(p[0], list: true));
        _leaf = p[1];
      } else {
        _levels.add(_Lvl(p[1], list: true));
      }
    } else {
      _levels.add(_Lvl(p[0], list: true));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
  }

  void _restart() {
    _gen++;
    setState(() {
      _items.clear();
      _page = 0;
      _total = 0;
      _hasMore = true;
      _loading = false;
      _failed = false;
    });
    if (_listing) _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore || !_listing) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.dio.get('/products', queryParameters: {
        if (_searching) 'search': _q.text.trim(),
        if (_catId != null) 'category_id': _catId,
        'sort': _sort,
        'page': _page + 1,
        'per_page': 20,
        'in_stock': 1,
      });
      if (!mounted || gen != _gen) return;
      final data = res.data['data'];
      final list = ((data['data'] as List?) ?? const [])
          .map((p) => Product.fromJson(Map<String, dynamic>.from(p as Map)))
          // Only what can be sent: sellable, in stock, never a prepaid card (the server checks again).
          .where((p) => p.purchasable && p.inStock && !p.isCard)
          .toList();
      setState(() {
        _items.addAll(list);
        _page = (data['current_page'] as num?)?.toInt() ?? _page + 1;
        _hasMore = _page < ((data['last_page'] as num?)?.toInt() ?? _page);
        _total = (data['total'] as num?)?.toInt() ?? _items.length;
      });
    } catch (_) {
      if (mounted && gen == _gen) setState(() => _failed = true);
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  /// Down one level. A sub-department with nothing under it opens its department's list with that chip on, so the
  /// chips move between siblings (the promoter picker's rule).
  void _open(Category c, {bool all = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    final up = _level;
    _q.clear();
    _sort = 'popular';
    if (!all && up != null && !up.list && c.children.isEmpty) {
      _levels.add(_Lvl(up.cat, list: true));
      _leaf = c;
    } else {
      _levels.add(_Lvl(c, list: all || c.children.isEmpty || _levels.isNotEmpty));
      _leaf = null;
    }
    _restart();
  }

  void _chip(Category? c) {
    if (c?.id == _leaf?.id) return;
    _leaf = c;
    _restart();
  }

  /// Back: out of the search, then up one level. Returns false when there is nowhere further up.
  bool _up() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_searching) {
      _q.clear();
    } else if (_levels.isNotEmpty) {
      _levels.removeLast();
      _leaf = null;
      _sort = 'popular';
    } else {
      return false;
    }
    _restart();
    return true;
  }

  Future<void> _pickSort() async {
    final isAr = context.isAr;
    final s = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          for (final o in _sorts)
            ListTile(
              title: Text(isAr ? o.$2 : o.$3, style: _t(15, FontWeight.w600, ctx.col.ink0)),
              trailing: o.$1 == _sort ? const Icon(Icons.check_rounded, color: AppColors.primary) : null,
              onTap: () => Navigator.of(ctx).pop(o.$1),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (s == null || s == _sort) return;
    _sort = s;
    _restart();
  }

  Future<void> _choose(Product p) async {
    final r = await showModalBottomSheet<ExchangePickResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (_) => ExchangeOptionSheet(product: p, args: widget.args),
    );
    if (r != null && mounted) context.pop(r);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    final cats = ref.watch(rsCategoriesProvider);
    final tree = cats.valueOrNull;
    if (tree != null) _placeStart(tree);
    final level = _level;
    final crumbs = [
      for (var i = 0; i < _levels.length; i++)
        if (i == 0 || _levels[i].cat.id != _levels[i - 1].cat.id) _levels[i].cat.nameAr,
    ];
    final a = widget.args;
    final sub = [
      if ((a.returnedLabel ?? '').isNotEmpty) a.returnedLabel!,
      if (a.paid != null) '${context.s.exReturnedValue} ${fmtPrice(a.paid!)} ${context.s.lydUnit}',
    ].join(' · ');

    return PopScope(
      canPop: !_searching && _levels.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _up();
      },
      child: Scaffold(
        backgroundColor: context.col.surface,
        body: SafeArea(
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // ✕ · «اختر البديل» (the way out of the whole picker; back goes up a level)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(children: [
                GestureDetector(
                  onTap: () => context.pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: context.col.surfaceSoft, shape: BoxShape.circle),
                    child: Icon(Icons.close_rounded, size: 20, color: context.col.ink0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.s.exPickTitle, style: _t(20, FontWeight.w700, context.col.ink0))),
              ]),
            ),
            // The item going back and what it counts for.
            Container(
              margin: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
              ),
              child: Row(children: [
                const Icon(Icons.swap_horiz_rounded, size: 20, color: AppColors.teal700),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.s.exStripTitle(a.returnedName),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, FontWeight.w700, context.col.ink0)),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, FontWeight.w500, context.col.ink2)),
                  ]),
                ),
              ]),
            ),
            if (crumbs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: GestureDetector(
                  // «الأقسام» goes up to every department.
                  onTap: () {
                    _q.clear();
                    _levels.clear();
                    _leaf = null;
                    _restart();
                  },
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: context.s.exDepartments),
                      for (var i = 0; i < crumbs.length; i++) ...[
                        const TextSpan(text: ' \u2039 '),
                        TextSpan(
                            text: crumbs[i],
                            style: i == crumbs.length - 1 ? _t(13, FontWeight.w500, context.col.ink0) : null),
                      ],
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _t(13, FontWeight.w400, context.col.ink2),
                  ),
                ),
              ),
            _searchBox(level),
            if (_listing && !_searching && level != null && level.cat.children.isNotEmpty) _chips(level.cat),
            if (_listing) _tools(isAr),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (!_failed && _listing && n.metrics.axis == Axis.vertical && n.metrics.pixels > n.metrics.maxScrollExtent - 400) {
                    _more();
                  }
                  return false;
                },
                child: _listing ? _grid() : _departments(cats),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _searchBox(_Lvl? level) => Container(
        height: 44,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
        child: Row(children: [
          Icon(Icons.search_rounded, size: 20, color: context.col.ink3),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _q,
              onChanged: (_) {
                _gen++;
                setState(() {
                  _items.clear();
                  _page = 0;
                  _hasMore = true;
                  _loading = false;
                  _failed = false;
                });
                _deb?.cancel();
                _deb = Timer(const Duration(milliseconds: 450), _restart);
              },
              textInputAction: TextInputAction.search,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              cursorColor: AppColors.primary,
              style: _t(15, FontWeight.w500, context.col.ink0),
              decoration: InputDecoration(
                isDense: true,
                hintText: level == null ? context.s.exSearchAll : context.s.exSearchIn(_leaf?.nameAr ?? level.cat.nameAr),
                hintStyle: _t(15, FontWeight.w400, context.col.ink3),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searching)
            GestureDetector(
              onTap: () {
                _q.clear();
                _restart();
              },
              child: Icon(Icons.close_rounded, size: 18, color: context.col.ink3),
            ),
        ]),
      );

  /// 3rd-level chips, «الكل» first: outline off, solid tiffany with white text on (the shop's chips).
  Widget _chips(Category cat) {
    Widget chip(String label, bool on, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.catTabBg(context, on),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppColors.catTabBorder(context, on)),
            ),
            child: Text(label, style: _t(13.5, FontWeight.w600, AppColors.catTabText(context, on))),
          ),
        );
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        children: [
          chip(context.s.exAll, _leaf == null, () => _chip(null)),
          for (final c in cat.children) ...[
            const SizedBox(width: 8),
            chip(c.nameAr, _leaf?.id == c.id, () => _chip(c)),
          ],
        ],
      ),
    );
  }

  /// «{n} منتجاً» · sort, then the line that only reachable, in-stock products show.
  Widget _tools(bool isAr) {
    final sortLabel = _sorts.firstWhere((s) => s.$1 == _sort, orElse: () => _sorts.first);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(_page > 0 ? context.s.resultsCountN(_total) : '', style: _t(13, FontWeight.w500, context.col.ink2)),
          ),
          GestureDetector(
            onTap: _pickSort,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: context.col.borderStrong)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.swap_vert_rounded, size: 16, color: context.col.ink0),
                const SizedBox(width: 6),
                Text(isAr ? sortLabel.$2 : sortLabel.$3, style: _t(14, FontWeight.w500, context.col.ink0)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Text(context.s.exOnlyReachable, style: _t(12, FontWeight.w400, context.col.ink3)),
      ]),
    );
  }

  Widget _departments(AsyncValue<List<Category>> cats) {
    final level = _level;
    Widget tile(String name, String? image, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: Column(children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: context.col.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: image != null && image.isNotEmpty
                    ? OptimizedNetworkImage(url: image, fit: BoxFit.cover, memCacheWidth: 240, variantWidth: 400)
                    : Icon(Icons.grid_view_rounded, color: AppColors.teal700, size: 28),
              ),
            ),
            const SizedBox(height: 6),
            Text(name,
                maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                style: _t(12.5, FontWeight.w600, context.col.ink0, h: 1.25)),
          ]),
        );
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 32 - 2 * 10) / 3;
      final delegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 12, mainAxisExtent: w + 44);
      if (level != null) {
        return GridView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          gridDelegate: delegate,
          children: [
            tile('${context.s.exAll} ${level.cat.nameAr}', null, () => _open(level.cat, all: true)),
            for (final c in level.cat.children) tile(c.nameAr, c.image, () => _open(c)),
          ],
        );
      }
      return cats.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (_, __) => Center(
          child: TextButton(
              onPressed: () => ref.invalidate(rsCategoriesProvider),
              child: Text(context.isAr ? 'إعادة المحاولة' : 'Retry')),
        ),
        data: (list) => GridView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          gridDelegate: delegate,
          children: [for (final c in list) tile(c.nameAr, c.image, () => _open(c))],
        ),
      );
    });
  }

  Widget _grid() {
    if (_items.isEmpty) {
      if (_loading || (_page == 0 && !_failed)) {
        return const Center(child: CircularProgressIndicator(color: AppColors.primary));
      }
      if (_failed) {
        return Center(
            child: TextButton(onPressed: _restart, child: Text(context.isAr ? 'إعادة المحاولة' : 'Retry')));
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 40, 24),
        child: Text(context.s.exNoProducts,
            textAlign: TextAlign.center, style: _t(15, FontWeight.w500, context.col.ink2, h: 1.5)),
      );
    }
    return LayoutBuilder(builder: (_, box) {
      final cols = productGridColumns(box.maxWidth);
      final colW = productColumnWidth(maxWidth: box.maxWidth, columns: cols, spacing: 12, horizontalPadding: 32);
      return GridView.builder(
        key: ValueKey('ex-pick-$_gen'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: productCellHeight(colW).ceilToDouble(),
        ),
        itemCount: _items.length + (_loading ? 2 : 0),
        itemBuilder: (_, i) {
          if (i >= _items.length) return const ProductCardSkeleton();
          final p = _items[i];
          return ProductCard(product: p, showWishlist: false, onTap: () => _choose(p));
        },
      );
    });
  }
}

/// Board 03: the size and colour of the replacement, with the returned item's own option for reference.
class ExchangeOptionSheet extends StatefulWidget {
  final Product product;
  final ExchangePickArgs args;
  const ExchangeOptionSheet({super.key, required this.product, required this.args});
  @override
  State<ExchangeOptionSheet> createState() => _ExchangeOptionSheetState();
}

class _ExchangeOptionSheetState extends State<ExchangeOptionSheet> {
  late Product _p = widget.product;
  bool _loading = true;
  final _sel = <String, String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The list card has no variations: the product itself carries them.
  Future<void> _load() async {
    try {
      final res = await ApiClient.instance.dio.get('/products/${widget.product.id}');
      final p = Product.fromJson(Map<String, dynamic>.from(res.data['data'] as Map));
      if (!mounted) return;
      _p = p;
      // A type with one value is shown as a label and taken as chosen.
      final grouped = <String, Set<String>>{};
      for (final v in p.variations) {
        for (final a in v.attributes) {
          grouped.putIfAbsent(a.typeName, () => {}).add(a.value);
        }
      }
      for (final e in grouped.entries) {
        if (e.value.length == 1) _sel[e.key] = e.value.first;
      }
    } catch (_) {
      // Keep the card's own data: no options means nothing to choose.
    }
    if (mounted) setState(() => _loading = false);
  }

  ProductVariation? get _variation {
    if (_p.variations.isEmpty) return null;
    for (final v in _p.variations) {
      if (v.attributes.isNotEmpty && v.attributes.every((a) => _sel[a.typeName] == a.value)) return v;
    }
    return null;
  }

  bool get _ready {
    if (_loading || !_p.purchasable) return false;
    if (_p.variations.isEmpty) return _p.inStock;
    final v = _variation;
    return v != null && (v.inStock || v.stockQuantity > 0);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    final v = _variation;
    final price = ExchangePickResult(_p, v).unitPrice;
    final returned = widget.args.returnedLabel ?? '';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(
            child: Container(
                width: 36, height: 4, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 76,
                height: 76,
                child: _p.firstImage != null
                    ? OptimizedNetworkImage(url: _p.firstImage!, fit: BoxFit.cover, memCacheWidth: 200, variantWidth: 400)
                    : Container(color: context.col.surfaceSoft),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isAr && _p.nameAr.isNotEmpty ? _p.nameAr : _p.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(14.5, FontWeight.w700, context.col.ink0, h: 1.35)),
                const SizedBox(height: 4),
                Text('${fmtPrice(price)} ${context.s.lydUnit}', style: _t(15, FontWeight.w800, context.col.ink0)),
              ]),
            ),
          ]),
          if (returned.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(context.s.exReturnedSize(returned), style: _t(12.5, FontWeight.w500, context.col.ink2)),
          ],
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_p.variations.isNotEmpty)
            VariationPicker(product: _p, selections: _sel, onChanged: (type, value) => setState(() => _sel[type] = value)),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _ready ? () => Navigator.of(context).pop(ExchangePickResult(_p, v)) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: context.col.surfaceSoft,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                  _loading || _ready || _p.variations.isEmpty ? context.s.exChooseThis : context.s.exPickOption,
                  style: _t(15, FontWeight.w800, _ready ? Colors.white : context.col.ink3)),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => safePush(context, '/product/${_p.id}'),
            child: Text(context.s.exViewDetails, style: _t(13.5, FontWeight.w600, AppColors.teal700)),
          ),
        ]),
      ),
    );
  }
}

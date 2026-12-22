import 'dart:async';
import '../../../core/utils/delivery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:share_plus/share_plus.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/product.dart';
import '../../../core/models/review.dart';
import '../../../core/providers/address_provider.dart';
import '../../../core/providers/cart_provider.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/providers/shipping_provider.dart';
import '../../../core/utils/navigation.dart';
import 'image_viewer_screen.dart';
import '../../../core/providers/wishlist_provider.dart';
import '../../../core/providers/recently_viewed_provider.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/product_badges.dart';
import '../../../shared/widgets/product_card.dart';
import '../../../shared/widgets/optimized_network_image.dart';
import '../../../shared/widgets/baahy_plus_badge.dart';
import '../../business/business_screens.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../../../core/utils/responsive.dart';

part '../widgets/product_detail_widgets.dart';

// Keyed by (product id, staff preview key). The preview key comes from the admin «عرض في الموقع» link
// opened on the phone (baahy://product/123?preview=…): an unpublished product, shown, never sold.
final _productDetailProvider =
    FutureProvider.autoDispose.family<Product, (int, String?)>((ref, key) async {
  final res = await ApiClient.instance.dio.get('/products/${key.$1}',
      queryParameters: key.$2 != null ? {'preview': key.$2} : null);
  return Product.fromJson(res.data['data']);
});

// Product family rows, fresh (GET /products/{id}/family, 15 s cache): every member's page shows the
// same options even while the product itself is cached (Emad 2026-11-15). Null = no family.
final _productFamilyProvider = FutureProvider.autoDispose
    .family<ProductFamily?, (int, String?)>((ref, key) async {
  final res = await ApiClient.instance.dio.get('/products/${key.$1}/family',
      queryParameters: key.$2 != null ? {'preview': key.$2} : null);
  return ProductFamily.tryParse(res.data['data']);
});

final _relatedProductsProvider = FutureProvider.autoDispose
    .family<List<Product>, int>((ref, categoryId) async {
  final res = await ApiClient.instance.dio.get('/products', queryParameters: {
    'category_id': categoryId,
    'per_page': 4,
    'sort': 'popular'
  });
  return (res.data['data']['data'] as List?)
          ?.map((p) => Product.fromJson(p))
          .toList() ??
      [];
});

final _sisterProductsProvider = FutureProvider.autoDispose
    .family<List<Product>, int>((ref, parentCategoryId) async {
  final res = await ApiClient.instance.dio.get('/products', queryParameters: {
    'category_id': parentCategoryId,
    'per_page': 10,
    'sort': 'popular'
  });
  return (res.data['data']['data'] as List?)
          ?.map((p) => Product.fromJson(p))
          .toList() ??
      [];
});

final _productReviewsProvider = FutureProvider.autoDispose
    .family<List<Review>, int>((ref, productId) async {
  final res = await ApiClient.instance.dio
      .get('/products/$productId/reviews', queryParameters: {'per_page': 3});
  return Review.parseList(res.data['data']);
});

/// The description to show: the current language's text when present, else the other one.
String _descText(Product p, bool isAr) {
  final en = (p.description ?? '').trim();
  final ar = (p.descriptionAr ?? '').trim();
  if (isAr) return ar.isNotEmpty ? ar : en;
  return en.isNotEmpty ? en : ar;
}

class ProductDetailScreen extends ConsumerStatefulWidget {
  final int id;
  /// Staff preview key from an admin link; only for the product the screen opened with.
  final String? preview;
  const ProductDetailScreen({required this.id, this.preview, super.key});

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  // ValueNotifier (not setState) so a swipe only rebuilds the dots / thumbnail
  // highlight, not the whole page.
  final ValueNotifier<int> _imageIndex = ValueNotifier<int>(0);
  late PageController _pageController;
  // Product family (2026-11-15): choosing another colour / capacity / size swaps the product shown on
  // THIS screen (Emad: no page flip). _shownId is the product on screen; while the next one loads the
  // previous one stays visible with a thin progress line, and the photo cross-fades.
  int? _shownId;
  String? _shownPreview; // staff preview key of the member switched to (preview links only)
  Product? _lastProduct;
  int get _id => _shownId ?? widget.id;
  String? get _previewKey => _shownId == null ? widget.preview : _shownPreview;
  // The family rows must never stay stale while a page is open (Emad 2026-11-15: a family changed
  // after the page loaded, and the screen kept showing the old answer). Re-asked when the page opens
  // (another screen may still hold an old answer for this product) and every 30 s after.
  Timer? _familyRefresh;
  void _refreshFamily() {
    if (mounted) ref.invalidate(_productFamilyProvider((_id, _previewKey)));
  }

  void _switchTo(int id, String? preview) {
    if (id == _id) return;
    setState(() {
      _shownId = id;
      _shownPreview = preview;
    });
  }
  late final ScrollController _scrollController;
  bool _lazyTriggered = false;
  bool _viewLogged = false;
  int? _initForId; // product the one-time setup below already ran for
  bool _goneHandled = false; // 404 clean-up below already scheduled
  bool _cardRedirected = false; // a prepaid card opens its own card screen instead (below)
  ProductVariation? _selectedVariation;
  int _qty = 1;
  final Map<String, String> _selections = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshFamily());
    _familyRefresh =
        Timer.periodic(const Duration(seconds: 30), (_) => _refreshFamily());
    _scrollController = ScrollController()
      ..addListener(() {
        if (!_lazyTriggered && _scrollController.offset > 500) {
          setState(() => _lazyTriggered = true);
        }
      });
  }

  // The router can hand this same screen a different product (a deep link or a link to another
  // product while this page is open). Then the in-place family choice no longer applies: show the
  // product we were given, not the shade picked on the previous one.
  @override
  void didUpdateWidget(covariant ProductDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.preview != widget.preview) {
      _shownId = null;
      _shownPreview = null;
    }
  }

  @override
  void dispose() {
    _familyRefresh?.cancel();
    _scrollController.dispose();
    _pageController.dispose();
    _imageIndex.dispose();
    super.dispose();
  }

  void _trySelectVariation(Product product) {
    if (product.variations.isEmpty) return;

    // Build all distinct values per attribute type
    final grouped = <String, Set<String>>{};
    for (final v in product.variations) {
      for (final a in v.attributes) {
        grouped.putIfAbsent(a.typeName, () => {}).add(a.value);
      }
    }

    // Auto-select attributes that have only one possible value (shown as label, not picker)
    for (final entry in grouped.entries) {
      if (entry.value.length == 1) {
        _selections.putIfAbsent(entry.key, () => entry.value.first);
      }
    }

    if (_selections.length < grouped.length) {
      _selectedVariation = null;
      _qty = 1;
      setState(() {});
      return;
    }
    final match = product.variations.cast<ProductVariation?>().firstWhere(
          (v) => v!.attributes.every((a) => _selections[a.typeName] == a.value),
          orElse: () => null,
        );
    if (match != _selectedVariation) _qty = 1;
    _selectedVariation = match;
    setState(() {});
  }

  void _notifyMe(int productId) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.s.notifyAvailability),
      backgroundColor: AppColors.success,
    ));
  }

  /// Tapping "add to cart" with no size chosen used to give NO feedback at all: the
  /// SnackBar never appeared on this screen, so the button read as dead. The success
  /// path uses a modal sheet and that does render here, so use the same mechanism.
  /// "اختر المقاس أولاً" beats "اختر الخيارات أولاً": name what the product actually
  /// asks for, using the same label the selector shows.
  String _chooseOptionsMessage(Product product) {
    final labels = product.productAttributes
        .where((a) => a.values.isNotEmpty)
        .map((a) => attrLabel(context, a))
        .toList();
    if (labels.isEmpty) return context.s.selectOptions;
    final isAr = context.isAr;
    final joined = labels.length == 1
        ? labels.first
        : labels.length == 2
            ? '${labels[0]} ${isAr ? 'و' : 'and '}${labels[1]}'
            : labels.join(isAr ? '، ' : ', ');
    return isAr ? 'اختر $joined أولاً' : 'Select $joined first';
  }

  void _notice(String msg) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(msg,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(sheetCtx).pop(),
                child: Text(context.isAr ? 'حسناً' : 'OK'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _addToCart(Product product, {bool goToCart = false}) async {
    if (!product.purchasable) return; // not for sale; the buy bar says so
    // Never an option of another product (see the reset in build).
    if (_selectedVariation != null && !product.variations.any((v) => v.id == _selectedVariation!.id)) {
      setState(() { _selectedVariation = null; _selections.clear(); });
    }
    if ((product.variations.isNotEmpty || product.productType == 'variable') &&
        _selectedVariation == null) {
      _notice(_chooseOptionsMessage(product));
      return;
    }
    if (_selectedVariation != null && !_selectedVariation!.inStock) {
      _notice(context.isAr
          ? 'هذا الخيار غير متوفر'
          : 'This option is out of stock');
      return;
    }
    await ref
        .read(cartProvider.notifier)
        .add(product, variation: _selectedVariation, qty: _qty);
    Analytics.instance.addToCart(
        id: '${product.id}',
        name: product.name,
        price: _selectedVariation?.price ?? product.price,
        quantity: _qty);
    if (!mounted) return;
    if (goToCart) {
      safePush(context, '/cart');
    } else {
      showModalBottomSheet(
        context: context,
        backgroundColor: context.col.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
        builder: (_) => _AddedToCartSheet(
          product: product,
          qty: _qty,
          onViewCart: () {
            context.go('/cart');
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    final previewKey = _previewKey;
    final productAsync = ref.watch(_productDetailProvider((_id, previewKey)));
    // Switching family member: keep showing the last product until the next one arrives.
    final switching =
        productAsync.isLoading && _lastProduct != null && _lastProduct!.id != _id;

    return Scaffold(
      backgroundColor: context.col.bg,
      body: Stack(children: [
       IgnorePointer(
        // No taps on the previous product (add to cart, sizes) while the chosen one loads.
        ignoring: switching,
        child: (switching ? AsyncValue<Product>.data(_lastProduct!) : productAsync).when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
        error: (err, __) {
          final is404 = err is DioException && err.response?.statusCode == 404;
          // Not for sale any more: stop offering it in "recently viewed" (once).
          if (is404 && !_goneHandled) {
            _goneHandled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ref.read(recentlyViewedProvider.notifier).remove(_id);
            });
          }
          return Scaffold(
            backgroundColor: context.col.bg,
            appBar: AppBar(
              backgroundColor: context.col.bg,
              elevation: 0,
              leading: IconButton(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                  icon: Icon(Icons.arrow_back, color: context.col.ink0)),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      is404
                          ? Icons.inventory_2_outlined
                          : Icons.wifi_off_rounded,
                      size: 56,
                      color: context.col.ink3),
                  const SizedBox(height: 16),
                  Text(
                      // 404 = not on sale (the server hides products that are not for sale).
                      is404
                          ? context.s.productUnavailable
                          : context.s.loadProductFailed,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.col.ink1)),
                  const SizedBox(height: 8),
                  if (is404)
                    Text(context.s.productUnavailableBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            color: context.col.ink3,
                            height: 1.5)),
                  const SizedBox(height: 20),
                  OutlinedButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go('/home'),
                      child: Text(context.isAr ? 'العودة' : 'Go Back',
                          style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontFamilyFallback: ['Tajawal']))),
                ]),
              ),
            ),
          );
        },
        data: (product) {
          // Track as recently viewed + auto-select any single-value attributes — ONCE per product.
          // Scheduled on every build, this callback's setState (via _trySelectVariation) triggered the
          // next build, which scheduled the callback again: a rebuild loop on every variable product.
          // A prepaid card (the Solo Card store page, a shared link, recently viewed) opens its card screen: every
          // amount, instant delivery, no address and no returns, instead of this page's delivery/returns lines
          // (Emad 21 Dec 2026).
          if (product.isCard && _previewKey == null) {
            if (!_cardRedirected) {
              _cardRedirected = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) context.pushReplacement('/cards/${product.id}');
              });
            }
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }

          if (_initForId != product.id) {
            final swapped = _initForId != null;
            _initForId = product.id;
            // Another family member on the same screen: its photos start at the first one, on a fresh
            // controller (the old gallery is still fading out on the old one, disposed after).
            if (swapped) {
              final old = _pageController;
              _pageController = PageController();
              _imageIndex.value = 0;
              Future.delayed(const Duration(milliseconds: 600), old.dispose);
            }
            // A new product on the same screen starts with nothing chosen (2026-11-01): the size kept
            // from a dress was added to cart with a TV, and order 113542268 sold a 7,592 TV for 224.
            _selectedVariation = null;
            _selections.clear();
            _qty = 1;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ref.read(recentlyViewedProvider.notifier).add(product);
              if (product.variations.isNotEmpty) _trySelectVariation(product);
              if (!_viewLogged) {
                _viewLogged = true;
                Analytics.instance.viewItem(
                  id: '${product.id}',
                  name: product.name,
                  price: product.displayPrice,
                  category: product.category?.nameAr ?? product.category?.name,
                );
              }
            });
          }

          if (!switching) _lastProduct = product;
          // Fresh family rows; the copy inside the product is the first paint.
          final familyAsync =
              ref.watch(_productFamilyProvider((product.id, previewKey)));
          final family =
              familyAsync.hasValue ? familyAsync.value : product.family;
          final name = isAr ? product.nameAr : product.name;
          final inWishlist = ref.watch(wishlistProvider.select((s) => s.contains(product.id)));
          // «بزنس مع باهي» member: the «احفظ في مختاراتي» button sits on the photo.
          final bizSaveOn = ref.watch(kitOnProvider);
          // Use selected variation price, or cheapest in-stock variation, or product price
          final _inStockVarsForPrice = product.variations
              .where((v) => v.inStock || v.stockQuantity > 0)
              .toList();
          final _cheapestInStock = _inStockVarsForPrice.isNotEmpty
              ? _inStockVarsForPrice
                  .map((v) => v.salePrice ?? v.price)
                  .reduce((a, b) => a < b ? a : b)
              : null;
          final displayPrice = _selectedVariation?.salePrice ??
              _selectedVariation?.price ??
              _cheapestInStock ??
              product.displayPrice;

          // For variable products: compute min/max across IN-STOCK variations only
          final inStockVars = product.variations
              .where((v) => v.inStock || v.stockQuantity > 0)
              .toList();
          final varPrices =
              inStockVars.map((v) => v.salePrice ?? v.price).toList();
          final varMinPrice = varPrices.isNotEmpty
              ? varPrices.reduce((a, b) => a < b ? a : b)
              : null;
          final varMaxPrice = varPrices.isNotEmpty
              ? varPrices.reduce((a, b) => a > b ? a : b)
              : null;
          final showRange = product.productType == 'variable' &&
              _selectedVariation == null &&
              varMinPrice != null &&
              varMaxPrice != null &&
              varMinPrice != varMaxPrice;

          // Not for sale (`purchasable: false`) reads as unavailable whatever the stock says.
          final effectiveInStock = product.purchasable &&
              (_selectedVariation != null
                  ? _selectedVariation!.inStock
                  : product.productType == 'variable' &&
                          product.variations.isNotEmpty
                      ? product.variations.any((v) => v.inStock)
                      : product.inStock);
          final _effQty =
              _selectedVariation?.stockQuantity ?? product.stockQuantity;
          final effectiveLowStock = effectiveInStock &&
              product.manageStock &&
              _effQty != null &&
              _effQty > 0 &&
              _effQty <= 5;

          return Stack(
            children: [
              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // ── Image gallery ────────────────────────────────
                  SliverAppBar(
                    expandedHeight: 340 + MediaQuery.of(context).padding.top,
                    pinned: true,
                    backgroundColor: context.col.surface,
                    elevation: 0,
                    leading: Padding(
                      padding: const EdgeInsets.all(8),
                      child: GestureDetector(
                        onTap: () => goBack(context),
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.col.surface.withValues(alpha: 0.95),
                            shape: BoxShape.circle,
                            border: Border.all(color: context.col.border),
                            boxShadow: AppShadows.shadowLifted,
                          ),
                          child: Icon(Icons.arrow_back,
                              size: 20, color: context.col.ink0),
                        ),
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        children: [
                          AnimatedSwitcher(
                           duration: const Duration(milliseconds: 280),
                           child: Padding(
                              key: ValueKey(product.id),
                              padding: EdgeInsets.only(
                                  top: MediaQuery.of(context).padding.top),
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: product.images.isEmpty
                                    ? 1
                                    : product.images.length,
                                onPageChanged: (i) => _imageIndex.value = i,
                                itemBuilder: (_, i) {
                                  if (product.images.isEmpty) {
                                    return Container(
                                        color: context.col.bg,
                                        child: Icon(Icons.image_outlined,
                                            size: 80,
                                            color: context.col.border));
                                  }
                                  // No InteractiveViewer here any more: pinching inside a
                                  // PageView inside a CustomScrollView fought both of them
                                  // and never worked. Zooming belongs on the full-screen
                                  // viewer, which this opens.
                                  return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => Navigator.of(context).push(
                                          ProductImageViewer.route(
                                              product.images, i)),
                                      // 800px WebP variant (falls back to the original
                                      // if missing) instead of the full-res photo.
                                      child: OptimizedNetworkImage(
                                          url: product.images[i],
                                          fit: BoxFit.contain,
                                          memCacheWidth: 1000,
                                          variantWidth: 800,
                                          placeholder: Container(
                                              color: context.col.surfaceSoft),
                                          error: Container(
                                              color: context.col.surfaceSoft,
                                              child: Icon(
                                                  Icons
                                                      .image_not_supported_outlined,
                                                  size: 56,
                                                  color: context.col.ink4))));
                                },
                              ))),
                          if (product.images.length > 1)
                            Positioned(
                              bottom: 12,
                              left: 0,
                              right: 0,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _imageIndex,
                                builder: (context, cur, _) => Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                      product.images.length,
                                      (i) => GestureDetector(
                                            onTap: () =>
                                                _pageController.animateToPage(i,
                                                    duration: const Duration(
                                                        milliseconds: 300),
                                                    curve: Curves.easeInOut),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 200),
                                              margin: const EdgeInsets
                                                  .symmetric(horizontal: 3),
                                              width: i == cur ? 18 : 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: i == cur
                                                    ? AppColors.primary
                                                    : context.col.border,
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                            ),
                                          )),
                                ),
                              ),
                            ),
                          // Replaces the old "1/7" counter: the dots already say
                          // where you are, and nothing said the photo could be
                          // opened. The count moves to the viewer itself.
                          if (product.images.isNotEmpty)
                            PositionedDirectional(
                              start: 12,
                              bottom: 12,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => Navigator.of(context).push(
                                    ProductImageViewer.route(
                                        product.images, _imageIndex.value)),
                                child: Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.fullscreen_rounded,
                                      color: Colors.white, size: 20),
                                ),
                              ),
                            ),
                          // The campaign sticker on the photo, above the discount (Emad, 2026-11-16:
                          // it must be seen at a glance, not as a small tag under the seller).
                          // «بزنس مع باهي» members: «احفظ في مختاراتي», bottom-left of the photo (approved board A,
                          // 17 Dec). Nothing for other customers.
                          if (bizSaveOn)
                            Positioned(left: 16, bottom: 16, child: BizSaveProductIcon(product: product)),
                          if (product.campaign != null)
                            PositionedDirectional(
                              bottom: (displayPrice < product.price ? 52 : 14) + (bizSaveOn ? 56 : 0),
                              end: 10,
                              child: CampaignTag(
                                  campaign: product.campaign!,
                                  scale: 1.15,
                                  maxWidth: 200,
                                  logoWidth: 78),
                            ),
                          if (displayPrice < product.price)
                            PositionedDirectional(
                              bottom: bizSaveOn ? 72 : 20,
                              end: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.danger,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '-${((product.price - displayPrice) / product.price * 100).round()}%',
                                  // LTR so it reads «-30%», not «30%-» (studio 17 Dec).
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const BizOfferBar(),
                        // ── Thumbnail strip ───────────────────────────
                        if (product.images.length > 1)
                          SizedBox(
                            height: 62,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                              itemCount: product.images.length,
                              itemBuilder: (_, i) => GestureDetector(
                                onTap: () => _pageController.animateToPage(i,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut),
                                child: ValueListenableBuilder<int>(
                                  valueListenable: _imageIndex,
                                  // The image itself never changes with the
                                  // selection, so it is built once as `child`.
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(7),
                                    child: OptimizedNetworkImage(
                                        url: product.images[i],
                                        fit: BoxFit.cover,
                                        memCacheWidth: 140,
                                        variantWidth: 400,
                                        error: Container(
                                            color: context.col.surfaceSoft)),
                                  ),
                                  builder: (context, cur, thumb) => Container(
                                    width: 46,
                                    height: 46,
                                    margin: const EdgeInsetsDirectional.only(
                                        start: 6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: i == cur
                                              ? AppColors.primary
                                              : context.col.border,
                                          width: i == cur ? 2 : 1),
                                    ),
                                    child: thumb,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        const SizedBox(height: 10),

                        // ── Card 1: Title, price, rating ─────────────
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.col.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.col.border),
                            boxShadow: AppShadows.shadowLifted,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Brand / vendor name — tappable
                              if (product.brand != null &&
                                  product.brand!.isNotEmpty)
                                GestureDetector(
                                  onTap: () => safePush(context,
                                      '/search/results?q=&brand=${Uri.encodeComponent(product.brand!)}'),
                                  child: Text(product.brand!,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary)),
                                )
                              else if (product.vendor != null)
                                GestureDetector(
                                  // A white-label shop has no store page (404): name only.
                                  onTap: product.vendor!.anonymous
                                      ? null
                                      : () => safePush(context,
                                          '/vendors/${product.vendor!.id}'),
                                  child: Text(
                                      isAr
                                          ? (product.vendor!.storeNameAr
                                                  .isNotEmpty
                                              ? product.vendor!.storeNameAr
                                              : product.vendor!.storeName)
                                          : product.vendor!.storeName,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary)),
                                ),
                              const SizedBox(height: 6),
                              Text(name,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      height: 1.3)),
                              const SizedBox(height: 10),
                              // Full 5-star rating — hide if no reviews yet
                              if (product.averageRating != null &&
                                  product.reviewsCount != null &&
                                  product.reviewsCount! > 0)
                                GestureDetector(
                                  onTap: () => safePush(context,
                                      '/product/${product.id}/reviews'),
                                  child: Row(children: [
                                    RatingBarIndicator(
                                      rating: product.averageRating!,
                                      itemSize: 16,
                                      itemCount: 5,
                                      itemBuilder: (_, __) => const Icon(
                                          Icons.star_rounded,
                                          color: AppColors.gold),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                        product.averageRating!
                                            .toStringAsFixed(1),
                                        style: const TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(width: 4),
                                    Text('(${product.reviewsCount})',
                                        style: TextStyle(
                                            color: context.col.ink3,
                                            fontSize: 12)),
                                    if (product.soldCount != null &&
                                        product.soldCount! > 0) ...[
                                      Padding(
                                        padding:
                                            EdgeInsets.symmetric(horizontal: 6),
                                        child: Text('·',
                                            style: TextStyle(
                                                color: context.col.ink3)),
                                      ),
                                      Text(context.s.nSold(product.soldCount!),
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: context.col.ink2)),
                                    ],
                                  ]),
                                ),
                              const SizedBox(height: 14),
                              // Price — baseline aligned
                              // Wrap (not Row): price + struck price + save pill is ~300pt
                              // and overflowed at 320dp. End-aligned per run keeps the
                              // single-line look identical to the old baseline Row.
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.end,
                                children: [
                                  if (showRange) ...[
                                    Text(
                                        '${fmtPrice(varMinPrice!)} - ${fmtPrice(varMaxPrice!)} ${context.s.lydUnit}',
                                        style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: context.col.ink0)),
                                  ] else ...[
                                    Text(
                                        '${fmtPrice(displayPrice)} ${context.s.lydUnit}',
                                        style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 26,
                                            fontWeight: FontWeight.w800,
                                            color: context.col.ink0)),
                                    if (displayPrice < product.price) ...[
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 3),
                                        child: Text(
                                            '${fmtPrice(product.price)} ${context.s.lydUnit}',
                                            style: TextStyle(
                                                fontFamily: 'PlusJakartaSans',
                                                fontSize: 15,
                                                color: context.col.ink3,
                                                decoration:
                                                    TextDecoration.lineThrough,
                                                decorationColor:
                                                    context.col.ink3)),
                                      ),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 3),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(
                                              color: AppColors.danger
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                          child: Text(
                                              '${context.s.saveAmountPrefix} ${fmtPrice(product.price - displayPrice)} ${context.s.lydUnit}',
                                              style: const TextStyle(
                                                  color: AppColors.danger,
                                                  fontFamily: 'Manrope',
                                                  fontFamilyFallback: [
                                                    'Tajawal'
                                                  ],
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                              // «بزنس مع باهي»: a member's reward on this product (S7), or the 10% a
                              // promoter's link brought her.
                              BizProductRewardLine(productId: product.id, product: product, variationId: _selectedVariation?.id),
                              const BizOfferLine(),
                              // Stock indicator
                              const SizedBox(height: 10),
                              Row(children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                      color: effectiveInStock
                                          ? (effectiveLowStock
                                              ? AppColors.warn
                                              : AppColors.primary)
                                          : AppColors.danger,
                                      shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  effectiveInStock
                                      ? (effectiveLowStock
                                          ? context.s.lowStockN(_effQty!)
                                          : context.s.inStock)
                                      : context.s.outOfStock,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: effectiveInStock
                                          ? (effectiveLowStock
                                              ? AppColors.warn
                                              // «متوفّر»: tiffany-dark, no green (studio 17 Dec).
                                              : AppColors.teal700)
                                          : AppColors.danger),
                                ),
                              ]),
                            ],
                          ),
                        ),

                        // ── Card 2: Size/Variations + Qty ────────────
                        const SizedBox(height: 10),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.col.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.col.border),
                            boxShadow: AppShadows.shadowLifted,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Product family (2026-11-15): the same item in other colours /
                              // capacities / models, each its own product; a tap opens it.
                              if (family != null) ...[
                                _FamilyOptions(family: family, onSelect: _switchTo),
                                const SizedBox(height: 4),
                                Divider(height: 1, color: context.col.border),
                                const SizedBox(height: 12),
                              ],
                              if (product.variations.isEmpty &&
                                  product.productAttributes.isNotEmpty) ...[
                                _ProductAttributesDisplay(product: product),
                                const SizedBox(height: 12),
                                Divider(height: 1, color: context.col.border),
                                const SizedBox(height: 12),
                              ],
                              if (product.variations.isNotEmpty) ...[
                                _VariationPicker(
                                  product: product,
                                  selections: _selections,
                                  onChanged: (type, value) {
                                    setState(() => _selections[type] = value);
                                    _trySelectVariation(product);
                                  },
                                ),
                                const SizedBox(height: 4),
                                Divider(height: 1, color: context.col.border),
                                const SizedBox(height: 12),
                              ],
                              _QtySelector(
                                qty: _qty,
                                onChanged: (v) => setState(() => _qty = v),
                                enabled: product.purchasable &&
                                    (product.variations.isNotEmpty
                                        ? (_selectedVariation?.inStock ?? false)
                                        : product.inStock),
                                max: () {
                                  if (!product.manageStock) return 10;
                                  if (product.variations.isNotEmpty) {
                                    final varQty =
                                        _selectedVariation?.stockQuantity;
                                    return (varQty != null && varQty > 0)
                                        ? varQty
                                        : 1;
                                  }
                                  final prodQty = product.stockQuantity;
                                  return (prodQty != null && prodQty > 0)
                                      ? prodQty
                                      : 10;
                                }(),
                              ),
                            ],
                          ),
                        ),

                        // ── Card 3: Trust + Delivery ──────────────────
                        const SizedBox(height: 10),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.col.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.col.border),
                            boxShadow: AppShadows.shadowLifted,
                          ),
                          child: Column(children: [
                            if (product.fulfilledByBaahy) ...[
                              Row(children: [
                                const BaahyPlusBadge(
                                    height: 16, tappable: true),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(context.s.deliveredDirect,
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: context.col.ink2)),
                                ),
                                Icon(Icons.info_outline_rounded,
                                    size: 14, color: context.col.ink3),
                              ]),
                              const SizedBox(height: 12),
                              Divider(height: 1, color: context.col.border),
                              const SizedBox(height: 12),
                            ],
                            const _DeliveryCard(),
                            // The seller's holiday switch: still orderable, ships from this day.
                            if (product.shipsAfter != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(10)),
                                child: Text(
                                  () {
                                    const ar = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
                                    const arM = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
                                    const en = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
                                    const enM = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
                                    final d = product.shipsAfter!;
                                    return context.isAr
                                        ? 'يُشحن هذا المنتج ابتداءً من ${ar[d.weekday - 1]} ${d.day} ${arM[d.month - 1]}.'
                                        : 'This item ships from ${en[d.weekday - 1]} ${d.day} ${enM[d.month - 1]}.';
                                  }(),
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF9A5B00)),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Divider(height: 1, color: context.col.border),
                            const SizedBox(height: 12),
                            Row(children: [
                              Icon(Icons.shield_outlined,
                                  size: 15, color: context.col.ink3),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(context.s.trustedSellers,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.col.ink2,
                                        height: 1.4)),
                              ),
                            ]),
                            // Personal item (2026-11-19): returned only when damaged, expired or
                            // wrong. Null while the server switch is off, so nothing shows then.
                            if (product.returnRule case final rule?) ...[
                              const SizedBox(height: 10),
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.lock_outline_rounded,
                                        size: 15, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(rule.note(isAr),
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: context.col.ink2,
                                              height: 1.4)),
                                    ),
                                  ]),
                            ],
                            const SizedBox(height: 14),
                            Divider(height: 1, color: context.col.border),
                            const SizedBox(height: 12),
                            _TrustPills(personal: product.returnRule != null),
                          ]),
                        ),

                        // ── Card 4: Description + SKU ────────────────
                        if (_descText(product, isAr).isNotEmpty ||
                            product.sku != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: context.col.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.col.border),
                              boxShadow: AppShadows.shadowLifted,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_descText(product, isAr).isNotEmpty) ...[
                                  Text(context.s.description,
                                      textAlign: TextAlign.start,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 8),
                                  Text(_descText(product, isAr),
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                          fontSize: 14,
                                          color: context.col.ink2,
                                          height: 1.6)),
                                  if (product.sku != null) ...[
                                    const SizedBox(height: 12),
                                    Divider(
                                        height: 1, color: context.col.border),
                                  ],
                                ],
                                if (product.sku != null) ...[
                                  const SizedBox(height: 10),
                                  Row(children: [
                                    Text(isAr ? 'كود المنتج:' : 'SKU:',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: context.col.ink2)),
                                    const SizedBox(width: 8),
                                    Text(product.sku!,
                                        style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 13,
                                            color: context.col.ink3)),
                                  ]),
                                ],
                              ],
                            ),
                          ),
                        ],

                        // ── Card 4: Vendor ────────────────────────────
                        if (product.vendor != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: context.col.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.col.border),
                              boxShadow: AppShadows.shadowLifted,
                            ),
                            child: _VendorRow(vendor: product.vendor!),
                          ),
                        ],

                        // ── Complementary products (sister categories) ──
                        if (product.category != null)
                          _FrequentlyBoughtTogether(
                            mainProduct: product,
                            categoryId: product.category!.id,
                            lazyLoad: _lazyTriggered,
                          ),

                        // ── Reviews snippet ─────────────────────────
                        _ReviewsSnippet(
                            productId: product.id,
                            count: product.reviewsCount ?? 0,
                            rating: product.averageRating ?? 0,
                            lazyLoad: _lazyTriggered),

                        // ── You may also like ────────────────────────
                        _YouMayAlsoLike(
                          productId: product.id,
                          categoryId: product.category?.id,
                          lazyLoad: _lazyTriggered,
                        ),

                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ],
              ),

              // ── Share + Wishlist overlay (above PageView to avoid gesture conflicts) ──
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4, end: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // «شارك واربح» for a member with a reward on it; the plain share otherwise.
                          onTap: () async {
                            if (await bizShareProduct(context, ref, product, variationId: _selectedVariation?.id)) return;
                            if (!context.mounted) return;
                            await SharePlus.instance.share(ShareParams(
                                text:
                                    '${context.isAr ? product.nameAr : product.name}\nhttps://baahy.com/products/${product.id}'));
                          },
                          // 1pt transparent ring inside the tap target => 40x40 hit area
                          child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 3)
                                  .add(const EdgeInsets.all(1)),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.col.surface
                                      .withValues(alpha: 0.95),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: context.col.border),
                                  boxShadow: AppShadows.shadowLifted,
                                ),
                                child: Icon(Icons.ios_share,
                                    size: 20, color: context.col.ink0),
                              )),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => ref
                              .read(wishlistProvider.notifier)
                              .toggle(product.id),
                          // 1pt transparent ring inside the tap target => 40x40 hit area
                          child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 3)
                                  .add(const EdgeInsets.all(1)),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.col.surface
                                      .withValues(alpha: 0.95),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: context.col.border),
                                  boxShadow: AppShadows.shadowLifted,
                                ),
                                child: Icon(
                                  inWishlist
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_outline,
                                  size: 20,
                                  color: inWishlist
                                      ? AppColors.danger
                                      : context.col.ink0,
                                ),
                              )),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Bottom buy bar ──────────────────────────────────────
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                      16, 10, 16, MediaQuery.of(context).padding.bottom + 10),
                  decoration: BoxDecoration(
                    color: context.col.surface.withValues(alpha: 0.97),
                    boxShadow: AppShadows.shadowPop,
                    border: Border(top: BorderSide(color: context.col.border)),
                  ),
                  // Not for sale: say so, and offer no add-to-cart or notify-me.
                  child: !product.purchasable
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: context.col.surfaceSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.col.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 18, color: context.col.ink2),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(context.s.productUnavailable,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontFamilyFallback: const ['Tajawal'],
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: context.col.ink1)),
                              ),
                            ],
                          ),
                        )
                      : product.inStock
                      ? Row(children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(context.s.priceLabel,
                                  style: TextStyle(
                                      fontSize: 10, color: context.col.ink3)),
                              Text(
                                  '${fmtPrice(displayPrice)} ${context.s.lydUnit}',
                                  style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _addToCart(product),
                              icon: const Icon(Icons.shopping_cart_outlined,
                                  size: 18, color: Colors.white),
                              label: Text(context.s.addToCart,
                                  style: const TextStyle(
                                      fontFamily: 'Manrope',
                                      fontFamilyFallback: ['Tajawal'],
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ])
                      : SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _notifyMe(product.id),
                            icon: const Icon(Icons.notifications_outlined,
                                size: 18),
                            label: Text(context.s.notifyMe,
                                style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontFamilyFallback: ['Tajawal'],
                                    fontWeight: FontWeight.w700)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
       ),
        // The chosen colour / size is loading: a thin line, the page stays as it is.
        if (switching)
          Positioned(
            top: MediaQuery.of(context).padding.top,
            left: 0,
            right: 0,
            child: const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
                backgroundColor: Colors.transparent),
          ),
      ]),
    );
  }
}

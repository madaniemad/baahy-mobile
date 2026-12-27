import 'package:flutter/material.dart';
import 'sell_banner.dart';
import '../../../shared/widgets/store_logo_placeholder.dart';
import '../../../shared/widgets/optimized_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/product.dart';
import '../../../core/providers/zone_provider.dart';
import '../../../core/utils/arabic_text.dart';
import '../../../core/utils/l10n.dart';
import '../../../core/utils/navigation.dart';
import '../../../shared/theme/app_theme.dart';

/// A store as the browse list needs it: the vendor plus how many products it sells.
class StoreEntry {
  final Vendor vendor;
  final int productsCount;
  final int reviewsCount;

  /// Root departments the store has visible products in: (arabic name, english name).
  final List<(String, String)> departments;
  const StoreEntry(this.vendor, this.productsCount,
      {this.reviewsCount = 0, this.departments = const []});
}

/// Biggest shelves first; ties broken deterministically (Dart's sort is not stable):
/// store name in the current language (normalised Arabic key, or lower-case English),
/// then vendor id.
int compareStoreEntries(StoreEntry a, StoreEntry b, {required bool isAr}) {
  final byCount = b.productsCount.compareTo(a.productsCount);
  if (byCount != 0) return byCount;
  String key(Vendor v) => isAr
      ? normalizeArabic(v.storeNameAr.isNotEmpty ? v.storeNameAr : v.storeName)
      : (v.storeName.isNotEmpty ? v.storeName : v.storeNameAr).toLowerCase();
  final byName = key(a.vendor).compareTo(key(b.vendor));
  if (byName != 0) return byName;
  return a.vendor.id.compareTo(b.vendor.id);
}

/// Active stores, optionally narrowed to those selling in a root category.
/// Stores with nothing to sell are dropped here as well as on the server.
final storesProvider =
    FutureProvider.family<List<StoreEntry>, int?>((ref, categoryId) async {
  // Her area decides which stores are listed (catalogue radius): a new area loads the list again.
  ref.watch(zoneProvider);
  try {
    final res = await ApiClient.instance.dio.get('/vendors', queryParameters: {
      'per_page': 500,
      'has_products': 1,
      // App list: the server drops stores staff switched off (Vendors > "Hide from the app's Stores list").
      'app_list': 1,
      if (categoryId != null) 'category_id': categoryId,
    });
    final raw = res.data?['data'];
    final list = (raw is Map ? raw['data'] : raw) as List? ?? const [];
    final out = <StoreEntry>[];
    for (final j in list) {
      if (j is! Map<String, dynamic>) continue;
      try {
        final count = (j['products_count'] as num?)?.toInt() ?? 0;
        if (count <= 0) continue;
        final deps = <(String, String)>[];
        for (final c in (j['main_categories'] as List? ?? const [])) {
          if (c is! Map) continue;
          final en = (c['name'] ?? '').toString();
          final ar = (c['name_ar'] ?? '').toString();
          if (en.isNotEmpty || ar.isNotEmpty)
            deps.add((ar.isNotEmpty ? ar : en, en.isNotEmpty ? en : ar));
        }
        out.add(StoreEntry(
          Vendor.fromJson(j),
          count,
          reviewsCount: (j['reviews_count'] as num?)?.toInt() ?? 0,
          departments: deps,
        ));
      } catch (e, st) {
        Sentry.captureException(e, stackTrace: st);
      }
    }
    // Biggest shelves first — the stores a shopper is most likely to want.
    out.sort((a, b) => compareStoreEntries(a, b, isAr: true));
    return out;
  } catch (e, st) {
    Sentry.captureException(e, stackTrace: st);
    rethrow;
  }
});

/// Up to three product photos for a store with no banner of its own, from the chosen
/// department when one is selected so the strip matches the filter.
final storePreviewProvider =
    FutureProvider.family<List<String>, (int, int?)>((ref, key) async {
  final (vendorId, categoryId) = key;
  try {
    final res = await ApiClient.instance.dio.get('/products', queryParameters: {
      'vendor_id': vendorId,
      'per_page': 3,
      'has_image': 1,
      if (categoryId != null) 'category_id': categoryId,
    });
    final list = res.data?['data']?['data'] as List? ?? const [];
    final out = <String>[];
    for (final p in list) {
      if (p is! Map<String, dynamic>) continue;
      try {
        final img = Product.fromJson(p).firstImage;
        if (img != null && img.isNotEmpty) out.add(img);
      } catch (_) {}
    }
    return out;
  } catch (_) {
    return const [];
  }
});

/// The "المتاجر" tab of the browse screen: filter chips by department, then one
/// card per store that opens its storefront at /vendors/:id.
class StoresTab extends ConsumerStatefulWidget {
  final List<Category> categories;
  final String query;
  const StoresTab({super.key, required this.categories, required this.query});

  @override
  ConsumerState<StoresTab> createState() => _StoresTabState();
}

class _StoresTabState extends ConsumerState<StoresTab> {
  int? _categoryId;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    final stores = ref.watch(storesProvider(_categoryId));
    final q = widget.query;

    return RefreshIndicator(
      color: AppColors.teal,
      onRefresh: () async {
        ref.invalidate(storesProvider(_categoryId));
        await ref
            .read(storesProvider(_categoryId).future)
            .catchError((_) => <StoreEntry>[]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
            child: Text(
              context.s.storesTab,
              textAlign: isAr ? TextAlign.right : TextAlign.left,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.col.ink0,
                fontFamily: 'Manrope',
                fontFamilyFallback: const ['Tajawal'],
              ),
            ),
          ),
          if (widget.categories.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _FilterChip(
                    label: context.s.all,
                    selected: _categoryId == null,
                    onTap: () => setState(() => _categoryId = null),
                  ),
                  for (final c in widget.categories)
                    _FilterChip(
                      label: isAr && c.nameAr.isNotEmpty ? c.nameAr : c.name,
                      selected: _categoryId == c.id,
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          ...stores.when(
            loading: () => const [
              SizedBox(
                height: 220,
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.teal)),
              ),
            ],
            error: (_, __) => [
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Text(context.s.loadStoresFailed,
                      style: TextStyle(color: context.col.ink3)),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(storesProvider(_categoryId)),
                    child: Text(context.s.retry),
                  ),
                ]),
              ),
            ],
            data: (all) {
              // Re-sort in the current language so ties follow the visible names.
              final sorted = [...all]
                ..sort((a, b) => compareStoreEntries(a, b, isAr: isAr));
              final shown = normalizeArabic(q).isEmpty
                  ? sorted
                  : sorted
                      .where((e) =>
                          matchesArabic(e.vendor.storeNameAr, q) ||
                          matchesArabic(e.vendor.storeName, q))
                      .toList();
              if (shown.isEmpty) {
                return [
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(context.s.noStoresFound,
                          style: TextStyle(color: context.col.ink3)),
                    ),
                  ),
                ];
              }
              // The "open your store" invite sits in the middle of the list (after the 2nd store when
              // the list is short), so it is seen without scrolling to the end.
              final bannerAt =
                  shown.length >= 3 ? (shown.length / 2).ceil() : shown.length;
              return [
                for (int i = 0; i < shown.length; i++) ...[
                  if (i == bannerAt)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: SellOnBaahyBanner(),
                    ),
                  _StoreCard(
                    entry: shown[i],
                    categoryId: _categoryId,
                    key: ValueKey('${shown[i].vendor.id}-$_categoryId'),
                  ),
                ],
                if (bannerAt >= shown.length)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: SellOnBaahyBanner(),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsetsDirectional.only(end: 8),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // Shop-page category carousel: grey outline, empty; selected = solid tiffany.
            color: AppColors.catTabBg(context, selected),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.catTabBorder(context, selected)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: AppColors.catTabText(context, selected),
              fontFamily: 'Manrope',
              fontFamilyFallback: const ['Tajawal'],
            ),
          ),
        ),
      );
}

class _StoreCard extends ConsumerWidget {
  final StoreEntry entry;
  final int? categoryId;
  const _StoreCard({required this.entry, this.categoryId, super.key});

  static const _maxChips = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = context.isAr;
    final v = entry.vendor;
    final name = isAr && v.storeNameAr.isNotEmpty ? v.storeNameAr : v.storeName;
    final rating = v.averageRating ?? 0;
    final hasReviews = entry.reviewsCount > 0 && rating > 0;
    final deps = entry.departments;
    final shown = deps.take(_maxChips).toList();
    final more = deps.length - shown.length;
    final hasLogo = (v.circleLogo ?? '').isNotEmpty;

    // One card = banner (logo badge over its corner), then the name with stars, then the
    // departments the store sells in. Generous space below, no divider lines.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => safePush(context, '/vendors/${v.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                // 3:1 = the shape store banners are designed at (1920×640), so the whole banner shows.
                // 2.6 cut ~7% off each side and NYX's lettering (Emad 2026-11-13).
                aspectRatio: 3.0,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _StoreVisual(vendor: v, categoryId: categoryId),
                    PositionedDirectional(
                      start: 10,
                      bottom: 10,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: hasLogo
                              ? CachedNetworkImage(
                                  imageUrl: v.circleLogo!,
                                  // contain: a wide logo is never cut by the circle.
                                  fit: BoxFit.contain,
                                  memCacheWidth: 120,
                                  errorWidget: (_, __, ___) =>
                                      const StoreLogoPlaceholder(),
                                )
                              : const StoreLogoPlaceholder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Name on the start side, the departments on the end side of the SAME line, both
            // starting at the same distance from the banner
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  fit: FlexFit.loose,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        // cap only when departments share the line, so a lone name never truncates early
                        maxWidth: deps.isEmpty
                            ? double.infinity
                            : (MediaQuery.sizeOf(context).width - 24) * 0.42),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: context.col.ink0,
                        fontFamily: 'Manrope',
                        fontFamilyFallback: const ['Tajawal'],
                      ),
                    ),
                  ),
                ),
                if (deps.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < shown.length; i++)
                              Flexible(
                                child: Padding(
                                  padding: EdgeInsetsDirectional.only(
                                      start: i == 0 ? 0 : 6),
                                  child: _DeptChip(
                                      label: isAr ? shown[i].$1 : shown[i].$2),
                                ),
                              ),
                            if (more > 0)
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(start: 6),
                                child: _DeptChip(label: '\u200E+$more'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            // Review stars (outline when the store has no reviews yet)
            Row(children: [
              for (int i = 1; i <= 5; i++)
                Icon(
                  hasReviews && i <= rating.round()
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 16,
                  color: hasReviews && i <= rating.round()
                      ? AppColors.gold
                      : context.col.ink3,
                ),
              const SizedBox(width: 6),
              Text(
                hasReviews
                    ? '${rating.toStringAsFixed(1)} (${entry.reviewsCount})'
                    : context.s.noReviews,
                style: TextStyle(
                  fontSize: 12,
                  color: context.col.ink3,
                  fontFamily: 'Manrope',
                  fontFamilyFallback: const ['Tajawal'],
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// A small, non-interactive label for one of the store's main departments.
class _DeptChip extends StatelessWidget {
  final String label;
  const _DeptChip({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: context.col.surfaceSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.col.border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: context.col.ink1,
            fontFamily: 'Manrope',
            fontFamilyFallback: const ['Tajawal'],
          ),
        ),
      );
}

/// The store's own banner when it has one, otherwise a strip of its products.
class _StoreVisual extends ConsumerWidget {
  final Vendor vendor;
  final int? categoryId;
  const _StoreVisual({required this.vendor, this.categoryId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg = context.col.surfaceSoft;
    if (vendor.banner != null && vendor.banner!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: vendor.banner!,
        fit: BoxFit.cover,
        memCacheWidth: 900,
        placeholder: (_, __) => ColoredBox(color: bg),
        errorWidget: (_, __, ___) => ColoredBox(color: bg),
      );
    }
    final imgs =
        ref.watch(storePreviewProvider((vendor.id, categoryId))).valueOrNull;
    if (imgs == null || imgs.isEmpty) {
      return ColoredBox(
        color: bg,
        child: Center(
          child: Icon(Icons.storefront_outlined,
              size: 40, color: context.col.ink3),
        ),
      );
    }
    return ColoredBox(
      color: bg,
      child: Row(
        children: [
          for (int i = 0; i < imgs.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: OptimizedNetworkImage(
                url: imgs[i],
                fit: BoxFit.cover,
                height: double.infinity,
                memCacheWidth: 400,
                variantWidth: 400,
                error: const SizedBox.shrink(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

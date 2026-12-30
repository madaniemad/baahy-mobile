import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/models/product.dart';
import '../../core/providers/wishlist_provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/utils/format.dart';
import '../../core/utils/image_url.dart';
import '../../core/utils/l10n.dart';
import '../../core/utils/navigation.dart';
import '../theme/app_theme.dart';
import 'product_badges.dart';

class ProductCard extends ConsumerWidget {
  final Product product;
  final double? width;
  /// A picker's own tap (the exchange picker, 30 Dec 2026); null = open the product page.
  final VoidCallback? onTap;
  /// Off in a picker, where the heart is not the point of the screen.
  final bool showWishlist;
  const ProductCard({required this.product, this.width, this.onTap, this.showWishlist = true, super.key});

  // IDs of clothing/fashion categories — use object-cover for these.
  // Women Clothing(2)+subs(3-13), Men Clothing(26)+subs(27-34),
  // Girls Fashion(47), Girls Clothing(48), Boys Fashion(50), Boys Clothing(51),
  // Baby Fashion(53)+subs(54,55)
  static const _clothingIds = {
    2,  3,  4,  5,  6,  7,  8,  9,  10, 11, 12, 13,
    26, 27, 28, 29, 30, 31, 32, 33, 34,
    47, 48, 50, 51,
    53, 54, 55,
  };

  static bool _isFashionName(String nameAr) {
    if (nameAr.contains('ملاب') || nameAr.contains('أزياء')) {
      // Exclude non-clothing sub-types within fashion parents
      if (nameAr.contains('أحذية') || nameAr.contains('حقائب')) return false;
      return true;
    }
    return false;
  }

  static BoxFit _imageFit(Product p) {
    final cat = p.category;
    if (cat == null) return BoxFit.contain;
    if (_clothingIds.contains(cat.id)) return BoxFit.cover;
    if (cat.parentId != null && _clothingIds.contains(cat.parentId)) return BoxFit.cover;
    if (cat.parent != null && _clothingIds.contains(cat.parent!.id)) return BoxFit.cover;
    // Name-based fallback for any Arabic fashion/clothing category not explicitly listed
    if (_isFashionName(cat.nameAr)) return BoxFit.cover;
    if (cat.parent != null && _isFashionName(cat.parent!.nameAr)) return BoxFit.cover;
    return BoxFit.contain;
  }

  static Widget _buildProductImage(Product p, Color bgColor,
      {Color? placeholderColor, required Color iconColor}) {
    final fit = _imageFit(p);
    final ph = placeholderColor ?? bgColor;
    Widget img = p.firstImage != null
        ? CachedNetworkImage(
            // Pre-generated 400px WebP (~35 KB) instead of the full-res original
            // (~500 KB). A 20-card grid drops from ~10 MB to ~1 MB — the
            // difference between 3 minutes and 20 seconds on Libyan 3G.
            imageUrl: optimizeImg(p.firstImage!, width: 400),
            fit: fit,
            memCacheWidth: 400,
            placeholder: (_, __) => Container(color: ph),
            // A variant can legitimately be missing (broken source image, or the
            // generation batch hasn't reached it). Fall back to the original
            // rather than showing a broken box.
            errorWidget: (_, __, ___) => CachedNetworkImage(
              imageUrl: p.firstImage!,
              fit: fit,
              memCacheWidth: 400,
              placeholder: (_, __) => Container(color: ph),
              errorWidget: (_, __, ___) => Container(
                color: ph,
                child: Icon(Icons.image_not_supported_outlined, color: iconColor, size: 28),
              ),
            ),
          )
        : Container(
            color: ph,
            child: Icon(Icons.image_outlined, color: iconColor),
          );
    img = ColorFiltered(
      colorFilter: ColorFilter.mode(bgColor, BlendMode.multiply),
      child: img,
    );
    return img;
  }

  static String _decode(String s) => s
      .replaceAll('&amp;', '&').replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>').replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'").replaceAll('&nbsp;', ' ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = context.isAr;
    final rawName = isAr ? product.nameAr : product.name;
    final _brandRaw = product.brand != null && product.brand!.isNotEmpty
        ? _decode(product.brand!)
        : product.vendor != null
            ? _decode(isAr ? product.vendor!.storeNameAr : product.vendor!.storeName)
            : null;
    final rawBrand = (_brandRaw != null && _brandRaw.isNotEmpty) ? _brandRaw : null;
    final name = rawName;
    // .select so only the card whose membership changed rebuilds — not every mounted
    // card on every wishlist toggle (the Set identity changes on each toggle).
    final inWishlist = ref.watch(wishlistProvider.select((s) => s.contains(product.id)));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imagePlaceholder = isDark ? context.col.surfaceSoft : context.col.cardImageBg;

    return GestureDetector(
      onTap: onTap ?? () => safePush(context, '/product/${product.id}'),
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.col.surface,
          borderRadius: AppRadius.cardRadius,
          border: Border.all(color: context.col.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
                  child: Container(
                    color: imagePlaceholder,
                    child: AspectRatio(
                      aspectRatio: 0.8,
                      child: _buildProductImage(product, context.col.cardImageBg,
                          placeholderColor: imagePlaceholder,
                          iconColor: context.col.ink4),
                    ),
                  ),
                ),
                if (showWishlist) Positioned(
                  // 3 = 8 - 5: the button is a 40x40 hit area around the 30pt circle.
                  top: 3,
                  right: isAr ? null : 3,
                  left: isAr ? 3 : null,
                  child: _WishlistButton(productId: product.id, inWishlist: inWishlist),
                ),
                if (product.hasDiscount)
                  Positioned(
                    top: 8,
                    left: isAr ? null : 8,
                    right: isAr ? 8 : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '-${product.discountPercent}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                // The campaign tag sits on the bottom end corner of the photo.
                if (product.campaign != null)
                  PositionedDirectional(
                    bottom: 8,
                    end: 8,
                    child: CampaignTag(campaign: product.campaign!, maxWidth: 96),
                  ),
                if (!product.inStock)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
                      child: Container(
                        color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.45),
                        alignment: Alignment.center,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? context.col.surface : AppColors.ink0,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            context.tr('نفدت الكمية', 'OUT OF STOCK'),
                            style: TextStyle(
                              color: isDark ? context.col.ink0 : Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              // Fixed-height name box (38) fits two lines up to ~1.1x text scale;
              // clamp so a larger system font can't spill a second line into the badge.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    // Two lines at fontSize 13 x height 1.3 = 33.8, so the old
                    // 34 left 0.2px of headroom — and Tajawal's metrics are
                    // patched taller (ascent 820, USE_TYPO_METRICS) to centre
                    // Arabic, so a 2-line Arabic name overflowed and got sliced
                    // by the badge below it. 38 gives it real room.
                    height: 38,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (rawBrand != null) ...[
                            TextSpan(
                              text: '$rawBrand ',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: context.col.ink0,
                                height: 1.3,
                              ),
                            ),
                          ],
                          TextSpan(
                            text: name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: context.col.ink1,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 5),
                  // Badge first — always reserve the row height so cards stay equal
                  // height when a product has no badge (empty space instead of collapsing).
                  Builder(builder: (_) {
                    final badges = resolveProductBadges(product);
                    if (badges.isEmpty) return const SizedBox(height: 20);
                    return RotatingProductBadges(badges: badges);
                  }),
                  const SizedBox(height: 5),
                  _StarRating(
                    rating: product.averageRating,
                    count: product.reviewsCount ?? 0,
                  ),
                  const SizedBox(height: 5),
                  // scaleDown: 4-digit prices overflowed at 320dp; no change when it fits.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${fmtPrice(product.displayPrice)} ${context.s.lydUnit}',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.col.ink0,
                          height: 1.0,
                        ),
                      ),
                      if (product.hasDiscount) ...[
                        const SizedBox(width: 5),
                        Text(
                          fmtPrice(product.price),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 11,
                            color: AppColors.danger,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: AppColors.danger,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ],
                  ),
                  ),
                ],
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarRating extends StatelessWidget {
  final double? rating;
  final int count;
  const _StarRating({this.rating, required this.count});

  @override
  Widget build(BuildContext context) {
    final hasReviews = rating != null && count > 0;
    final filled = hasReviews ? rating!.round().clamp(0, 5) : 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 1; i <= 5; i++)
          Icon(Icons.star_rounded, size: 13,
            color: i <= filled ? AppColors.gold : context.col.border),
        if (hasReviews) ...[
          const SizedBox(width: 3),
          Text(rating!.toStringAsFixed(1),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
              color: context.col.ink1, height: 1.0)),
          const SizedBox(width: 2),
          Text('($count)',
            style: TextStyle(fontSize: 10, color: context.col.ink3, height: 1.0)),
        ],
      ],
    );
  }
}

class _WishlistButton extends ConsumerWidget {
  final int productId;
  final bool inWishlist;
  const _WishlistButton({required this.productId, required this.inWishlist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () async {
        final isLoggedIn = ref.read(authProvider).isLoggedIn;
        if (!isLoggedIn) {
          safePush(context, '/signin');
          return;
        }
        ref.read(wishlistProvider.notifier).toggle(productId);
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.shadowCard,
            ),
            child: Icon(
              inWishlist ? Icons.favorite_rounded : Icons.favorite_outline,
              size: 16,
              color: inWishlist ? AppColors.danger : context.col.ink3,
            ),
          ),
        ),
      ),
    );
  }
}


class ProductCardSkeleton extends StatelessWidget {
  final double? width;
  const ProductCardSkeleton({this.width, super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base      = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFE8E8E8);
    final highlight = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF5F5F5);
    final surface   = context.col.surface;
    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: AppRadius.cardRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 0.8, child: Container(color: base)),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmerBox(base, height: 12, width: double.infinity),
                  const SizedBox(height: 6),
                  _shimmerBox(base, height: 12, width: 80),
                  const SizedBox(height: 8),
                  _shimmerBox(base, height: 14, width: 60),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shimmerBox(Color c, {required double height, required double width}) =>
      Container(height: height, width: width, decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(4),
      ));
}

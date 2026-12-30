import '../../../core/providers/delivery_pin_provider.dart';
import '../../delivery_pin/delivery_pin.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/api/api_client.dart';
import '../../../core/providers/home_provider.dart';
import '../../../core/providers/campaign_provider.dart';
import '../../campaign/widgets/campaign_widgets.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/notifications_provider.dart';
import '../../../core/providers/recently_viewed_provider.dart';
import '../../../core/providers/banner_provider.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/providers/address_provider.dart';
import '../../../core/providers/app_pages_provider.dart';
import '../../../core/models/app_config.dart';
import '../../../core/models/product.dart';
import '../../../core/models/banner.dart';
import '../../../core/utils/banner_link.dart';
import '../../../core/utils/image_url.dart';
import '../../../core/utils/l10n.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/providers/wishlist_provider.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/product_card.dart';
import '../widgets/shop_by_store_section.dart';
import '../../vendor/widgets/stores_tab.dart' show storesProvider;
import '../../vendor/widgets/sell_banner.dart';
import '../../../core/utils/format.dart';
import '../../../core/providers/tier_provider.dart';
import '../../notifications/widgets/notifications_reminder.dart';
import '../../../core/models/tier_status.dart';
import '../../../core/providers/welcome_coupon_provider.dart';
import '../../../core/services/version_gate.dart';
import '../../../core/services/analytics_service.dart';
import '../../misc/force_update_screen.dart';
import '../../../core/providers/zone_provider.dart';
import '../../../core/utils/responsive.dart';
import '../../cards/cards_screens.dart' show CardsHomeStrip;
import 'package:sentry_flutter/sentry_flutter.dart';

part '../widgets/home_screen_widgets.dart';

class Brand {
  final int id;
  final String name;
  final String nameAr;
  final String imageUrl;
  final String link;
  const Brand(
      {required this.id,
      required this.name,
      required this.nameAr,
      required this.imageUrl,
      required this.link});
  factory Brand.fromJson(Map<String, dynamic> j) => Brand(
        id: j['id'] as int,
        name: j['name'] as String,
        nameAr: j['name_ar'] as String? ?? j['name'] as String,
        imageUrl: j['image_url'] as String? ?? '',
        link: j['link'] as String? ?? '',
      );
}

final _brandsProvider = FutureProvider<List<Brand>>((ref) async {
  // Brands with something to buy in her area (server, 28 Dec 2026): reload when the area changes.
  ref.watch(zoneProvider);
  try {
    final res = await ApiClient.instance.dio.get('/brands');
    final list = (res.data?['data'] as List?) ?? [];
    return list.map((e) => Brand.fromJson(e as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
});

bool _forceUpdateDialogShown = false;

/// Shows the force-update popup once, OVER the home page, if the splash flagged a
/// below-min-version install. Guarded so it fires a single time per app session.
void _maybeShowForceUpdate(BuildContext context, WidgetRef ref) {
  if (_forceUpdateDialogShown) return;
  final gate = ref.read(pendingForceUpdateProvider);
  if (gate?.forceUpdate != true) return;
  _forceUpdateDialogShown = true;
  final isAr = ref.read(localeProvider).languageCode == 'ar';
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) {
      showForceUpdateDialog(context,
          isAr: isAr,
          messageAr: gate!.messageAr,
          messageEn: gate.messageEn,
          storeUrl: gate.storeUrl);
    }
  });
}

bool _trackingKickoff = false;

/// Fire the iOS ATT prompt + Meta advertiser-tracking init once, after the user reaches
/// home (post-onboarding, in-context). Self-guarded inside Analytics too.
void _maybeInitTracking() {
  if (_trackingKickoff) return;
  _trackingKickoff = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Analytics.instance.initTracking();
  });
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    _maybeShowForceUpdate(context, ref);
    // Not while an update is required: iOS's tracking prompt would land on top of
    // the update popup (seen 2026-10-23). It runs on the next launch instead.
    if (ref.read(pendingForceUpdateProvider)?.forceUpdate != true) _maybeInitTracking();
    final home = ref.watch(homeProvider);
    final banners = ref.watch(bannersProvider);
    final config = ref.watch(appConfigProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.col.bg,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(_activeOrderProvider);
          ref.invalidate(storesProvider(null));
          await Future.wait([
            ref.read(homeProvider.notifier).fetch(),
            ref.read(recentlyViewedProvider.notifier).refreshFromServer(),
            ref.read(campaignProvider.notifier).refresh(),
          ]);
        },
        child: CustomScrollView(
          slivers: [
            // A little less gap under the status bar (Emad, 2026-11-16): on phones with a notch or
            // Dynamic Island the city and bell row moves 16pt up into the empty bottom of the
            // status-bar area, clear of the clock and icons. Phones without one keep it as it was.
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(context).copyWith(
                  top: MediaQuery.paddingOf(context).top > 40
                      ? MediaQuery.paddingOf(context).top - 16
                      : MediaQuery.paddingOf(context).top,
                ),
              ),
              child: SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor:
                  isDark ? context.col.surface : const Color(0xFF1FD7E2),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              toolbarHeight: 48, // two-line address row, option B (Emad 31 Dec 2026); was 28
              titleSpacing: 0,
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.none,
                background: Stack(fit: StackFit.expand, children: [
                  Container(
                      color: isDark
                          ? context.col.surface
                          : const Color(0xFF1FD7E2)),
                  Opacity(
                    opacity: isDark ? 0.07 : 0.28,
                    child: Image.asset(
                      'assets/images/onb-pattern.png',
                      fit: BoxFit.cover,
                      cacheWidth: 600,
                      color: isDark ? Colors.white : null,
                      colorBlendMode: isDark ? BlendMode.srcIn : null,
                    ),
                  ),
                ]),
              ),
              title: Padding(
                // Same layout as the Arabic (RTL) one in English: 16 on the city-label side,
                // 8 on the bell side (the bell carries its own 32pt box).
                padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
                child: Row(children: [
                  const Expanded(child: _CityLabel()),
                  // While a campaign runs Wishlist leaves the bottom bar and takes the bell's place
                  // (Emad, 2026-11-16); notifications stay in Account (bell + menu row with count).
                  ref.watch(currentCampaignProvider.select((c) => c != null && !c.hasEnded))
                      ? const _WishlistTopButton()
                      : const _NotificationBell(),
                ]),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(50),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  child: GestureDetector(
                    onTap: () => safePush(context, '/search'),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? context.col.surfaceSoft : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: context.col.borderStrong, width: 1.0),
                      ),
                      child: Row(children: [
                        Icon(Icons.search, size: 17, color: context.col.ink1),
                        const SizedBox(width: 7),
                        Expanded(child: _SearchHintText()),
                        GestureDetector(
                          onTap: () => safePush(context, '/search/camera'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.camera_alt_outlined,
                                size: 17, color: context.col.ink1),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            ),
            // ── Running campaign (Baahy Friday …): first thing under the search bar ──
            // Renders nothing while no campaign is running.
            const SliverToBoxAdapter(child: CampaignHomeStrip()),

            // ── Seasonal cashback banner ────────────────────────────────────
            if (config.seasonalEnabled)
              SliverToBoxAdapter(
                child: _SeasonalBanner(config: config),
              ),

            if ((home.loading &&
                    home.featured.isEmpty &&
                    home.newArrivals.isEmpty) ||
                !banners.initialized)
              const SliverFillRemaining(child: _HomeSkeleton())
            else ...[
              // Active order strip + rewards nudge carousel
              const SliverToBoxAdapter(child: _ActiveOrderStrip()),

              // The first-order offer now rides in the strip above (2026-11-17), not as its own banner.

              // Notifications off: at most once a week (signed in — a guest's phone is only
              // registered after sign-in anyway).
              if (ref.watch(authProvider).isLoggedIn)
                const SliverToBoxAdapter(child: NotificationsReminder.home()),

              // Hero banner slider (real data from /api/content/banners)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _HeroBannerSlider(banners: banners.hero),
                ),
              ),

              // Sub-hero banner — half height of hero, fades between images
              if (banners.subHero.any((b) => b.hasImage))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _SubHeroBanner(banners: banners.subHero),
                  ),
                ),

              // Categories 4-col grid (before trust strip, no header)
              if (home.categories.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _CategoriesGrid(categories: home.categories),
                  ),
                ),

              // «اشحن رصيدك»: prepaid cards strip under the category circles (hidden while the department is off).
              const SliverToBoxAdapter(child: CardsHomeStrip()),

              // Promise strip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _PromiseStrip(config: config),
                ),
              ),

              // ── Admin-controlled sections in exact admin order ──
              ...home.orderedDynamicSections.expand((item) sync* {
                if (item is DynGrid) {
                  // Stores and the "sell on Baahy" invite sit right above the Under-100 grid
                  if (identical(
                      item, _storesAnchor(home.orderedDynamicSections))) {
                    yield* _storesAndSellSlivers();
                  }
                  yield SliverToBoxAdapter(
                    child: _SectionHead(
                      ar: item.titleAr.isNotEmpty ? item.titleAr : 'منتجات',
                      en: item.titleEn.isNotEmpty ? item.titleEn : 'Products',
                      onAll: item.viewAllUrl != null
                          ? () => BannerLink.navigate(
                                context,
                                '/products${item.viewAllUrl}',
                              )
                          : null,
                    ),
                  );
                  yield SliverToBoxAdapter(
                      child: _BudgetCarousel(products: item.products));
                  yield const SliverToBoxAdapter(child: SizedBox(height: 20));
                } else if (item is DynCarousel) {
                  yield SliverToBoxAdapter(
                    child: _CategoryCarouselSection(section: item.section),
                  );
                } else if (item is DynBannerDuo) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: _DuoBannerRow(section: item.section),
                    ),
                  );
                } else if (item is DynStripBanner &&
                    !_isDuplicateStrip(home.orderedDynamicSections, item)) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                      child: GestureDetector(
                        onTap: () => BannerLink.navigate(context, item.linkUrl),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: AspectRatio(
                            aspectRatio: 1920 / 350,
                            child: CachedNetworkImage(
                              imageUrl: optimizeImg(item.imageUrl, width: 1080),
                              fit: BoxFit.cover,
                              memCacheWidth: 1080,
                              placeholder: (_, __) =>
                                  Container(color: const Color(0xFF1FD7E2)),
                              errorWidget: (_, __, ___) =>
                                  Container(color: const Color(0xFF1FD7E2)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                } else if (item is DynCategoryCarousel) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 22, bottom: 8),
                      child: _CategoryImagesCarousel(item: item),
                    ),
                  );
                } else if (item is DynBanner) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: _SingleBannerSection(item: item),
                    ),
                  );
                } else if (item is DynFashionCards) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 10),
                      child: _DynFashionCardsSection(item: item),
                    ),
                  );
                } else if (item is DynFeatured) {
                  final featProds = home.featured;
                  if (featProds.isNotEmpty) {
                    yield SliverToBoxAdapter(
                      child: _SectionHead(
                        ar: item.titleAr.isNotEmpty
                            ? item.titleAr
                            : 'مختارة لك',
                        en: item.titleEn.isNotEmpty
                            ? item.titleEn
                            : 'Picks for you',
                        onAll: () => safePush(
                            context, '/search/results?q=&featured=1'),
                      ),
                    );
                    yield SliverToBoxAdapter(
                        child: _HorizontalProductList(products: featProds));
                  }
                } else if (item is DynDeals) {
                  final dealProds = home.deals.isNotEmpty
                      ? home.deals
                      : item.fallbackProducts;
                  if (dealProds.isNotEmpty) {
                    yield SliverToBoxAdapter(
                      child: _DealsHead(
                        onAll: () => safePush(context,
                            '/search/results?q=&on_sale=1&sort=popular'),
                      ),
                    );
                    yield SliverToBoxAdapter(
                        child: _HorizontalProductList(products: dealProds));
                  }
                } else if (item is DynBrandCarousel) {
                  yield SliverToBoxAdapter(
                    child: Consumer(builder: (ctx, ref2, _) {
                      final brands =
                          ref2.watch(_brandsProvider).valueOrNull ?? [];
                      if (brands.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _BrandCarousel(brands: brands),
                      );
                    }),
                  );
                } else if (item is DynTileCarousel) {
                  yield SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _DynTileCarousel(item: item),
                    ),
                  );
                }
              }),

              // No Under-100 grid to anchor to: keep the stores block before Recently viewed
              if (_storesAnchor(home.orderedDynamicSections) == null)
                ..._storesAndSellSlivers(),

              // Recently viewed
              const SliverToBoxAdapter(child: _RecentlyViewedSection()),

              const SliverToBoxAdapter(child: SizedBox(height: 8)),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Shop by store" (hides itself until stores load) and the invite for store owners to apply
/// (opens baahy.com/sell).
List<Widget> _storesAndSellSlivers() => const [
      SliverToBoxAdapter(child: ShopByStoreSection()),
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: SellOnBaahyBanner(),
        ),
      ),
    ];

/// The admin's "Under 100 LYD" grid: the shop-by-store block is placed right above it.
HomeDynamicItem? _storesAnchor(List<HomeDynamicItem> items) {
  for (final i in items) {
    if (i is DynGrid &&
        (i.titleEn.contains('100') || i.titleAr.contains('100'))) return i;
  }
  return null;
}

/// Admin can end up with two strip banners pointing at the same page (e.g. two /rewards strips);
/// only the first is shown so the home page never repeats itself.
bool _isDuplicateStrip(List<HomeDynamicItem> items, DynStripBanner strip) {
  final link = strip.linkUrl;
  if (link == null || link.isEmpty) return false;
  for (final i in items) {
    if (i is DynStripBanner && i.linkUrl == link) return !identical(i, strip);
  }
  return false;
}

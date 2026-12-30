import '../../features/delivery_pin/delivery_pin.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../services/version_gate.dart';
import '../services/analytics_service.dart';
import '../../features/misc/force_update_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/city_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/onboarding/onboarding_flow.dart';
import '../../features/auth/screens/phone_signin_screen.dart';
import '../../features/auth/screens/otp_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/search/screens/search_screen.dart';
import '../../features/search/screens/search_results_screen.dart';
import '../../features/search/screens/camera_search_screen.dart';
import '../../features/search/screens/browse_screen.dart';
import '../../shared/theme/app_theme.dart';
import 'l10n.dart';
import '../../features/product/screens/product_detail_screen.dart';
import '../../features/cart/screens/cart_screen.dart';
import '../../features/checkout/screens/checkout_screen.dart';
import '../../features/checkout/screens/order_confirmed_screen.dart';
import '../../features/orders/screens/orders_screen.dart';
import '../../features/orders/screens/order_tracking_screen.dart';
import '../../features/wishlist/screens/wishlist_screen.dart';
import '../../features/account/screens/account_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/address/screens/addresses_screen.dart';
import '../../features/address/screens/edit_address_screen.dart';
import '../../features/wallet/screens/wallet_screen.dart';
import '../../features/product/screens/reviews_screen.dart';
import '../../features/orders/screens/return_screen.dart';
import '../../features/orders/screens/exchange_pick_screen.dart';
import '../../features/referral/screens/referral_screen.dart';
import '../../features/account/screens/settings_screen.dart';
import '../../features/account/screens/policy_screen.dart';
import '../../features/account/screens/return_policy_screen.dart';
import '../../features/account/screens/faq_screen.dart';
import '../../features/account/screens/contact_screen.dart';
import '../../features/support/help_requests_screens.dart';
import '../../features/vendor/screens/vendor_store_screen.dart';
import '../../features/campaign/screens/campaign_screen.dart';
import '../models/campaign.dart';
import '../../features/assistant/screens/assistant_screen.dart';
import '../../features/rewards/screens/rewards_hub_screen.dart';
import '../../features/friends/screens/friends_screen.dart';
import '../../features/friends/screens/user_search_screen.dart';
import '../../features/friends/screens/friend_profile_screen.dart';
import '../../features/friends/screens/qr_profile_screen.dart';
import '../../features/friends/screens/privacy_settings_screen.dart';
import '../../features/friends/screens/username_setup_screen.dart';
import '../shell/main_shell.dart';
import '../../features/business/business_screens.dart';
import '../../features/business/business_api.dart' show bizDemoOn;
import '../../features/orders/demo/order_demo.dart' show orderDemoOn;
import '../../features/cards/cards_screens.dart';

final _rootNavKey     = GlobalKey<NavigatorState>(debugLabel: 'root');
final _homeNavKey     = GlobalKey<NavigatorState>(debugLabel: 'home');
final _wishlistNavKey = GlobalKey<NavigatorState>(debugLabel: 'wishlist');
final _browseNavKey   = GlobalKey<NavigatorState>(debugLabel: 'browse');
final _cartNavKey     = GlobalKey<NavigatorState>(debugLabel: 'cart');
final _accountNavKey  = GlobalKey<NavigatorState>(debugLabel: 'account');

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavKey,
    observers: [Analytics.observer()],
    // Debug-only order-page preview (--dart-define=ORDER_DEMO=a|b|c|d): open straight on the made-up order.
    initialLocation: orderDemoOn ? '/orders/0' : '/splash',
    // Handle deep links from baahy:// scheme and https://baahy.ly/
    redirect: (context, state) => appLinkRedirect(state.uri, () => ref.read(authProvider).isLoggedIn),
    // Without this, go_router's stock error page offers a "Home" button pointing at
    // '/', which this app has no route for — tapping it 404s again and the only way
    // out is force-quitting.
    errorBuilder: (context, state) => _badLink(context),
    routes: [
      GoRoute(path: '/splash',   builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/force-update', builder: (_, state) {
        final g = state.extra as VersionGateResult?;
        return ForceUpdateScreen(messageAr: g?.messageAr ?? '', messageEn: g?.messageEn ?? '', storeUrl: g?.storeUrl ?? '');
      }),
      // With a delivery pin the city follows the pin: «change city» opens the pin instead (29 Dec 2026).
      GoRoute(path: '/city',          builder: (_, __) => ApiClient.pin != null ? const DeliveryPinChangeScreen() : const CityScreen()),
      // The one-time delivery pin screen (29 Dec 2026, board 2A): every customer with no pin yet, before home.
      GoRoute(path: '/delivery-pin',  builder: (_, __) => const DeliveryPinGateScreen()),
      GoRoute(path: '/rewards-intro', builder: (_, __) => const OnboardingFlow()),
      GoRoute(path: '/onboarding',    builder: (_, __) => const OnboardingScreen()),
      // Auth is a single phone-first screen: enter phone → OTP → (new users) name popup.
      // The old two-button landing (AuthLandingScreen) was a redundant extra step — removed.
      GoRoute(path: '/signin',       builder: (_, __) => const PhoneSignInScreen()),
      GoRoute(path: '/phone-signin', builder: (_, __) => const PhoneSignInScreen()),
      GoRoute(path: '/otp', builder: (ctx, state) {
        final extra = state.extra;
        if (extra is Map<String, dynamic>) {
          return OtpScreen(
            phone: extra['phone'] as String,
            referralCode: extra['ref'] as String?,
            channel: extra['channel'] as String? ?? 'whatsapp',
          );
        }
        return extra is String ? OtpScreen(phone: extra) : _badLink(ctx);
      }),

      // Main shell (tab bar) — StatefulShellRoute keeps each tab alive in memory
      // so switching tabs never triggers a rebuild of heavy screens (e.g. home).
      // Branch order: home=0, wishlist=1, browse=2, cart=3, account=4
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(navigatorKey: _homeNavKey,     routes: [GoRoute(path: '/home',     builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(navigatorKey: _wishlistNavKey, routes: [GoRoute(path: '/wishlist', builder: (_, __) => const WishlistScreen())]),
          StatefulShellBranch(navigatorKey: _browseNavKey,   routes: [GoRoute(path: '/browse',   builder: (_, state) => BrowseScreen(deepCategoryId: int.tryParse(state.uri.queryParameters['categoryId'] ?? ''), initialTab: state.uri.queryParameters['tab']))]),
          StatefulShellBranch(navigatorKey: _cartNavKey,     routes: [GoRoute(path: '/cart',     builder: (_, __) => const CartScreen())]),
          StatefulShellBranch(navigatorKey: _accountNavKey,  routes: [GoRoute(path: '/account',  builder: (_, __) => const AccountScreen())]),
        ],
      ),

      // Stack screens (no tab bar) — parentNavigatorKey forces root navigator,
      // preventing HeroControllerScope key conflict with StatefulShellRoute branches
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/search',     builder: (_, __) => const SearchScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/search/results', builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final p = state.uri.queryParameters;
          // Results have no single-store scope: an old store link opens the store page.
          final vendorId = int.tryParse(p['vendor_id'] ?? '');
          if (vendorId != null) return VendorStoreScreen(vendorId: vendorId);
          return SearchResultsScreen(
            query: p['q'] ?? '',
            pageTitle: extra?['title'] as String?,
            categoryId: (p['category'] ?? p['category_id']) != null
                ? int.tryParse((p['category'] ?? p['category_id'])!)
                : null,
            onSale: p['on_sale'] == '1',
            // Old links sent sort=featured, which the server never knew: read it as the filter.
            featured: p['featured'] == '1' || p['featured'] == 'true' || p['sort'] == 'featured',
            minPrice: p['min_price'] != null ? double.tryParse(p['min_price']!) : null,
            maxPrice: p['max_price'] != null ? double.tryParse(p['max_price']!) : null,
            initialSort: p['sort'] == 'featured' ? null : p['sort'],
            initialBrand: p['brand'],
            visionProducts: extra?['visionProducts'] as List<Product>?,
          );
        }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/search/camera', builder: (_, __) => const CameraSearchScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/product/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null
            ? _badLink(ctx)
            : ProductDetailScreen(id: id, preview: state.uri.queryParameters['preview']);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/product/:id/reviews', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : ReviewsScreen(productId: id);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/checkout',   builder: (_, __) => const CheckoutScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/order-confirmed', builder: (ctx, state) {
        final data = state.extra;
        if (data is! Map<String, dynamic>) return _badLink(ctx);
        // Prepaid cards in the order: «بطاقاتك جاهزة» (codes as they are issued, and the products part of a
        // mixed order), board 2 of 17 Dec 2026.
        final cardsOrder = int.tryParse('${data['cards_order_id'] ?? (data['is_voucher'] == true || data['is_voucher'] == 1 ? data['id'] : '')}');
        if (cardsOrder != null) return CardsReadyScreen(key: ValueKey('cards-ready-$cardsOrder'), orderId: cardsOrder, checkout: data);
        return OrderConfirmedScreen(data: data);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/orders',     builder: (_, __) => const OrdersScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/orders/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : OrderTrackingScreen(id: id);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/orders/:id/return', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null
            ? _badLink(ctx)
            : ReturnScreen(
                orderId: id,
                returnDeadline: state.extra is DateTime ? state.extra as DateTime : null,
              );
      }),
      // «اختر البديل»: the exchange replacement picker, opened from the return screen; pops an ExchangePickResult.
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/returns/exchange-pick', builder: (ctx, state) {
        final args = state.extra;
        return args is ExchangePickArgs ? ExchangePickScreen(args: args) : _badLink(ctx);
      }),
      // Prepaid cards «الكروت» (boards approved 17 Dec 2026).
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/cards', builder: (_, __) => const CardsDepartmentScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/cards/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : CardBrandScreen(key: ValueKey('card-brand-$id'), productId: id);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/my-cards', builder: (_, __) => const MyCardsScreen()),
      // «بطاقاتك جاهزة» after payment: issuing → codes (or the failure block).
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/orders/:id/cards-ready', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : CardsReadyScreen(key: ValueKey('cards-ready-$id'), orderId: id);
      }),
      // Pushable assistant — same screen as /assistant tab but with back button
      // Pass a String via extra to pre-fill and auto-send an initial message
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/chat', builder: (_, state) =>
          AssistantScreen(initialMessage: state.extra as String?)),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/addresses',  builder: (_, __) => const AddressesScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/addresses/edit', builder: (_, state) =>
          EditAddressScreen(address: state.extra as Map<String, dynamic>?)),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/wallet',     builder: (_, __) => const WalletScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/referral',      builder: (_, __) => const ReferralScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business',      builder: (_, __) => const BusinessHubScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/join', builder: (_, state) =>
          BusinessJoinScreen(change: state.uri.queryParameters['change'] == '1')),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/store', builder: (_, __) => const ResellerStoreScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/picks', builder: (_, __) => const KitMineScreen()),
      // Add from «مختاراتي» itself (board picks-add, approved 17 Dec): categories / brands / stores to save.
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/picks-add', builder: (_, __) => const KitPagesPickerScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/picks/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : KitListScreen(id: id, add: state.uri.queryParameters['add'] == '1');
      }),
      // The product picker for one list (the reseller add screen in list mode).
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/picks/:id/add', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : ResellerAddProductsScreen(listId: id);
      }),
      // A promoter's shared list, as her customer sees it (public).
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/set/:code/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : KitSetScreen(code: state.pathParameters['code'] ?? '', id: id);
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/store/add', builder: (_, __) => const ResellerAddProductsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/business/store/settings', builder: (_, __) => const ResellerSettingsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/rewards-hub',   builder: (_, __) => const RewardsHubScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/settings',      builder: (_, __) => const SettingsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/return-policy', builder: (_, __) => const ReturnPolicyScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/privacy',       builder: (_, __) => const PolicyScreen(type: PolicyType.privacy)),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/terms',         builder: (_, __) => const PolicyScreen(type: PolicyType.terms)),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/faq',           builder: (_, __) => const FaqScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/contact',       builder: (_, __) => const ContactScreen()),
      // «طلبات المساعدة» (Emad 2026-12-22): the only way customers write to us. 'new' before ':id'.
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/help-requests', builder: (_, __) => const HelpRequestsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/help-requests/new', builder: (_, __) => const NewGeneralHelpRequestScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/help-requests/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? const HelpRequestsScreen() : HelpRequestThreadScreen(id: id);
      }),
      // Campaign page (Baahy Friday and later ones): ?vendor= / ?category= pre-filter the grid.
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/campaign/:slug', builder: (ctx, state) {
        final slug = state.pathParameters['slug'] ?? '';
        final q = state.uri.queryParameters;
        return slug.isEmpty
            ? _badLink(ctx)
            : CampaignScreen(
                slug: slug,
                initialVendorId: int.tryParse(q['vendor'] ?? ''),
                initialCategoryId: int.tryParse(q['category'] ?? ''),
              );
      }),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/vendors/:id', builder: (ctx, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        return id == null ? _badLink(ctx) : VendorStoreScreen(vendorId: id);
      }),

      // Friends
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/friends',        builder: (_, __) => const FriendsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/friends/search', builder: (_, __) => const UserSearchScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/friends/qr',     builder: (_, __) => const QrProfileScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/friends/:username', builder: (_, state) =>
          FriendProfileScreen(username: state.pathParameters['username']!)),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/settings/privacy', builder: (_, __) => const PrivacySettingsScreen()),
      GoRoute(parentNavigatorKey: _rootNavKey, path: '/username-setup',   builder: (_, __) => const UsernameSetupScreen()),
    ],
  );

  // On 401 (token expired/revoked/account changed) do NOT navigate to /signin —
  // that yanks a returning user off /home the instant a background call fails on
  // launch. The token is already cleared in the API interceptor; just reset auth
  // to guest so the UI reflects it and the user keeps browsing. Screens/actions
  // that truly need auth push to /signin themselves when the user taps them.
  ApiClient.setUnauthorizedCallback(() {
    try { ref.read(authProvider.notifier).resetToGuest(); } catch (_) {}
  });

  return router;
});

/// Where an incoming link or route lands (go_router's top-level redirect). Top-level so tests can
/// run every link through it. [loggedIn] is read only when a link needs it.
String? appLinkRedirect(Uri uri, bool Function() loggedIn) {
  final path = uri.path;
  // baahy://home (push notices): the home tab. A scheme link with no path used to crash go_router 13;
  // normaliseIncomingLink turns it into baahy://home/ first.
  if (uri.scheme == 'baahy' && uri.host == 'home') return '/home';
  // A friend's profile link from «كود QR الخاص بي» (https://baahy.com/u/USERNAME?reward=…, or baahy://u/USERNAME):
  // her profile in the app (friends need an account: the friends rule below sends guests to sign-in).
  final uName = uri.scheme == 'baahy' && uri.host == 'u'
      ? (uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '')
      : (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'u' ? uri.pathSegments[1] : '');
  if (uName.isNotEmpty) return '/friends/${Uri.encodeComponent(uName)}';
  // Referral / invite deep links (baahy://invite/CODE or https://baahy.com/invite/CODE).
  // The code itself is captured by DeepLinkService (saved as the pending referral code for
  // sign-up pre-fill); GoRouter also receives the raw URI, so without this it 404s to
  // "Page Not Found". Land it on a real screen instead: signed-out users go to sign-in
  // (where the code pre-fills), signed-in users just go home (a referral can't apply to
  // an existing account).
  // «بزنس مع باهي» promoter link https://baahy.com/r/CODE(?p=PRODUCT): the code is kept by DeepLinkService;
  // she lands on the product she was sent, or the home page.
  // Share kit (16 Dec 2026): /r/CODE/s/LIST = her shared list; ?c= a category, ?b= a brand, ?v= a store.
  if (uri.pathSegments.length >= 2 && uri.pathSegments.first == 'r') {
    final q = uri.queryParameters;
    final seg = uri.pathSegments;
    if (seg.length >= 4 && seg[2] == 's' && int.tryParse(seg[3]) != null) {
      return '/set/${Uri.encodeComponent(seg[1])}/${seg[3]}';
    }
    final p = int.tryParse(q['p'] ?? '');
    if (p != null) return '/product/$p';
    final c = int.tryParse(q['c'] ?? '');
    if (c != null) return '/search/results?category=$c';
    final b = (q['b'] ?? '').trim();
    if (b.isNotEmpty) return '/search/results?q=${Uri.encodeQueryComponent(b)}&brand=${Uri.encodeQueryComponent(b)}';
    final v = int.tryParse(q['v'] ?? '');
    if (v != null) return '/vendors/$v';
    return '/home';
  }
  // «افتح في التطبيق» on baahy.com/r/CODE/s/LIST: baahy://set/CODE/LIST.
  if (uri.scheme == 'baahy' && uri.host == 'set' && uri.pathSegments.length >= 2 && int.tryParse(uri.pathSegments[1]) != null) {
    return '/set/${Uri.encodeComponent(uri.pathSegments[0])}/${uri.pathSegments[1]}';
  }
  // The programme's own screens (push notices carry baahy://business).
  if (uri.host == 'business') {
    if (!(loggedIn() || bizDemoOn)) return '/signin';
    // baahy://business/store: her reseller store (Track B notices).
    return uri.pathSegments.isNotEmpty && uri.pathSegments.first == 'store' ? '/business/store' : '/business';
  }
  final isInvite = uri.host == 'invite'
      || (uri.pathSegments.isNotEmpty && uri.pathSegments.first == 'invite');
  if (isInvite) {
    return loggedIn() ? '/home' : '/signin';
  }
  // Product deep links. The share sheet sends https://baahy.com/products/123,
  // and the manifest advertises baahy://product/123 — both arrive here as raw
  // URIs and 404'd to "Page Not Found", exactly like invite links used to.
  // The in-app route is /product/:id (singular), so only the OTHER spellings
  // are rewritten; matching 'product' too would redirect onto itself.
  final segs = uri.pathSegments;
  // The staff preview key (?preview=…) rides along; nothing else in the query is used.
  final pv = uri.queryParameters['preview'];
  final pq = (pv != null && pv.isNotEmpty) ? '?preview=${Uri.encodeQueryComponent(pv)}' : '';
  if ((uri.host == 'product' || uri.host == 'products') && segs.isNotEmpty) {
    return '/product/${segs.first}$pq';
  }
  if (segs.length >= 2 && segs[0] == 'products') {
    return '/product/${segs[1]}$pq';
  }
  // Campaign offers links: https://baahy.com/offers/<slug> (the web page) and baahy://offers/<slug>
  // open the in-app campaign page; the store / category filters carry over.
  final offersSlug = uri.host == 'offers'
      ? (segs.isNotEmpty ? segs.first : null)
      : (segs.length >= 2 && segs[0] == 'offers' ? segs[1] : null);
  if (offersSlug != null && offersSlug.isNotEmpty) {
    return campaignRoute(offersSlug,
        vendorId: int.tryParse(uri.queryParameters['vendor'] ?? ''),
        categoryId: int.tryParse(uri.queryParameters['category'] ?? ''));
  }
  // Prepaid cards: baahy://cards(/ID), baahy://my-cards, baahy://cards-ready/ORDER.
  if (uri.scheme == 'baahy' && const {'cards', 'my-cards', 'cards-ready'}.contains(uri.host)) {
    if (uri.host == 'cards') return segs.isNotEmpty && int.tryParse(segs.first) != null ? '/cards/${segs.first}' : '/cards';
    if (uri.host == 'cards-ready' && segs.isNotEmpty && int.tryParse(segs.first) != null) return '/orders/${segs.first}/cards-ready';
    return '/my-cards';
  }
  // Her own cards need her account (the debug preview fakes the answers).
  if ((path == '/my-cards' || (path.startsWith('/orders/') && path.endsWith('/cards-ready'))) &&
      !loggedIn() && !cardsDemoOn) {
    return '/signin';
  }
  // '/chat' is here too: baahy AI is signed-in only, and gating it at the
  // router means a deep link can't bypass the hidden entry points.
  const _socialPaths = ['/friends', '/settings/privacy', '/username-setup', '/chat', '/business'];
  if (_socialPaths.any((p) => path == p || path.startsWith('$p/'))) {
    final isLoggedIn = loggedIn();
    if (!isLoggedIn && !(bizDemoOn && path.startsWith('/business'))) return '/signin';
  }
  return null;
}

/// go_router 13's parser reads `uri.origin` for a link with an empty path, and `origin` throws for
/// any scheme but http(s): baahy://home, baahy://business, baahy://cards, baahy://my-cards crashed
/// the app. Such a link gets a '/' path (baahy://home → baahy://home/) before go_router sees it;
/// [appLinkRedirect] then maps it to its screen.
Uri normaliseIncomingLink(Uri uri) {
  if (uri.hasScheme && uri.scheme != 'http' && uri.scheme != 'https' && uri.hasEmptyPath && uri.host.isNotEmpty) {
    return uri.replace(path: '/');
  }
  return uri;
}

/// The router as MaterialApp gets it: go_router's own pieces, with every incoming route (links from
/// the phone, pushes, router.go) normalised first by [normaliseIncomingLink].
final routerConfigProvider =
    Provider<RouterConfig<RouteMatchList>>((ref) => linkSafeRouterConfig(ref.watch(routerProvider)));

RouterConfig<RouteMatchList> linkSafeRouterConfig(GoRouter r) {
  return RouterConfig<RouteMatchList>(
    routeInformationProvider: r.routeInformationProvider,
    routeInformationParser: _LinkSafeParser(r.routeInformationParser),
    routerDelegate: r.routerDelegate,
    backButtonDispatcher: r.backButtonDispatcher,
  );
}

class _LinkSafeParser extends RouteInformationParser<RouteMatchList> {
  _LinkSafeParser(this._inner);
  final GoRouteInformationParser _inner;

  @override
  Future<RouteMatchList> parseRouteInformationWithDependencies(RouteInformation info, BuildContext context) {
    final uri = normaliseIncomingLink(info.uri);
    return _inner.parseRouteInformationWithDependencies(
        identical(uri, info.uri) ? info : RouteInformation(uri: uri, state: info.state), context);
  }

  @override
  RouteInformation? restoreRouteInformation(RouteMatchList configuration) =>
      _inner.restoreRouteInformation(configuration);
}

/// Shown for a link the app cannot open (unknown route, malformed id, missing data).
/// Without it go_router's stock page offers a "Home" button pointing at '/', which this app
/// has no route for, so tapping it 404s again.
Widget _badLink(BuildContext context) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_off_rounded, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(context.tr('تعذّر فتح هذا الرابط', 'This link could not be opened'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.go('/home'),
              child: Text(context.tr('العودة للرئيسية', 'Back to home')),
            ),
          ],
        ),
      ),
    );

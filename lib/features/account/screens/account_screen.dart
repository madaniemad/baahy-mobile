import '../../../core/models/tier_status.dart';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/utils/format.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/notifications_provider.dart';
import '../../../core/providers/tier_provider.dart';
import '../../../core/providers/wishlist_provider.dart';
import '../../../core/utils/l10n.dart';
import '../../../core/utils/navigation.dart';
import '../../../shared/theme/app_theme.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../../business/business_api.dart' show bizHubProvider;
import '../../business/business_screens.dart';
import '../../cards/cards_screens.dart' show cardsEnabledProvider;

const _kActiveStatuses = ['out_for_delivery'];


final _ordersCountsProvider = FutureProvider.autoDispose<({int active, int total})>((ref) async {
  final isLoggedIn = ref.watch(authProvider).isLoggedIn;
  if (!isLoggedIn) return (active: 0, total: 0);
  try {
    final res = await ApiClient.instance.dio.get('/orders', queryParameters: {'per_page': 50});
    final d = res.data['data'];
    List? raw;
    if (d is Map) raw = d['data'] as List?;
    else if (d is List) raw = d;
    final orders = raw ?? [];
    final total = (d is Map ? (d['total'] as num?)?.toInt() : null) ?? orders.length;
    final active = orders.where((o) => _kActiveStatuses.contains(o['status'])).length;
    return (active: active, total: total);
  } catch (e, st) {
    Sentry.captureException(e, stackTrace: st);
    // Unknown, not zero: a failed request (e.g. Cloudflare challenging the API, 2026-10-26)
    // showed a customer with a paid order "0 orders". The tiles show "—" instead.
    rethrow;
  }
});

final _freshWalletBalanceProvider = FutureProvider.autoDispose<double>((ref) async {
  final isLoggedIn = ref.watch(authProvider).isLoggedIn;
  if (!isLoggedIn) return 0.0;
  try {
    final res = await ApiClient.instance.dio.get('/wallet');
    return (res.data['data']?['balance'] as num?)?.toDouble() ?? 0.0;
  } catch (e, st) {
    Sentry.captureException(e, stackTrace: st);
    // Unknown, not zero: the tile falls back to the balance saved on the account (audit 17 Dec).
    rethrow;
  }
});

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(_freshWalletBalanceProvider);
      // «بزنس مع باهي» card: balances and status move with deliveries (the hub also re-reads on resume).
      ref.invalidate(bizHubProvider);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(_freshWalletBalanceProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth   = ref.watch(authProvider);
    final config = ref.watch(appConfigProvider);
    final unread = ref.watch(unreadNotificationCountProvider);

    // Guests get a signed-out account tab rather than a hard sign-in wall.
    // Most of what lives here (appearance, language, city, FAQ, contact,
    // privacy, terms, return policy) is app-level, not account-level — locking
    // it behind login meant a guest couldn't even switch language or read the
    // privacy policy. Only the genuinely personal rows are withheld.
    if (!auth.isLoggedIn) return const _GuestAccountView();

    final user          = auth.user!;

    // Re-fetch wallet when authProvider's balance changes (e.g. after wallet top-up)
    ref.listen(
      authProvider.select((a) => a.user?.walletBalance),
      (_, __) => ref.invalidate(_freshWalletBalanceProvider),
    );

    // Same rule as the tab badge: the id set is the membership record.
    final wishlistCount = ref.watch(wishlistProvider).length;
    final counts        = ref.watch(_ordersCountsProvider).value;
    final freshWallet   = ref.watch(_freshWalletBalanceProvider);
    final walletDisplay = freshWallet.valueOrNull ?? user.walletBalance;

    // «حسابي» v3, board A (approved 17 Dec 2026): no title; the person is the header, next to the bell.
    // No app bar any more, so the page sets the status bar icons itself (dark on light, light on dark).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: context.col.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // ── Header: the person (no box) + the bell ─────────────────────────
          _ProfileCard(
            user: user,
            unread: unread,
            onEdit: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: context.col.surface,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
              builder: (_) => _EditProfileSheet(
                currentName: user.name,
                onSaved: () => ref.read(authProvider.notifier).refreshProfile(),
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ── Stats: wallet | orders | saved (equal tiles inside the page margins) ─
          IntrinsicHeight(
           child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _StatTile(
              icon: Image.asset('assets/images/wallet_icon.png', width: 18, height: 18),
              iconBg: AppColors.primary.withValues(alpha: 0.12),
              value: fmtPrice(walletDisplay),
              unit: context.s.lyd,
              label: context.tr('محفظتي', 'Wallet'),
              onTap: () => safePush(context, '/wallet'),
            ),
            const SizedBox(width: 8),
            _StatTile(
              icon: const Icon(Icons.inventory_2_outlined, size: 15, color: Color(0xFF7C3AED)),
              iconBg: const Color(0xFFEDE9FE),
              value: counts == null ? '—' : '${counts.total}',
              label: context.tr('طلباتي', 'My orders'),
              onTap: () => safePush(context, '/orders'),
            ),
            const SizedBox(width: 8),
            _StatTile(
              icon: const Icon(Icons.favorite_rounded, size: 15, color: AppColors.danger),
              iconBg: const Color(0xFFFFE4E8),
              value: '$wishlistCount',
              label: context.tr('المفضلة', 'Saved'),
              onTap: () => safePush(context, '/wishlist'),
            ),
          ])),

          const SizedBox(height: 22),

          // ── «بزنس مع باهي», the main card (hidden while the programme is off; carries its own 22 pt below) ─
          const BizAccountCard(),

          // ── Menu group 1 ─────────────────────────────────────────────────
          _MenuGroup([
            // «ادعُ أصدقاءك»: the first row since 17 Dec (was its own card).
            _MenuRow(
              icon: Icons.card_giftcard_outlined,
              label: context.s.inviteTitle,
              // Never «اكسب 0 د.ل»: no reward set, no note.
              trailing: config.referralGiverAmount <= 0
                  ? null
                  : context.isAr
                  ? 'اكسب ${config.referralGiverAmount} ${context.s.lyd} لكل صديق'
                  : 'Earn ${config.referralGiverAmount} ${context.s.lyd} per friend',
              onTap: () => safePush(context, '/friends'),
            ),
            _MenuRow(
              icon: Icons.shopping_bag_outlined,
              label: context.s.myOrders,
              onTap: () => safePush(context, '/orders'),
            ),
            // «كروتي»: her prepaid cards (only while the cards department is on for her).
            if (ref.watch(cardsEnabledProvider))
              _MenuRow(
                icon: Icons.credit_card_outlined,
                label: context.tr('كروتي', 'My cards'),
                onTap: () => safePush(context, '/my-cards'),
              ),
            _MenuRow(
              icon: Icons.location_on_outlined,
              label: context.s.myAddresses,
              onTap: () => safePush(context, '/addresses'),
            ),
            _MenuRow(
              icon: Icons.assignment_return_outlined,
              label: context.tr('الإرجاعات والاسترداد', 'Returns & Refunds'),
              onTap: () => safePush(context, '/return-policy'),
            ),
            // Every request and our replies; the only way to write to us (Emad 2026-12-22).
            _MenuRow(
              icon: Icons.forum_outlined,
              label: context.tr('طلبات المساعدة', 'Help requests'),
              onTap: () => safePush(context, '/help-requests'),
            ),
          ]),

          // ── Birthday row ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _BirthdayRow(user: user),
          ),

          const SizedBox(height: 22),

          // ── Menu group 2 ─────────────────────────────────────────────────
          _MenuGroup([
            _MenuRow(
              icon: Icons.notifications_outlined,
              label: context.s.notifications,
              // The unread count here too: while a campaign runs the Home bell gives way to Wishlist.
              badge: unread > 0 ? (unread > 99 ? '99+' : '$unread') : null,
              onTap: () => safePush(context, '/notifications'),
            ),
            _MenuRow(
              icon: Icons.language_outlined,
              label: context.s.switchLang,
              onTap: () => ref.read(localeProvider.notifier).toggle(),
            ),
            _MenuRow(
              icon: Icons.settings_outlined,
              label: context.tr('الإعدادات', 'Settings'),
              onTap: () => safePush(context, '/settings'),
            ),
          ]),

          const SizedBox(height: 22),

          // ── Become a seller ───────────────────────────────────────────────
          // The FAQ has always told customers to press "افتح متجرك" — there was no such
          // control anywhere in the app. Vendor onboarding is web-only, so this hands off to
          // the browser (same target banner_link.dart already uses for /vendor/register).
          GestureDetector(
            onTap: () => launchUrl(
              Uri.parse('https://baahy.com/vendor/register'),
              mode: LaunchMode.externalApplication,
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
              ),
              child: Row(children: [
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.storefront_rounded, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.s.sellerCtaTitle,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(context.s.sellerCtaSub,
                        style: TextStyle(fontSize: 11.5, height: 1.4, color: context.col.ink3)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: context.col.ink3),
              ]),
            ),
          ),

          const SizedBox(height: 22),

          // ── AI assistant banner (just above logout) ───────────────────────
          if (config.aiEnabled) ...[
            GestureDetector(
              onTap: () => safePush(context, '/chat'),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.col.border),
                  boxShadow: AppShadows.shadowCard,
                ),
                child: Image.asset(
                  context.isAr ? 'assets/images/ai_banner.png' : 'assets/images/ai_banner_en.png',
                  width: double.infinity, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 22),
          ],

          // ── Sign out ──────────────────────────────────────────────────────
          GestureDetector(
            onTap: () => ref.read(authProvider.notifier).logout(),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.danger.withValues(alpha: 0.2)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.logout_rounded, size: 17, color: AppColors.danger),
                const SizedBox(width: 8),
                Text(context.s.signOut,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                    color: AppColors.danger, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
              ]),
            ),
          ),

          const SizedBox(height: 20),
          // Hardcoded 'v1.0' sat here while the app shipped 5.0.16, so read the real one.
          Center(child: FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, snap) => Text(
              snap.hasData ? 'baahy v${snap.data!.version} · 2026' : 'baahy · 2026',
              style: TextStyle(fontSize: 11, color: context.col.ink4)),
          )),
        ],
      ),
      ),
    ),
    );
  }
}

// ── Profile card ──────────────────────────────────────────────────────────────

class _ProfileCard extends ConsumerStatefulWidget {
  final dynamic user;
  final VoidCallback onEdit;
  final int unread;
  const _ProfileCard({required this.user, required this.onEdit, this.unread = 0});

  @override
  ConsumerState<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends ConsumerState<_ProfileCard> {
  bool _uploading = false;
  String? _localImagePath; // shown immediately after pick, before network URL loads

  String _tierName(BuildContext context, String? tier) {
    switch (tier) {
      case 'silver':   return context.s.silverTier;
      case 'gold':     return context.s.goldTier;
      case 'platinum': return context.s.platinumTier;
      case 'bronze':
      default:         return context.s.bronzeTier;
    }
  }

  Future<void> _pickAndUpload() async {
    final picker = ImagePicker();
    final choice = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          Container(width: 40, height: 4,
            decoration: BoxDecoration(color: ctx.col.border,
              borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 22),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: Text(ctx.tr('التقاط صورة', 'Take photo'),
              style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(ctx.tr('اختيار من المعرض', 'Choose from gallery'),
              style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );

    if (choice == null || !mounted) return;

    final img = await picker.pickImage(
      source: choice,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 85,
    );
    if (img == null || !mounted) return;

    // Show local image immediately before upload completes
    setState(() { _uploading = true; _localImagePath = img.path; });
    try {
      final formData = FormData.fromMap({
        'avatar': await MultipartFile.fromFile(img.path, filename: 'avatar.jpg'),
      });
      final res = await ApiClient.instance.dio.post('/auth/profile/avatar', data: formData);
      final newUrl = res.data['avatar'] as String?;
      if (newUrl != null) {
        await ref.read(authProvider.notifier).updateAvatar(newUrl);
      } else {
        ref.read(authProvider.notifier).refreshProfile();
      }
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.errorTryAgain)));
      }
    } finally {
      if (mounted) setState(() { _uploading = false; _localImagePath = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final initial = (user.name as String).isNotEmpty
        ? (user.name as String)[0].toUpperCase() : 'U';
    final networkAvatar = user.avatar as String?;
    final tierAsync = ref.watch(tierProvider);
    // Loading → null; a failed request → the shared TierStatus.empty: the header shows no tier line then, rather
    // than a made-up «Silver · 5 orders left» (audit 17 Dec).
    final loaded = tierAsync.valueOrNull;
    final tier = (loaded == null || identical(loaded, TierStatus.empty)) ? null : loaded;

    final tierKey = (tier?.tier ?? 'bronze').toLowerCase();
    // Board A: no box. Avatar (photo) · name, number, «موثّق» + the tier pill (→ rewards) · the bell.
    // Tapping the rest of the header opens the profile, as the old card's chevron did.
    return GestureDetector(
      onTap: widget.onEdit,
      behavior: HitTestBehavior.opaque,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Avatar
        GestureDetector(
          onTap: _uploading ? null : _pickAndUpload,
          child: Stack(
            children: [
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.12),
                ),
                child: ClipOval(
                  child: _uploading
                    ? const Center(child: SizedBox(width: 28, height: 28,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary)))
                    : _localImagePath != null
                      ? Image.file(File(_localImagePath!), fit: BoxFit.cover,
                          width: 64, height: 64)
                      : networkAvatar != null && networkAvatar.isNotEmpty
                        ? CachedNetworkImage(
                            key: ValueKey(networkAvatar),
                            imageUrl: networkAvatar,
                            fit: BoxFit.cover,
                            width: 64, height: 64,
                            memCacheWidth: 160,
                            placeholder: (_, __) => Center(child: Text(initial,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800,
                                color: AppColors.primary, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))),
                            errorWidget: (_, __, ___) => Center(child: Text(initial,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800,
                                color: AppColors.primary, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))),
                          )
                        : Center(child: Text(initial,
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800,
                              color: AppColors.primary, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))),
                ),
              ),
              PositionedDirectional(
                bottom: 0, end: 0,
                child: Container(
                  width: 22, height: 22,
                  decoration: BoxDecoration(
                    color: context.col.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.col.border, width: 1.2),
                  ),
                  child: const Icon(Icons.camera_alt, size: 11, color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The name, with the bell at the far end of the same line (the tier line below runs under it).
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(user.name as String,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800,
                      color: context.col.ink0, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], height: 1.25)),
                ),
              // The bell, level with the top of the header.
              GestureDetector(
                onTap: () => safePush(context, '/notifications'),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 44, height: 30,
                  child: Center(
                    child: Stack(clipBehavior: Clip.none, children: [
                      Icon(Icons.notifications_outlined, size: 24, color: context.col.ink0),
                      if (widget.unread > 0)
                        Positioned(
                          top: -2, right: -2,
                          child: Container(
                            width: 8, height: 8,
                            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
              ]),
              const SizedBox(height: 2),
              // The number with «موثّق» beside it (board v5, approved 17 Dec).
              Row(children: [
                Flexible(child: Text(user.phone as String,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontFamily: 'PlusJakartaSans',
                    fontSize: 13, color: context.col.ink2))),
                const SizedBox(width: 8),
                const Icon(Icons.check_circle_outline_rounded, size: 13, color: AppColors.teal700),
                const SizedBox(width: 3),
                Text(context.s.verified,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700,
                    color: AppColors.teal700, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
              ]),
              if (tier != null) ...[
                const SizedBox(height: 6),
                _TierLine(tier: tier, name: _tierName(context, tierKey), tierKey: tierKey),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

// ── Tier line (board v5): badge · name · thin bar · what is left · › — opens the rewards page ──────────

class _TierLine extends StatelessWidget {
  final TierStatus? tier;
  final String name;
  final String tierKey;
  const _TierLine({required this.tier, required this.name, required this.tierKey});

  // Next tier's display name from its key (keys stay bronze/silver/gold/platinum; labels Silver/Gold/Platinum/Black).
  static const _display = {'bronze': 'Silver', 'silver': 'Gold', 'gold': 'Platinum', 'platinum': 'Black'};

  String _left(BuildContext context, TierStatus t, String next) {
    final n = t.ordersRemaining;
    if (n <= 0 && t.spendRemaining > 0) {
      final v = t.spendRemaining.ceil();
      return context.isAr ? 'باقي \u2066$v\u2069 د.ل لمستوى $next' : '$v LYD to $next';
    }
    if (!context.isAr) return n == 1 ? '1 order to $next' : '$n orders to $next';
    final count = n == 1 ? 'طلب واحد' : n == 2 ? 'طلبان' : n <= 10 ? '\u2066$n\u2069 طلبات' : '\u2066$n\u2069 طلباً';
    return 'باقي $count لمستوى $next';
  }

  @override
  Widget build(BuildContext context) {
    final t = tier;
    final next = t?.nextTier == null ? null : (_display[t!.nextTier!.toLowerCase()] ?? t.nextTier!);
    // Orders first; once they are met and only spending is left, the bar follows the spending (audit 17 Dec).
    final double pct;
    if (t == null) {
      pct = 0;
    } else if (t.ordersRemaining > 0 && t.ordersNeeded > 0) {
      pct = ((t.ordersNeeded - t.ordersRemaining) / t.ordersNeeded).clamp(0.0, 1.0);
    } else if (t.spendNeeded > 0) {
      pct = ((t.spendNeeded - t.spendRemaining) / t.spendNeeded).clamp(0.0, 1.0);
    } else {
      pct = 1;
    }
    final small = TextStyle(fontSize: 12, color: context.col.ink2, fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal']);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final nameStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.col.ink0,
      fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal']);
    // Silver (key «bronze») is a white «b»: on the light page the board shows the metal badge in grey.
    Widget badge = Image.asset(
      tierKey == 'bronze' && !dark ? 'assets/images/tier_silver.png' : 'assets/images/tier_$tierKey.png',
      width: 17, height: 17, errorBuilder: (_, __, ___) => const SizedBox(width: 17));
    if (tierKey == 'bronze' && !dark) {
      badge = ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[
        0.2126, 0.7152, 0.0722, 0, 0,
        0.2126, 0.7152, 0.0722, 0, 0,
        0.2126, 0.7152, 0.0722, 0, 0,
        0, 0, 0, 1, 0,
      ]), child: badge);
    }
    return GestureDetector(
      onTap: () => safePush(context, '/rewards-hub'),
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 20),
        child: LayoutBuilder(builder: (context, box) {
          final left = (t != null && next != null && (t.ordersRemaining > 0 || t.spendRemaining > 0))
              ? _left(context, t, next) : null;
          // The bar stretches between the name and the text; the text gives way (ellipsis) so the bar keeps ≥ 40 pt.
          double textMax = double.infinity;
          if (left != null) {
            final namePainter = TextPainter(text: TextSpan(text: '\u2066$name\u2069', style: nameStyle),
              textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))..layout();
            textMax = (box.maxWidth - 17 - 4 - namePainter.width - 8 - 40 - 8 - 4 - 10).clamp(0.0, double.infinity);
            namePainter.dispose();
          }
          return Row(children: [
            badge,
            const SizedBox(width: 4),
            Flexible(child: Text('\u2066$name\u2069', maxLines: 1, overflow: TextOverflow.ellipsis, style: nameStyle)),
            const SizedBox(width: 8),
            if (left != null) ...[
              Expanded(
                child: Container(
                  height: 5,
                  // Dark: a faint track (the dark border token is near-white), so only the tiffany part stands out.
                  decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: 0.14) : context.col.border,
                    borderRadius: BorderRadius.circular(99)),
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: pct,
                    heightFactor: 1,
                    child: Container(decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(99))),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Shrinks to fit rather than cutting the next level's name («…لمستوى Black»).
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: textMax),
                child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
                  child: Text(left, maxLines: 1, style: small)),
              ),
            ] else ...[
              if (t != null && next == null)
                Flexible(child: Text(context.tr('أعلى مستوى', 'Top level'), maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
              const Spacer(),
            ],
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_ios_rounded, size: 10, color: context.col.ink3),
          ]);
        }),
      ),
    );
  }
}

// ── Stat tile ─────────────────────────────────────────────────────────────────

class _StatTile extends StatelessWidget {
  final Widget icon;
  final Color iconBg;
  final String value;
  final String? unit;
  final String label;
  final VoidCallback onTap;
  const _StatTile({
    required this.icon, required this.iconBg,
    required this.value, this.unit, required this.label, required this.onTap,
  });

  // Board A: outline tile, radius 14, padding 10: icon tile + label on top, the number under it. Number and label
  // shrink (never cut) for long balances and large text.
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.col.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.col.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(
                width: 28, height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark ? context.col.surfaceSoft : iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: icon,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(label, maxLines: 1,
                    style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'],
                      fontSize: 12.5, color: context.col.ink2)),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '\u2066$value\u2069'),
                  if (unit != null)
                    TextSpan(text: ' $unit', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: context.col.ink2)),
                ]),
                maxLines: 1,
                style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'],
                  fontSize: 22, fontWeight: FontWeight.w800, color: context.col.ink0, height: 1.1),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Menu group ────────────────────────────────────────────────────────────────

class _MenuGroup extends StatelessWidget {
  final List<_MenuRow> rows;
  const _MenuGroup(this.rows);

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.col.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: context.col.border),
    ),
    child: Column(
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          rows[i],
          if (i < rows.length - 1)
            Divider(height: 1,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white.withValues(alpha: 0.07)
                  : context.col.border,
              indent: 58, endIndent: 0),
        ],
      ],
    ),
  );
}

// ── Menu row ──────────────────────────────────────────────────────────────────

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;
  final String? trailing; // a short grey note before the chevron («اكسب 20 د.ل لكل صديق»)
  const _MenuRow({required this.icon, required this.label, required this.onTap, this.badge, this.trailing});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(
          width: 34, height: 34,
          decoration: BoxDecoration(
            color: context.col.surfaceSoft,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: context.col.ink0),
        ),
        const SizedBox(width: 13),
        Expanded(child: Text(label,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500,
            fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))),
        if (trailing != null) ...[
          Flexible(
            child: Text(trailing!, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: context.col.ink3,
                fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'])),
          ),
          const SizedBox(width: 6),
        ],
        if (badge != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Text(badge!,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                color: Color(0xFF7C3AED), fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
          ),
          const SizedBox(width: 6),
        ],
        Icon(Icons.arrow_forward_ios, size: 13,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.45)
              : context.col.ink4),
      ]),
    ),
  );
}

// ── Birthday row ──────────────────────────────────────────────────────────────

class _BirthdayRow extends ConsumerStatefulWidget {
  final dynamic user;
  const _BirthdayRow({required this.user});

  @override
  ConsumerState<_BirthdayRow> createState() => _BirthdayRowState();
}

class _BirthdayRowState extends ConsumerState<_BirthdayRow> {
  bool _saving = false;

  String? get _birthday => widget.user.birthday?.toString();

  String _formatBirthday(String raw) {
    try {
      final parts = raw.split('-');
      if (parts.length >= 3) return '${parts[2]}/${parts[1]}';
      return raw;
    } catch (_) { return raw; }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 25),
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year, now.month, now.day - 1),
      locale: Localizations.localeOf(context),
    );
    if (result == null || !mounted) return;
    final formatted = '${result.year.toString().padLeft(4, '0')}-'
        '${result.month.toString().padLeft(2, '0')}-'
        '${result.day.toString().padLeft(2, '0')}';
    setState(() => _saving = true);
    try {
      await ApiClient.instance.dio.patch('/user/profile/birthday', data: {'birthday': formatted});
      ref.read(authProvider.notifier).refreshProfile();
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.errorTryAgain)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tierAsync = ref.watch(tierProvider);
    final tier = tierAsync.valueOrNull;
    final isGoldPlus = tier?.tier == 'gold' || tier?.tier == 'platinum';

    return Container(
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: context.col.border),
      ),
      child: GestureDetector(
        onTap: _birthday == null && !_saving ? _pickDate : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 34, height: 34,
              decoration: BoxDecoration(
                color: context.col.surfaceSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: _saving
                ? const Padding(padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cake_outlined, size: 17),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.s.birthdayLabel,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
                if (_birthday == null && isGoldPlus) ...[
                  const SizedBox(height: 2),
                  Text(context.s.birthdayRewardHint,
                    style: TextStyle(fontSize: 11, color: AppColors.gold)),
                ],
              ]),
            ),
            if (_birthday != null)
              Text(_formatBirthday(_birthday!),
                style: TextStyle(fontFamily: 'PlusJakartaSans',
                  fontSize: 13, fontWeight: FontWeight.w600, color: context.col.ink2))
            else
              Text(context.s.addBirthday,
                style: TextStyle(fontSize: 12, color: AppColors.primary,
                  fontWeight: FontWeight.w600, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
            const SizedBox(width: 4),
            if (_birthday == null)
              Icon(Icons.arrow_forward_ios, size: 13, color: context.col.ink4),
          ]),
        ),
      ),
    );
  }
}

// ── Edit profile sheet ────────────────────────────────────────────────────────

class _EditProfileSheet extends StatefulWidget {
  final String currentName;
  final VoidCallback onSaved;
  const _EditProfileSheet({required this.currentName, required this.onSaved});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _loading = true);
    try {
      await ApiClient.instance.dio.put('/auth/profile', data: {'name': name});
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.profileUpdated),
            backgroundColor: AppColors.success));
      }
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.errorTryAgain)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(width: 40, height: 4,
              decoration: BoxDecoration(
                color: context.col.border, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 22),
          Text(context.s.editProfileTitle,
            style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 22),
          Text(context.s.nameLabel,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.col.ink1)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              hintText: context.s.fullNameHint,
              hintStyle: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], color: context.col.ink3),
              filled: false, // outline only, no grey fill (Emad, 2026-10-23)
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.col.border)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.col.border)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 2)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _loading ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.ink0,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _loading
                ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(context.s.saveChanges,
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
                      fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Guest (signed-out) account tab ───────────────────────────────────────────
//
// A guest still needs everything in here that isn't tied to an account:
// appearance, language, city, FAQ, contact, privacy, terms, return policy —
// all of which live under /settings and were previously unreachable because the
// whole tab was replaced by the sign-in wall. Personal rows (orders, wallet,
// rewards, addresses, friends) are simply omitted rather than teasing a tap
// that bounces to sign-in.
class _GuestAccountView extends ConsumerWidget {
  const _GuestAccountView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {

    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.bg,
        elevation: 0,
        title: Text(context.tr('حسابي', 'My Account'),
          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
            fontSize: 17, fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Sign-in prompt in place of the profile card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.col.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: context.col.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('سجّل دخولك إلى باهي', 'Sign in to baahy'),
                style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
                  fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                context.tr('احفظ مفضلاتك، تابع طلباتك، واكسب مكافآت مع كل طلب.',
                  'Save favourites, track orders, and earn rewards on every order.'),
                style: TextStyle(fontSize: 13.5, color: context.col.ink2, height: 1.5)),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => safePush(context, '/signin'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(context.tr('تسجيل الدخول', 'Sign in'),
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
                      fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white)),
                ),
              ),
            ]),
          ),

          const SizedBox(height: 22),

          // Everything below needs no account.
          _MenuGroup([
            _MenuRow(
              icon: Icons.settings_outlined,
              label: context.tr('الإعدادات', 'Settings'),
              onTap: () => safePush(context, '/settings'),
            ),
            _MenuRow(
              icon: Icons.location_city_outlined,
              label: context.tr('موقع التوصيل', 'Delivery location'),
              onTap: () => safePush(context, '/city'),
            ),
            _MenuRow(
              icon: Icons.assignment_return_outlined,
              label: context.tr('سياسة الإرجاع', 'Return policy'),
              onTap: () => safePush(context, '/return-policy'),
            ),
            _MenuRow(
              icon: Icons.help_outline_rounded,
              label: context.tr('الأسئلة الشائعة', 'FAQ'),
              onTap: () => safePush(context, '/faq'),
            ),
            _MenuRow(
              icon: Icons.headset_mic_outlined,
              label: context.tr('تواصل معنا', 'Contact us'),
              onTap: () => safePush(context, '/contact'),
            ),
          ]),

          // No baahy AI banner here — the assistant is for signed-in users only.
        ],
      ),
    );
  }
}

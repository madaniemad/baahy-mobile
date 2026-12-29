// «بزنس مع باهي» screens (boards approved 15 Dec 2026, ~/baahy Marketing/business-with-baahy-2026-12/).
//   S1 account card · S2 delivered prompt · S3 hub (not a member) · S4 choose code · S5 code ready
//   S6 share sheet + 9:16 share card · S7 product reward line · S9 member hub · S10 withdraw
//   S11 first payout · S12 level reached
// Copy: formal Arabic, «كودك التسويقي», عميل (never زبون/صديق), whole dinars, the one footnote.
import 'dart:math';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/app_config.dart';
import '../../core/models/product.dart';
import '../../core/providers/app_config_provider.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/welcome_coupon_provider.dart';
import '../../core/services/direct_share.dart';
import '../../core/utils/l10n.dart';
import '../../core/utils/navigation.dart';
import '../../shared/theme/app_theme.dart';
import 'business_api.dart';
import 'reseller_api.dart';
import 'share_kit_api.dart';

export 'share_kit_api.dart';

part 'reseller_screens.dart';
part 'share_advert.dart';
part 'share_kit_posts.dart';
part 'share_kit_screens.dart';
part 'share_kit_stories.dart';

const _fb = ['Tajawal'];
TextStyle _t(double size, FontWeight w, Color c, {double? h}) =>
    TextStyle(fontFamily: 'Manrope', fontFamilyFallback: _fb, fontSize: size, fontWeight: w, color: c, height: h);

const _navy = Color(0xFF13234A);
const _navy2 = Color(0xFF0B1630);
const _tealDeep = Color(0xFF0E98A1);
const _tealSoft = Color(0xFFE3F9FA);

/// «112 د.ل» with the number isolated so it never mirrors in Arabic.
/// «10%» kept in that order inside Arabic text (bare, the bidi algorithm shows «%10»).
String pctL(num v) => '\u2066${pct(v)}%\u2069';

/// «10%*» in Arabic: the number runs left to right, the footnote star follows it in reading order (left of it), as on
/// the account card headline. Inside the isolate the star sat between «خصم» and «10%» (22 Dec end-to-end check).
String pctS(num v) => '\u2066${pct(v)}%\u2069*';

/// Server text like «حتى 10%»: isolate each percentage so the sign is not mirrored in Arabic.
String _isoPct(String s) => s.replaceAllMapped(RegExp(r'\d+(?:\.\d+)?%'), (m) => '\u2066${m[0]}\u2069');

/// A level name after «لتصبح»: the accusative (مؤثر → مؤثراً) for a one-word name that can take it.
String _asPredicate(String name) {
  final n = name.trim();
  if (n.contains(' ') || n.isEmpty || RegExp(r'[ةاىءًٌٍ]$').hasMatch(n)) return n;
  return '$nاً';
}

/// Board style for money: a big number with a small «د.ل».
Widget _money(BuildContext c, num v, double size, Color color, {FontWeight w = FontWeight.w900}) => Text.rich(
      TextSpan(children: [
        TextSpan(text: '${v.toInt()}', style: _t(size, w, color, h: 1.1)),
        TextSpan(text: c.isAr ? ' د.ل' : ' LYD', style: _t(size * 0.5, FontWeight.w600, color)),
      ]),
      textDirection: c.isAr ? TextDirection.rtl : TextDirection.ltr,
    );

String _lyd(BuildContext c, num v) => c.isAr ? '\u2066${v.toInt()}\u2069 د.ل' : '${v.toInt()} LYD';

String _footnote(BuildContext c, BizProgramme? p) => p?.footnote ?? '*تختلف المكافأة حسب المنتج، وفق شروط البرنامج';

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S1 · Account card (above «طلباتي»)
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class BizAccountCard extends ConsumerWidget {
  const BizAccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    if (hub == null || !hub.enabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: _BizSweepCard(hub: hub),
    );
  }
}

/// Board A «Tiffany sweep» (approved 17 Dec 2026, ~/baahy Marketing/app-design-2026-12-17/account-APPROVED-A-…):
/// the brand gradient, three share-list products fanned on the end side, and either the pitch (not joined) or her
/// balance with «شارك كودك» / «التفاصيل» (joined). Buttons are ink (white in dark), never a tiffany fill.
class _BizSweepCard extends StatelessWidget {
  final BizHub hub;
  const _BizSweepCard({required this.hub});

  static const _ink = Color(0xFF08122B);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : _ink;
    final m = hub.member;
    final body = m == null ? _pitch(context, fg, dark) : _joined(context, m, fg, dark);
    return GestureDetector(
      onTap: () => safePush(context, '/business'),
      behavior: HitTestBehavior.opaque,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          // Emad's mock-up (20 Dec 2026): light tiffany behind the text, deeper behind the picture.
          gradient: LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: dark
                ? const [Color(0xFF14363A), Color(0xFF0E98A1)]
                : const [Color(0xFFD3F8FA), Color(0xFF9DEEF3), Color(0xFF3FDCE5)],
          ),
        ),
        // Emad's mock-up (20 Dec 2026): text on the right, the studio's picture on the left (decor layer, the three
        // live product photos at its slots, the share circle on top). The card's text is Arabic, so it is always RTL.
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: LayoutBuilder(builder: (context, c) {
            final artW = c.maxWidth * 0.36;
            return Stack(children: [
              Positioned.fill(child: LayoutBuilder(builder: (context, cc) {
                final k = min(cc.maxHeight / _BizArt.h, (artW + 12) / _BizArt.w);
                return Align(alignment: Alignment.centerLeft, child: _BizArt(images: hub.cardImages, k: k));
              })),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 10, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: body),
                  SizedBox(width: artW),
                ]),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _btn(String label, {required bool solid, required bool dark, IconData? icon, required VoidCallback onTap, bool wide = false}) {
    final fill = dark ? Colors.white : _ink;
    final text = solid ? (dark ? _ink : Colors.white) : fill;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: BoxConstraints(minHeight: wide ? 44 : 40),
        padding: EdgeInsets.symmetric(horizontal: wide ? 8 : 14, vertical: 4),
        decoration: BoxDecoration(
          color: solid ? fill : Colors.transparent,
          borderRadius: BorderRadius.circular(wide ? 14 : 12),
          border: Border.all(color: fill, width: 1.4),
        ),
        child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          // Shrinks a little on a narrow card / large text rather than cutting the label to «شارك …» (audit 22 Dec).
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: _t(13.5, FontWeight.w800, text)),
            ),
          ),
          if (icon != null) ...[const SizedBox(width: 6), Icon(icon, size: 15, color: text)],
        ]),
      ),
    );
  }

  Widget _pitch(BuildContext context, Color fg, bool dark) {
    final rate = hub.programme?.topRate ?? 15;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('بزنس مع باهي', style: _t(17, FontWeight.w900, fg)),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text('روّج للمنتجات واربح عمولة على كل طلب', maxLines: 1, style: _t(12.5, FontWeight.w600, fg, h: 1.35)),
      ),
      const SizedBox(height: 8),
      Text('شارك منتجات باهي', style: _t(19, FontWeight.w900, fg, h: 1.3)),
      Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'واربح حتى '),
          TextSpan(text: pctL(rate)),
          const TextSpan(text: '*'),
        ]),
        style: _t(19, FontWeight.w900, fg, h: 1.3),
      ),
      const SizedBox(height: 4),
      Text('من كل عميل جديد يطلب باستخدام كودك', style: _t(12, FontWeight.w500, fg.withValues(alpha: 0.85), h: 1.4)),
      const SizedBox(height: 12),
      _btn('اعرف المزيد', solid: true, dark: dark, icon: Icons.arrow_forward_ios_rounded, onTap: () => safePush(context, '/business')),
      const SizedBox(height: 8),
      Text(_footnote(context, hub.programme), style: _t(9.5, FontWeight.w500, fg.withValues(alpha: 0.7), h: 1.4)),
    ]);
  }

  Widget _joined(BuildContext context, BizMember m, Color fg, bool dark) {
    final level = hub.month?.levelName ?? '';
    Widget amount(String label, int v) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: _t(12, FontWeight.w600, fg.withValues(alpha: 0.8))),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: _money(context, v, 24, fg)),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      // Emad's mock-up (20 Dec 2026): the name big with the level pill, then what it is, so the card explains itself.
      Row(children: [
        Flexible(child: Text('بزنس مع باهي', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(17, FontWeight.w900, fg))),
        if (level.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: dark ? 0.9 : 0.85), borderRadius: BorderRadius.circular(99)),
            child: Text(level, style: _t(11.5, FontWeight.w800, _ink)),
          ),
        ],
      ]),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text('روّج للمنتجات واربح عمولة على كل طلب', maxLines: 1, style: _t(12.5, FontWeight.w600, fg, h: 1.35)),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: amount('رصيدك', m.balance)),
        const SizedBox(width: 10),
        Expanded(child: amount('قيد الانتظار', m.pending)),
      ]),
      const SizedBox(height: 12),
      // A paused code cannot be shared (audit 22 Dec): say so instead of «شارك كودك».
      if (!m.active) ...[
        Text('كودك موقوف حالياً', style: _t(13, FontWeight.w800, fg)),
        if (m.pausedReason != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(m.pausedReason!, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(11.5, FontWeight.w500, fg.withValues(alpha: 0.85), h: 1.35)),
          ),
        const SizedBox(height: 8),
        _btn('التفاصيل', solid: false, dark: dark, wide: true, onTap: () => safePush(context, '/business')),
      ] else
        LayoutBuilder(builder: (context, c) {
          final share = _btn('شارك كودك', solid: true, dark: dark, wide: true, icon: Icons.ios_share_rounded, onTap: () => showBizShareSheet(context));
          final details = _btn('التفاصيل', solid: false, dark: dark, wide: true, onTap: () => safePush(context, '/business'));
          // A 320 pt phone leaves the text side about 160 pt: two buttons side by side cut «شارك كودك», so they stack.
          if (c.maxWidth < 190) return Column(children: [share, const SizedBox(height: 8), details]);
          return Row(children: [
            Expanded(flex: 3, child: share),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: details),
          ]);
        }),
    ]);
  }
}

/// The card's picture from the studio (20 Dec 2026, Emad's mock-up; slots.json in ~/baahy Marketing/business-with-baahy-2026-12/
/// account-card-emad-2026-12-20/): a 140×102 pt canvas, decor layer, the three photos at their slots, the share circle on top.
/// [k] scales the whole canvas.
class _BizArt extends StatelessWidget {
  final List<String> images;
  final double k;
  const _BizArt({required this.images, required this.k});

  static const double w = 140, h = 102;
  // cx, cy, size, rotation (°, + = clockwise), in paint order (the centre one last, on top).
  static const _slots = [(38.5, 27.0, 44.0, -8.0), (37.5, 78.0, 43.0, -4.0), (70.5, 51.0, 50.0, 8.0)];

  @override
  Widget build(BuildContext context) {
    Widget tile(String url, (double, double, double, double) s) {
      final (cx, cy, size, rot) = s;
      final side = size * k;
      return Positioned(
        left: cx * k - side / 2,
        top: cy * k - side / 2,
        child: Transform.rotate(
          angle: rot * pi / 180,
          child: Container(
            width: side,
            height: side,
            padding: EdgeInsets.all(1.6 * k),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(7.5 * k),
              boxShadow: [BoxShadow(color: const Color(0xFF08122B).withValues(alpha: 0.15), blurRadius: 3 * k, offset: Offset(0, 1 * k))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5.9 * k),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                memCacheWidth: 240,
                placeholder: (_, __) => const ColoredBox(color: Color(0xFFF4F5F5)),
                errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFFF4F5F5)),
              ),
            ),
          ),
        ),
      );
    }

    // Slots in paint order map to the photos: top-left = 1st, bottom-left = 3rd, centre = 2nd (the main one).
    final order = [0, 2, 1];
    return SizedBox(
      width: w * k,
      height: h * k,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Image.asset('assets/images/biz_card_decor.png', fit: BoxFit.fill)),
        if (images.isNotEmpty)
          for (var i = 0; i < 3; i++) tile(images[order[i] % images.length], _slots[i]),
        Positioned.fill(child: Image.asset('assets/images/biz_card_front.png', fit: BoxFit.fill)),
      ]),
    );
  }
}

/// Wallet screen: «رصيدك من بزنس مع باهي» (members) or the programme line.
class BizWalletRow extends ConsumerWidget {
  const BizWalletRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    if (hub == null || !hub.enabled) return const SizedBox.shrink();
    final m = hub.member;
    return GestureDetector(
      onTap: () => safePush(context, '/business'),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
        child: Row(children: [
          const Icon(Icons.ios_share_rounded, color: AppColors.teal700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                m == null ? 'بزنس مع باهي: اربح من كل عميل جديد يطلب باستخدام كودك' : 'رصيدك من بزنس مع باهي: ${_lyd(context, m.balance)}',
                style: _t(13, FontWeight.w700, context.col.ink0)),
          ),
          Text('اعرف المزيد', style: _t(12, FontWeight.w700, AppColors.teal700)),
        ]),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S2 · After delivery (order screen)
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class BizDeliveredPrompt extends ConsumerWidget {
  final int? productId;
  final String? productName;
  final String? image;
  final int? price;
  const BizDeliveredPrompt({super.key, this.productId, this.productName, this.image, this.price});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    if (hub == null || !hub.enabled) return const SizedBox.shrink();
    // A member reads her own rate this month (review 16 Dec); someone not in the programme yet reads the top «حتى».
    final m = hub.member;
    final mine = m != null && hub.month != null;
    final rate = mine ? hub.month!.rate : (hub.programme?.topRate ?? 15);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary, width: 2),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.14), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.favorite_border_rounded, color: AppColors.primary, size: 26),
          const SizedBox(width: 10),
          Expanded(child: Text('هل أعجبك طلبك؟', style: _t(21, FontWeight.w900, context.col.ink0))),
        ]),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: mine ? 'روّج له لمتابعيك وعملائك، واربح ' : 'روّج له لمتابعيك وعملائك، واربح حتى '),
            TextSpan(text: pctL(rate), style: _t(16, FontWeight.w900, context.col.ink0)),
            WidgetSpan(alignment: PlaceholderAlignment.top, child: Text('*', style: _t(12, FontWeight.w900, context.col.ink0))),
            const TextSpan(text: ' من كل عميل جديد يطلب باستخدام كودك.'),
          ]),
          style: _t(15.5, FontWeight.w500, context.col.ink0, h: 1.55),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: () {
              if (m == null || !m.active) {
                safePush(context, '/business');
                return;
              }
              showBizShareSheet(context, productId: productId, productName: productName, image: image, price: price);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            child: Text('شارك المنتج', style: _t(17, FontWeight.w800, Colors.white)),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text('ولعملائك الجدد خصم ${pctL(hub.programme?.discount ?? 10)}', style: _t(13.5, FontWeight.w500, context.col.ink2)),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(_footnote(context, hub.programme), textAlign: TextAlign.center, style: _t(11.5, FontWeight.w400, context.col.ink3)),
        ),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S7 · Product page: reward line (members) and the offer a link brought (customers)
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class BizProductRewardLine extends ConsumerWidget {
  final int productId;
  final Product? product;

  /// The size/colour picked, when it has its own price (the reward follows it).
  final int? variationId;
  const BizProductRewardLine({super.key, required this.productId, this.product, this.variationId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(bizProductRewardProvider((id: productId, variationId: variationId))).valueOrNull;
    if (r == null || r.reward <= 0) return const SizedBox.shrink();
    // Slim for members (Emad 17 Dec: «more subtle, not take over the product page»): one tiffany strip with the
    // amount and a small «شارك». The big «شارك واربح» button is gone (the top share icon opens the same sheet) and
    // «احفظ» is a bookmark icon in the top bar (BizSaveProductIcon). No green (brand rule).
    void share() => product != null
        ? bizShareProduct(context, ref, product!, variationId: variationId)
        : showBizShareSheet(context, productId: productId, url: r.url);
    // Approved board A (studio, 17 Dec): 42 pt strip, radius 12, #E9FBFC, gift icon, only the amount bold, a 32 pt
    // solid-tiffany «شارك» pill at the end. Tapping anywhere opens sharing.
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: context.isDark ? _tealSoft.withValues(alpha: 0.12) : const Color(0xFFE9FBFC),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: share,
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 5, 0),
              child: Row(children: [
                const Icon(Icons.card_giftcard_rounded, size: 18, color: _tealDeep),
                const SizedBox(width: 6),
                // The exact amount at her level today; «حتى» only while sizes at different prices are unpicked. The
                // whole sentence always shows: on narrow phones it shrinks a little rather than being cut.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text.rich(
                      TextSpan(children: [
                        // Emad's wording (29 Dec 2026), replacing «مكافأتك: … على أول طلب لعميل جديد بكودك».
                        TextSpan(text: context.isAr
                            ? (r.varies ? 'سوّق هذا المنتج واكسب: حتى ' : 'سوّق هذا المنتج واكسب: ')
                            : (r.varies ? 'Promote this product and earn: up to ' : 'Promote this product and earn: ')),
                        TextSpan(text: '${r.reward.toInt()}', style: _t(12.5, FontWeight.w800, context.col.ink0)),
                        TextSpan(text: context.isAr ? ' د.ل' : ' LYD'),
                      ]),
                      maxLines: 1,
                      style: _t(12.5, FontWeight.w500, context.col.ink1),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16)),
                  child: Text('شارك', style: _t(13, FontWeight.w700, Colors.white, h: 1)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The share icon on the product page: «شارك واربح» for members with a reward on it. Returns false when the
/// caller should fall back to the plain share.
///
/// [variationId] must be the size the page shows: the reward line watches the reward under that key, and reading
/// any other key (it was always «no size») found nothing loaded on products with sizes, so the strip's «شارك» did
/// nothing and the top icon fell back to the plain share (22 Dec).
Future<bool> bizShareProduct(BuildContext context, WidgetRef ref, Product p, {int? variationId}) async {
  final r = ref.read(bizProductRewardProvider((id: p.id, variationId: variationId))).valueOrNull;
  if (r == null || r.reward <= 0) return false;
  // The size she picked, when it has its own price: the card and message show that price, as the page does (22 Dec).
  final v = variationId == null ? null : p.variations.where((x) => x.id == variationId).firstOrNull;
  final regular = v?.price ?? p.price;
  final sale = v != null ? v.salePrice : p.salePrice;
  final onSale = sale != null && sale > 0 && sale < regular;
  await showBizShareSheet(context,
      productId: p.id,
      productName: context.isAr ? p.nameAr : p.name,
      image: p.images.isNotEmpty ? p.images.first : null,
      price: (onSale ? sale : regular).round(),
      oldPrice: onSale ? regular.round() : null,
      url: r.url);
  return true;
}

/// A guest keeps the link's offer until she signs in; once signed in it shows only while the server still holds a
/// promoter's offer for her (not a new customer, or her first order placed → gone). Audit 16 Dec.
bool _offerStillHers(WidgetRef ref) {
  if (!ref.watch(authProvider.select((a) => a.isLoggedIn))) return true;
  final w = ref.watch(welcomeCouponProvider);
  return w.hasValue && (w.value?.isBusiness ?? false);
}

/// «عرض من نور: خصم 10% على طلبك الأول»: above the product page while a promoter's offer is held.
class BizOfferBar extends ConsumerWidget {
  const BizOfferBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(bizOfferProvider);
    if (o == null || o.bar.isEmpty || !_offerStillHers(ref)) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      color: _navy,
      child: Row(children: [
        const Icon(Icons.local_offer_outlined, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(_isoPct(o.bar), style: _t(12.5, FontWeight.w700, Colors.white))),
      ]),
    );
  }
}

/// Under the price, while a promoter's offer is held: «خصم 10% على طلبك الأول (كود NOOR25)».
class BizOfferLine extends ConsumerWidget {
  const BizOfferLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(bizOfferProvider);
    if (o == null || o.bar.isEmpty || !_offerStillHers(ref)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        const Icon(Icons.local_offer_outlined, size: 15, color: AppColors.teal700),
        const SizedBox(width: 6),
        Flexible(child: Text('${_isoPct(o.offerText)} (كود ${o.code})', style: _t(13, FontWeight.w700, AppColors.teal700))),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// Hub: S3 (not a member) and S9 (member)
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class BusinessHubScreen extends ConsumerStatefulWidget {
  const BusinessHubScreen({super.key});
  @override
  ConsumerState<BusinessHubScreen> createState() => _BusinessHubScreenState();
}

class _BusinessHubScreenState extends ConsumerState<BusinessHubScreen> {
  bool _levelChecked = false;

  @override
  void initState() {
    super.initState();
    // Always fresh on open: balances and statuses move with deliveries. S11/S12 are judged on that fresh copy only,
    // never on the cached one shown meanwhile (audit 2026-12-16: the celebration came one visit late).
    Future.microtask(() async {
      ref.invalidate(bizHubProvider);
      try {
        await ref.read(bizHubProvider.future);
      } catch (_) {}
      if (mounted) setState(() => _fresh = true);
    });
  }

  bool _fresh = false;

  Future<void> _checkLevel(BizHub hub) async {
    if (_levelChecked || hub.month == null || hub.member == null) return;
    _levelChecked = true;
    final p = await SharedPreferences.getInstance();
    // S11: the first reward has become available (balance > 0, never withdrawn). Once per member: keyed on the
    // member (or her account), not the code, so changing the code does not show it again (audit 22 Dec). The old
    // per-code key still counts as seen.
    final mem = hub.member!;
    final who = mem.id != null ? 'm${mem.id}' : 'u${ref.read(authProvider).user?.id ?? mem.code}';
    final readyKey = 'biz_first_ready_seen_$who';
    final seenBefore = p.getBool(readyKey) == true || p.getBool('biz_first_ready_seen_${mem.code}') == true;
    if (hub.firstPayout && mem.balance > 0 && (!seenBefore || kBizDemo == 'ready') && mounted) {
      await p.setBool(readyKey, true);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FirstRewardScreen(
          hub: hub,
          onWithdraw: () {
            Navigator.of(context).pop();
            showBizWithdrawSheet(context, ref, ref.read(bizHubProvider).valueOrNull ?? hub);
          },
        ),
      ));
    }
    final m = hub.month!;
    final now = DateTime.now();
    final key = 'biz_level_seen_${now.year}_${now.month}';
    final seen = p.getInt(key);
    await p.setInt(key, m.level);
    // A level above the first, reached since she last looked this month (S12). Not on first sight of a month
    // that already started at level 1.
    if (((seen != null && m.level > seen && m.level > 1) || kBizDemo == 'levelup') && mounted) {
      await showBizLevelUp(context, hub);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bizHubProvider);
    final hub = async.valueOrNull;
    if (_fresh && !async.isLoading && hub != null && hub.isMember) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkLevel(hub));
    }
    // The hub opens on the navy header: white status bar text (boards S3/S9).
    // The terms screen of a staff-added member is white, like the intro: dark status bar text there.
    final dark = hub != null && hub.enabled && !(hub.isMember && !hub.member!.termsAccepted);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : (context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark),
      child: Scaffold(
        backgroundColor: context.col.bg,
        body: async.isLoading && hub == null
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : hub == null && async.hasError
                // Could not reach the server (and nothing loaded before): an error with a retry, not «غير متاح».
                ? _Unavailable(onRetry: () => ref.invalidate(bizHubProvider))
                : hub == null || !hub.enabled
                ? const _Unavailable()
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () => ref.refresh(bizHubProvider.future),
                    child: hub.isMember
                        ? (hub.member!.termsAccepted ? _MemberView(hub: hub) : _TermsGate(hub: hub))
                        : _IntroView(hub: hub),
                  ),
      ),
    );
  }
}

/// A member staff added (invitation card, «Add member»): a welcome shown once, in place of the hub. Not an acceptance
/// step (Emad 25 Dec: no «agree», «terms apply» as a small optional link, no point 6); «ابدأ الآن» records that she saw it.
class _TermsGate extends ConsumerStatefulWidget {
  final BizHub hub;
  const _TermsGate({required this.hub});
  @override
  ConsumerState<_TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends ConsumerState<_TermsGate> {
  bool _busy = false;

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await BizApi.acceptTerms();
      ref.invalidate(bizHubProvider);
      await ref.read(bizHubProvider.future);
    } catch (e) {
      if (mounted) _kitToast(context, bizError(e, true));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.hub.member!;
    final p = widget.hub.programme;
    // Points 1–5: «يحق لباهي إيقاف أي كود…» stays in the full terms only (Emad 25 Dec).
    final terms = _BusinessJoinScreenState._termsFor(p).where((t) => !t.startsWith('يحق لباهي')).toList();
    return Column(children: [
      Expanded(
        child: ListView(padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 16), children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.arrow_back_rounded, color: context.col.ink0),
                padding: EdgeInsets.zero,
                alignment: AlignmentDirectional.centerStart),
          ),
          const SizedBox(height: 6),
          Text('مرحباً بك في بزنس مع باهي', style: _t(24, FontWeight.w900, context.col.ink0)),
          const SizedBox(height: 8),
          Text('كودك جاهز، ويمكنك البدء مباشرة.',
              style: _t(15, FontWeight.w500, context.col.ink2, h: 1.5)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.12 : 1), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Text('كودك', style: _t(13, FontWeight.w600, context.col.ink2)),
              const Spacer(),
              Text(m.code, textDirection: TextDirection.ltr, style: _t(24, FontWeight.w800, context.col.ink0)),
            ]),
          ),
          const SizedBox(height: 26),
          Text('باختصار', style: _t(18, FontWeight.w800, context.col.ink0)),
          const SizedBox(height: 12),
          for (var i = 0; i < terms.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), shape: BoxShape.circle),
                  child: Text('${i + 1}', style: _t(12, FontWeight.w800, AppColors.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(terms[i], style: _t(15, FontWeight.w500, context.col.ink0, h: 1.45))),
              ]),
            ),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Small and optional: opens the full terms (Emad 25 Dec: «terms and conditions apply at the bottom»).
            GestureDetector(
              onTap: () => launchUrl(Uri.parse(p?.termsUrl ?? 'https://baahy.com/business/terms'), mode: LaunchMode.inAppBrowserView),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                // No underline: it cuts through the Arabic dots.
                child: Text('تُطبَّق الشروط والأحكام', style: _t(13, FontWeight.w600, context.col.ink3)),
              ),
            ),
            const SizedBox(height: 4),
            _PrimaryButton(label: 'ابدأ الآن', busy: _busy, onTap: _accept),
          ]),
        ),
      ),
    ]);
  }
}

class _Unavailable extends StatelessWidget {
  /// Set when the hub could not be loaded (a connection problem), not when the programme is off.
  final VoidCallback? onRetry;
  const _Unavailable({this.onRetry});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(children: [
          Align(alignment: AlignmentDirectional.centerStart, child: BackButton(color: context.col.ink0)),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(onRetry == null ? 'بزنس مع باهي غير متاح حالياً' : 'تعذّر تحميل بزنس مع باهي. تحقّق من اتصالك وحاول مرة أخرى.',
                      textAlign: TextAlign.center, style: _t(15, FontWeight.w600, context.col.ink2, h: 1.5)),
                  if (onRetry != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: onRetry,
                      style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: Text('إعادة المحاولة', style: _t(14, FontWeight.w700, AppColors.primary)),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _HubHeaderBar extends StatelessWidget {
  final String? code;
  const _HubHeaderBar({this.code});
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        // A floor, not a fixed height: at 1.3× text the title grows instead of being clipped (audit 22 Dec).
        constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 44),
        // A row, not a centred title with the code laid over it: a 12-character code at large text on a small
        // phone covered «بزنس مع باهي» (22 Dec end-to-end check). The title gives way (ellipsis), the code shrinks to fit.
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => context.canPop() ? context.pop() : context.go('/account'),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('بزنس مع باهي', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(17, FontWeight.w700, Colors.white)),
            ),
          ),
          if (code != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, end: 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code!));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم نسخ كودك $code')));
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsetsDirectional.fromSTEB(11, 2, 9, 2),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(9999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(code!,
                        textDirection: TextDirection.ltr, style: _t(13, FontWeight.w700, Colors.white).copyWith(letterSpacing: 0.4)),
                    const SizedBox(width: 5),
                    Icon(Icons.copy_rounded, size: 14, color: Colors.white.withValues(alpha: 0.7)),
                  ]),
                ),
              ),
                ),
              ),
            ),
        ]),
      );
}

// ── S3 ──────────────────────────────────────────────────────────────────────────────────────────────────────

class _IntroView extends StatelessWidget {
  final BizHub hub;
  const _IntroView({required this.hub});

  @override
  Widget build(BuildContext context) {
    final p = hub.programme!;
    final top = pct(p.topRate);
    return Column(children: [
      Expanded(
        child: ListView(padding: EdgeInsets.zero, children: [
          Stack(children: [
            Container(
              height: 330,
              clipBehavior: Clip.hardEdge,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy, Color(0xFF12808F), Color(0xFF14A3B0)]),
              ),
              // The board's faint arc on the side of the header.
              child: Stack(children: [
                PositionedDirectional(
                  top: 150,
                  start: -150,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.5),
                    ),
                  ),
                ),
              ]),
            ),
            SafeArea(
              bottom: false,
              child: Column(children: [
                const _HubHeaderBar(),
                const SizedBox(height: 4),
                Text('روّج لباهي بين متابعيك وعملائك', style: _t(16, FontWeight.w500, Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('اربح حتى ', style: _t(30, FontWeight.w800, Colors.white)),
                  Text('$top%', textDirection: TextDirection.ltr, style: _t(66, FontWeight.w900, Colors.white, h: 1)),
                  Padding(padding: const EdgeInsets.only(bottom: 40), child: Text('*', style: _t(26, FontWeight.w800, Colors.white))),
                ]),
                const SizedBox(height: 6),
                Text('من كل عميل جديد يطلب باستخدام كودك', style: _t(17, FontWeight.w500, Colors.white)),
                const SizedBox(height: 26),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: context.col.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.col.border),
                      boxShadow: AppShadows.shadowCard,
                    ),
                    child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _Step(n: 1, icon: Icons.ios_share_rounded, label: 'شارك كودك'),
                      _Step(n: 2, icon: Icons.inventory_2_outlined, label: 'يطلب العميل ويستلم طلبه'),
                      _Step(n: 3, icon: Icons.paid_outlined, label: 'تحصل على مكافأتك'),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(children: [
              Text('كم تربح؟', style: _t(19, FontWeight.w800, context.col.ink0)),
              const SizedBox(width: 12),
              Expanded(
                child: Text('حسب عدد عملائك الجدد هذا الشهر',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: _t(12.5, FontWeight.w500, context.col.ink3)),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _LevelsCard(p: p)),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.star_border_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                  child: Text('عند بلوغك مستوى جديداً، تُحتسب الطلبات الأولى لعملائك الجدد هذا الشهر بنسبة المستوى الجديد',
                      style: _t(13, FontWeight.w700, context.col.ink0, h: 1.5))),
            ]),
          ),
          const SizedBox(height: 8),
          // The footnote belongs to the rates above, so it sits before the store card (audit 16 Dec).
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(p.footnote, style: _t(11.5, FontWeight.w400, context.col.ink3)),
          ),
          // Track B: her own store (hidden unless the programme is on for her).
          const ResellerHubCard(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => launchUrl(Uri.parse(p.termsUrl), mode: LaunchMode.inAppBrowserView),
                child: Text('الشروط والأحكام', style: _t(12.5, FontWeight.w700, AppColors.teal700)),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: _PrimaryButton(label: 'ابدأ الآن', onTap: () => safePush(context, '/business/join')),
        ),
      ),
    ]);
  }
}

class _Step extends StatelessWidget {
  final int n;
  final IconData icon;
  final String label;
  const _Step({required this.n, required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.12 : 1), shape: BoxShape.circle),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            PositionedDirectional(
              top: -5,
              start: -6,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: _navy2, shape: BoxShape.circle),
                child: Text('$n', style: _t(11, FontWeight.w800, Colors.white)),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: _t(13.5, FontWeight.w800, context.col.ink0, h: 1.4)),
        ]),
      );
}

class _LevelsCard extends StatelessWidget {
  final BizProgramme p;
  const _LevelsCard({required this.p});


  @override
  Widget build(BuildContext context) {
    const ex = 480;
    final rates = p.levels.map((l) => l.rate).toSet().toList()..sort();
    return Container(
      decoration:
          BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: context.col.border), color: context.col.surface),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < p.levels.length; i++) ...[
          if (i > 0) Divider(height: 1, color: context.col.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.levels[i].name, style: _t(16, FontWeight.w800, context.col.ink0)),
                    const SizedBox(height: 2),
                    Text(_levelRange(p.levels[i]), style: _t(12.5, FontWeight.w500, context.col.ink3)),
                  ]),
                ),
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'حتى ', style: _t(15, FontWeight.w700, i == 0 ? context.col.ink0 : _tealDeep)),
                  TextSpan(text: pctL(p.levels[i].rate), style: _t(22, FontWeight.w900, i == 0 ? context.col.ink0 : _tealDeep)),
                ])),
              ]),
              // The partner extra on its own full-width line: with its condition (Emad 22 Dec) it no longer fits beside the rate.
              if (p.levels[i].repeatRate != null && p.levels[i].repeatRate! > 0) ...[
                const SizedBox(height: 6),
                Text.rich(TextSpan(style: _t(11.5, FontWeight.w500, context.col.ink3, h: 1.4), children: [
                  const TextSpan(text: '+ حتى '),
                  TextSpan(text: pctL(p.levels[i].repeatRate!), style: _t(11.5, FontWeight.w800, context.col.ink0)),
                  TextSpan(text: ' من الطلبات التالية لعملائك لمدة ${_daysAr(p.repeatDays)}، ما دمت في هذا المستوى كل شهر'),
                ])),
              ],
            ]),
          ),
        ],
        Container(
          width: double.infinity,
          color: _tealSoft.withValues(alpha: context.isDark ? 0.08 : 0.55),
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('مثال: طلب بقيمة ${_lyd(context, ex)}', style: _t(12.5, FontWeight.w500, context.col.ink2)),
            const SizedBox(height: 6),
            Wrap(spacing: 18, runSpacing: 4, children: [
              for (final r in rates)
                Text.rich(TextSpan(style: _t(13.5, FontWeight.w500, context.col.ink0), children: [
                  TextSpan(text: '${p.levels.where((l) => l.rate == r).map((l) => l.name).join(' و')}: حتى '),
                  TextSpan(text: pct(p.example(ex, r)), style: _t(17, FontWeight.w900, context.col.ink0)),
                  TextSpan(text: context.isAr ? ' د.ل' : ' LYD'),
                ])),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ── S9 ──────────────────────────────────────────────────────────────────────────────────────────────────────

// Compact hub, board S9 v2 approved by Emad 2026-12-16 (spec: baahy Marketing/business-with-baahy-2026-12/
// hub-compact-2026-12-16/spec.md). Balance, one level card (details in a sheet), three actions, the latest three
// customers, her store, one footer line.
class _MemberView extends ConsumerWidget {
  final BizHub hub;
  const _MemberView({required this.hub});

  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = hub.member!;
    final month = hub.month;
    final p = hub.programme!;
    final top = MediaQuery.paddingOf(context).top;
    return ListView(padding: EdgeInsets.zero, children: [
      Stack(children: [
        // Navy ends 32 under the level card's top edge (the card overlaps it).
        Container(
          height: top + 189,
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy, Color(0xFF14405C)]),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: top),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _HubHeaderBar(code: m.code),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('رصيدك', style: _t(13, FontWeight.w500, Colors.white.withValues(alpha: 0.7), h: 1.15)),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: '${m.balance}', style: _t(40, FontWeight.w800, Colors.white, h: 1.1).copyWith(letterSpacing: -0.5)),
                          TextSpan(
                              text: context.isAr ? '  د.ل' : '  LYD', style: _t(17, FontWeight.w500, Colors.white.withValues(alpha: 0.85))),
                        ]),
                        maxLines: 1,
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 84, minHeight: 40),
                      child: ElevatedButton(
                        onPressed: () => showBizWithdrawSheet(context, ref, hub),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _navy2,
                            elevation: 0,
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                            minimumSize: const Size(84, 40),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        child: Text('سحب', style: _t(15, FontWeight.w700, const Color(0xFF0E1414))),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'قيد الانتظار: ', style: _t(13, FontWeight.w500, Colors.white.withValues(alpha: 0.7))),
                    TextSpan(text: '\u2066${m.pending}\u2069', style: _t(13, FontWeight.w700, AppColors.primary)),
                    TextSpan(text: context.isAr ? ' د.ل' : ' LYD', style: _t(13, FontWeight.w500, AppColors.primary)),
                  ]),
                  style: const TextStyle(height: 1.4),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            if (month != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _LevelCard(month: month, onTap: () => _showLevelSheet(context, hub)),
              ),
          ]),
        ),
      ]),
      if (!m.active)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration:
                BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.danger.withValues(alpha: 0.4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('كودك موقوف حالياً. للاستفسار تواصل مع فريق باهي.', style: _t(13, FontWeight.w600, AppColors.danger)),
              if (m.pausedReason != null) ...[
                const SizedBox(height: 4),
                Text('السبب: ${m.pausedReason}', style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.45)),
              ],
            ]),
          ),
        ),
      // A paused code cannot be shared: no actions (audit 2026-12-16).
      if (m.active)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            Expanded(
              child: _ActionTile(icon: Icons.ios_share_rounded, label: 'شارك كودك', primary: true, onTap: () => showBizShareSheet(context)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(icon: Icons.auto_awesome_mosaic_outlined, label: 'منشورات', onTap: () => openKitShare(context, null)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(
                  icon: Icons.collections_bookmark_outlined, label: 'مختاراتي', onTap: () => safePush(context, '/business/picks')),
            ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Row(children: [
          Text('عملائي', style: _t(17, FontWeight.w700, context.col.ink0, h: 1.4)),
          const Spacer(),
          if (hub.customers.length > _shown || hub.customersHasMore)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _AllCustomersScreen())),
              child: Text('عرض الكل', style: _t(13, FontWeight.w700, _tealDeep)),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: hub.customers.isEmpty
            ? _HubCard(
                child: SizedBox(
                  height: 56,
                  child: Row(children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.12 : 1), shape: BoxShape.circle),
                      child: const Icon(Icons.group_outlined, size: 18, color: _tealDeep),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('لا يوجد عملاء بعد. كل من يطلب بكودك يظهر هنا.',
                          maxLines: 2, style: _t(13, FontWeight.w500, context.col.ink2, h: 1.35)),
                    ),
                  ]),
                ),
              )
            : _CustomerList(customers: hub.customers.take(_shown).toList()),
      ),
      // Track B: her own store (hidden unless the programme is on for her).
      const ResellerHubRow(),
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(
            onPressed: () => launchUrl(Uri.parse(p.termsUrl), mode: LaunchMode.inAppBrowserView),
            child: Text('الشروط والأحكام', style: _t(13, FontWeight.w700, _tealDeep)),
          ),
          Container(width: 1, height: 12, color: context.col.borderStrong),
          TextButton(
            onPressed: () => _showSettings(context, ref, m),
            child: Text('الإعدادات', style: _t(13, FontWeight.w700, context.col.ink2)),
          ),
        ]),
      ),
      SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
    ]);
  }
}

/// White, 1 pt border, radius 12, no shadow: every card on the compact hub.
class _HubCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _HubCard({required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 14)});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
            color: context.col.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  const _ActionTile({required this.icon, required this.label, required this.onTap, this.primary = false});
  @override
  Widget build(BuildContext context) => Material(
        color: primary ? AppColors.primary : context.col.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: primary ? BorderSide.none : BorderSide(color: context.col.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 22, color: primary ? Colors.white : _tealDeep),
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, style: _t(13.5, FontWeight.w700, primary ? Colors.white : context.col.ink0, h: 1.2)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// The level card on the navy edge: level and rate, the next level, progress, «التفاصيل». The whole card opens the sheet.
class _LevelCard extends StatelessWidget {
  final BizMonth month;
  final VoidCallback onTap;
  const _LevelCard({required this.month, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final next = month.nextAt;
    final frac = next == null || next == 0 ? 1.0 : (month.count / next).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _HubCard(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 24),
            child: Row(children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${month.levelName} · حتى ', style: _t(16, FontWeight.w700, context.col.ink0)),
                TextSpan(text: pctL(month.rate), style: _t(16, FontWeight.w700, context.col.ink0)),
              ])),
              const SizedBox(width: 8),
              if (month.nextName != null)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: 'التالي: ', style: _t(12.5, FontWeight.w500, context.col.ink3)),
                      TextSpan(text: '${month.nextName} · حتى ${pctL(month.nextRate ?? 0)}', style: _t(12.5, FontWeight.w700, _tealDeep)),
                    ])),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          // Fills from the start side (right in Arabic); empty at 0, no stub.
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: SizedBox(
              height: 6,
              child: Stack(children: [
                Container(color: context.isDark ? context.col.border : const Color(0xFFEDF0F0)),
                FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: frac,
                  child: Container(color: AppColors.primary),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 18),
            child: Row(children: [
              Expanded(
                child: Text.rich(
                  next == null
                      ? TextSpan(children: [
                          TextSpan(text: '${month.count}', style: _t(13, FontWeight.w700, context.col.ink0)),
                          TextSpan(text: ' ${_newCustomersNoun(month.count)} هذا الشهر'),
                        ])
                      // The noun agrees with the last number: «45 من 100 عميل جديد», «12 من 30 عميلاً جديداً».
                      : TextSpan(children: [
                          TextSpan(text: '${month.count}', style: _t(13, FontWeight.w700, context.col.ink0)),
                          const TextSpan(text: ' من '),
                          TextSpan(text: '$next', style: _t(13, FontWeight.w600, context.col.ink2)),
                          TextSpan(text: ' ${_newCustomersNoun(next)} هذا الشهر'),
                        ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _t(13, FontWeight.w500, context.col.ink2),
                ),
              ),
              Text('التفاصيل', style: _t(13, FontWeight.w700, _tealDeep)),
              const Icon(Icons.chevron_left_rounded, size: 18, color: _tealDeep),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Frame 3: the level, what is left, the reset date, all levels, the reward note, «شارك كودك».
Future<void> _showLevelSheet(BuildContext context, BizHub hub) {
  final month = hub.month!;
  final p = hub.programme!;
  final active = hub.member?.active ?? false;
  final now = DateTime.now();
  final reset = DateTime(now.year, now.month + 1, 1);
  const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  final next = month.nextAt;
  final near = next != null && month.left > 0 && month.left <= 5;
  // The next level at the same rate (مؤثر 15% → شريك 15%) recalculates nothing: what it adds is the share of her
  // customers' later orders (same rule as S12, audit 22 Dec).
  final nextLevel = p.levels.where((l) => l.level == month.level + 1).firstOrNull;
  final sameRate = month.nextRate != null && month.nextRate == month.rate;
  final nextRepeat = nextLevel?.repeatRate;
  return showModalBottomSheet(
    context: context,
    useRootNavigator: true, // above the tab bar
    isScrollControlled: true,
    barrierColor: const Color(0xFF08122B).withValues(alpha: 0.45),
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
                width: 36, height: 4, decoration: BoxDecoration(color: ctx.col.borderStrong, borderRadius: BorderRadius.circular(9999))),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 30,
            child: Row(children: [
              Expanded(child: Text('مستواك هذا الشهر', style: _t(17, FontWeight.w700, ctx.col.ink0))),
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: ctx.isDark ? ctx.col.border : const Color(0xFFF2F4F4), shape: BoxShape.circle),
                  child: Icon(Icons.close_rounded, size: 18, color: ctx.col.ink2),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Text(
            next == null || month.nextName == null
                ? 'وصلت إلى أعلى مستوى هذا الشهر'
                : sameRate
                    ? (nextRepeat != null && nextRepeat > 0
                        ? 'تبقّى لك ${_newCustomersNom(month.left)} لتصبح ${_asPredicate(month.nextName!)}، وتربح أيضاً ${pctL(nextRepeat)} '
                            'من الطلبات التالية لعملائك الجدد لمدة ${_daysAr(p.repeatDays)} من أول طلب لكل منهم، ما دمت في هذا المستوى كل شهر'
                        : 'تبقّى لك ${_newCustomersNom(month.left)} لتصبح ${_asPredicate(month.nextName!)}')
                    : near
                        ? 'تبقّى لك ${_newCustomersNom(month.left)} وتُحتسب جميع طلبات هذا الشهر بنسبة ${pctL(month.nextRate ?? 0)}'
                        : 'تبقّى لك ${_newCustomersNom(month.left)} لتصبح ${_asPredicate(month.nextName!)}',
            style: _t(15, FontWeight.w500, ctx.col.ink0, h: 1.45),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Icon(Icons.calendar_today_outlined, size: 16, color: ctx.col.ink3),
            const SizedBox(width: 6),
            Text('يبدأ العدّ من جديد في ${reset.day} ${months[reset.month - 1]}', style: _t(12.5, FontWeight.w500, ctx.col.ink3)),
          ]),
          const SizedBox(height: 22),
          Text('المستويات', style: _t(13, FontWeight.w700, ctx.col.ink2)),
          const SizedBox(height: 8),
          _SheetLevels(p: p, current: month.level),
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.info_outline_rounded, size: 15, color: ctx.col.ink3),
            const SizedBox(width: 6),
            Expanded(child: Text('تختلف المكافأة حسب المنتج، وفق شروط البرنامج.', style: _t(11.5, FontWeight.w500, ctx.col.ink3))),
          ]),
          if (active) ...[
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  showBizShareSheet(context);
                },
                icon: const Icon(Icons.ios_share_rounded, size: 20, color: Colors.white),
                label: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('شارك كودك', style: _t(16, FontWeight.w700, Colors.white)),
                ),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
            ),
          ],
        ]),
      ),
    ),
  );
}

class _SheetLevels extends StatelessWidget {
  final BizProgramme p;
  final int current;
  const _SheetLevels({required this.p, required this.current});


  @override
  Widget build(BuildContext context) {
    return _HubCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < p.levels.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: context.isDark ? context.col.border : const Color(0xFFEEF0F0)),
          Builder(builder: (context) {
            final l = p.levels[i];
            final mine = l.level == current;
            final last = i == p.levels.length - 1;
            final rateColor = mine ? context.col.ink0 : _tealDeep;
            final repeat = l.repeatRate != null && l.repeatRate! > 0;
            return Container(
              color: mine ? (context.isDark ? _tealSoft.withValues(alpha: 0.06) : const Color(0xFFF2FCFD)) : null,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              constraints: BoxConstraints(minHeight: last ? 64 : 60),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [
                        Text(l.name, style: _t(15, FontWeight.w700, context.col.ink0)),
                        if (mine) ...[
                          const SizedBox(width: 6),
                          // Sized to its word: a Container with `alignment` grows to the whole width inside a Wrap.
                          Container(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 3),
                            decoration: BoxDecoration(
                                color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), borderRadius: BorderRadius.circular(9999)),
                            child: Text('مستواك', style: _t(11, FontWeight.w700, _tealDeep, h: 1)),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text(_levelRange(l), style: _t(12.5, FontWeight.w500, context.col.ink3)),
                    ]),
                  ),
                ),
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'حتى ', style: _t(13, FontWeight.w700, rateColor)),
                  TextSpan(text: pctL(l.rate), style: _t(18, FontWeight.w800, rateColor)),
                ])),
              ]),
              // The partner extra on its own full-width line, with its condition (Emad 22 Dec).
              if (repeat)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text.rich(TextSpan(style: _t(11, FontWeight.w500, context.col.ink3, h: 1.4), children: [
                    const TextSpan(text: '+ حتى '),
                    TextSpan(text: pctL(l.repeatRate!), style: _t(11, FontWeight.w700, context.col.ink0)),
                    const TextSpan(text: ' من الطلبات التالية لعملائك، ما دمت في هذا المستوى كل شهر'),
                  ])),
                ),
              ]),
            );
          }),
        ],
      ]),
    );
  }
}

/// Her customers in ONE card, rows divided (board S9 v2).
class _CustomerList extends StatelessWidget {
  final List<BizCustomer> customers;
  const _CustomerList({required this.customers});
  @override
  Widget build(BuildContext context) => _HubCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < customers.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: context.isDark ? context.col.border : const Color(0xFFEEF0F0)),
            _CustomerRow(c: customers[i]),
          ],
        ]),
      );
}

/// «عرض الكل»: page 1 is the hub's list; when the server pages it (`customers_total`, `has_more`) the rest load
/// page by page as she scrolls or taps «عرض المزيد». An older server sends them all at once and nothing more loads.
class _AllCustomersScreen extends ConsumerStatefulWidget {
  const _AllCustomersScreen();
  @override
  ConsumerState<_AllCustomersScreen> createState() => _AllCustomersScreenState();
}

class _AllCustomersScreenState extends ConsumerState<_AllCustomersScreen> {
  final _more = <BizCustomer>[];
  int _page = 1;
  bool? _hasMore; // null = as the hub says
  int? _total;
  bool _loading = false;
  String? _error;

  Future<void> _loadMore() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await BizApi.customersPage(_page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _more.addAll(r.items);
        _hasMore = r.hasMore;
        _total = r.total ?? _total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    final first = hub?.customers ?? const <BizCustomer>[];
    final all = [...first, ..._more];
    final hasMore = _hasMore ?? (hub?.customersHasMore ?? false);
    final total = _total ?? hub?.customersTotal;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
          title: Text(total != null && total > 0 ? 'عملائي (\u2066$total\u2069)' : 'عملائي', style: _t(17, FontWeight.w700, context.col.ink0)),
          centerTitle: true),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (hasMore && !_loading && _error == null && n.metrics.extentAfter < 300) _loadMore();
          return false;
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
          if (all.isNotEmpty) _CustomerList(customers: all),
          if (hasMore || _error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Center(
                child: _loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(_error!, textAlign: TextAlign.center, style: _t(13, FontWeight.w600, AppColors.danger)),
                          ),
                        TextButton(
                          onPressed: _loadMore,
                          child: Text(_error != null ? 'إعادة المحاولة' : 'عرض المزيد', style: _t(14, FontWeight.w700, _tealDeep)),
                        ),
                      ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  final BizCustomer c;
  const _CustomerRow({required this.c});

  Color _statusColor(BuildContext context) => switch (c.status) {
        'registered' => context.isDark ? const Color(0xFFF2B256) : const Color(0xFFC77A0A),
        'void' || 'not_received' || 'returned' => context.col.ink3,
        _ => _tealDeep,
      };

  @override
  Widget build(BuildContext context) {
    final initial = c.name.isNotEmpty ? c.name.characters.first : '·';
    final steps = c.step;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.12 : 1), shape: BoxShape.circle),
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(initial, style: _t(16, FontWeight.w700, _tealDeep, h: 1)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 21),
                child: Row(children: [
                  Flexible(
                    child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w700, context.col.ink0)),
                  ),
                  const SizedBox(width: 6),
                  Container(width: 3, height: 3, decoration: BoxDecoration(color: context.col.border, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(c.chip, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, FontWeight.w700, _statusColor(context))),
                  ),
                ]),
              ),
              if (steps > 0) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: 150,
                  child: Row(children: [
                    for (var i = 1; i <= 5; i++) ...[
                      if (i > 1) const SizedBox(width: 3),
                      Expanded(
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: i <= steps ? AppColors.primary : context.col.border,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ),
              ],
              if (c.repeatNote != null) ...[
                const SizedBox(height: 4),
                Text(c.repeatNote!, style: _t(11.5, FontWeight.w600, _tealDeep)),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          // Capped: a long note («… (بحد أقصى 100 د.ل)») wraps here instead of cutting her name to «سـ..» (22 Dec).
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 74, maxWidth: 132),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              if (c.amount > 0) ...[
                Text.rich(TextSpan(children: [
                  TextSpan(text: '\u2066${c.amount}\u2069', style: _t(16, FontWeight.w700, context.col.ink0)),
                  TextSpan(text: context.isAr ? ' د.ل' : ' LYD', style: _t(12, FontWeight.w500, context.col.ink2)),
                ])),
                if (c.note != null) ...[
                  const SizedBox(height: 3),
                  Text(_isoPct(c.note!), textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: _t(11.5, FontWeight.w500, context.col.ink3, h: 1.35)),
                ],
              ] else if (c.canRemind && c.linkId != null)
                _RemindButton(linkId: c.linkId!)
              else if (c.potential != null)
                Text(_isoPct(c.potential!), style: _t(13, FontWeight.w500, context.col.ink3)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RemindButton extends ConsumerStatefulWidget {
  final int linkId;
  const _RemindButton({required this.linkId});
  @override
  ConsumerState<_RemindButton> createState() => _RemindButtonState();
}

class _RemindButtonState extends ConsumerState<_RemindButton> {
  bool _busy = false, _sent = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    try {
      final text = await BizApi.remindText(widget.linkId);
      // The server counts the reminder (one per 3 days): the button turns into «تم التذكير» here, and the hub is
      // read again so its own copy of this row agrees (audit 22 Dec: it stayed «إرسال تذكير»).
      if (mounted) setState(() => _sent = true);
      ref.invalidate(bizHubProvider);
      // We never hold her phone: WhatsApp opens with the message ready, she picks the chat.
      final wa = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
      if (!await launchUrl(wa)) {
        await SharePlus.instance.share(ShareParams(text: text));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _busy
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
      : _sent
          ? Text('تم التذكير', style: _t(13, FontWeight.w600, context.col.ink3))
          : GestureDetector(onTap: _go, child: Text('إرسال تذكير', style: _t(13, FontWeight.w700, _tealDeep)));
}

Future<void> _showSettings(BuildContext context, WidgetRef ref, BizMember m) async {
  var show = m.showName;
  await showModalBottomSheet(
    context: context,
    useRootNavigator: true, // above the tab bar
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('الإعدادات', style: _t(18, FontWeight.w800, ctx.col.ink0)),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: AppColors.primary,
              value: show,
              title: Text('إظهار اسمي الأول في العرض', style: _t(14, FontWeight.w700, ctx.col.ink0)),
              subtitle: Text(
                  show ? 'يرى عميلك: «عرض من ${ref.read(authProvider).user?.name.split(' ').first ?? ''}»' : 'يرى عميلك: «عرض خاص»',
                  style: _t(12, FontWeight.w500, ctx.col.ink3)),
              onChanged: (v) async {
                setS(() => show = v);
                try {
                  await BizApi.setShowName(v);
                  ref.invalidate(bizHubProvider);
                } catch (_) {
                  setS(() => show = !v);
                }
              },
            ),
            if (m.canChangeCode) ...[
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('تغيير كودك التسويقي', style: _t(14, FontWeight.w700, ctx.col.ink0)),
                subtitle: Text('يمكنك تغييره مرة واحدة فقط', style: _t(12, FontWeight.w500, ctx.col.ink3)),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () {
                  Navigator.pop(ctx);
                  safePush(context, '/business/join?change=1');
                },
              ),
            ],
          ]),
        ),
      ),
    ),
  );
}

/// «صور جاهزة للنشر» (board share round 3, Emad 29 Dec 2026: «all channel options, nothing default»): the picture's six
/// equal choices, each app once, nothing preselected.
class _PictureChannels extends StatelessWidget {
  final bool busy;
  final ValueChanged<String> onPick; // whatsapp | instagram | facebook | tiktok | other | save
  const _PictureChannels({required this.busy, required this.onPick});

  Widget _one(String key, String label, Widget icon) => Expanded(
        child: GestureDetector(
          onTap: busy ? null : () => onPick(key),
          behavior: HitTestBehavior.opaque,
          child: Opacity(
            opacity: busy ? 0.5 : 1,
            child: Column(children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: icon,
              ),
              const SizedBox(height: 7),
              Text(label, maxLines: 1, style: _t(13.5, FontWeight.w600, Colors.white)),
            ]),
          ),
        ),
      );

  static Widget _logo(String name, Color c) => Image.asset('assets/images/share_$name.png', width: 28, height: 28, color: c);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('شارك الصورة في', style: _t(14.5, FontWeight.w600, const Color(0xCCFFFFFF))),
          const SizedBox(height: 12),
          Row(children: [
            _one('whatsapp', 'واتساب', _logo('whatsapp', const Color(0xFF25A35A))),
            _one('instagram', 'ستوري إنستغرام', _logo('instagram', const Color(0xFFD1309A))),
            _one('facebook', 'فيسبوك', _logo('facebook', const Color(0xFF1877F2))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            _one('tiktok', 'تيك توك', _logo('tiktok', const Color(0xFF111111))),
            _one('other', 'تطبيق آخر', const Icon(Icons.ios_share_rounded, size: 26, color: Color(0xFF1B1F24))),
            _one('save', 'حفظ في الصور', const Icon(Icons.download_rounded, size: 28, color: Color(0xFF1B1F24))),
          ]),
        ]),
      );
}

/// Sends the picture [file] where she picked (board share round 3). The text is copied first: apps that drop it
/// (Instagram, Facebook, TikTok) get it pasted. [post] = Facebook's 4:5 post picture, fetched when she picks «منشور»
/// (null = the 9:16 picture is posted).
Future<void> _sendPicture(BuildContext context, String ch, String file, String caption,
    {int? productId, Future<String?> Function()? post}) async {
  XFile x(String f) => XFile(f, mimeType: _kitMime(f));
  Future<void> menu(String f) =>
      SharePlus.instance.share(ShareParams(files: [x(f)], text: caption, sharePositionOrigin: _kitOrigin(context)));
  await Clipboard.setData(ClipboardData(text: caption));
  if (!context.mounted) return;
  switch (ch) {
    case 'whatsapp':
      BizApi.shared('whatsapp', productId: productId);
      if (await DirectShare.send('whatsapp', [file], caption)) return;
      // iPhone: WhatsApp keeps the picture but drops the text, which is on the clipboard.
      if (Platform.isIOS && context.mounted) _kitToast(context, 'النص منسوخ، الصقه في واتساب');
      await menu(file);
    case 'instagram':
      BizApi.shared('instagram', productId: productId);
      if (await DirectShare.story('instagram', file, text: caption)) return;
      if (!context.mounted) return;
      // No story editor reachable: the picture goes to Photos and the steps show.
      if (await _kitToPhotos([file])) {
        if (context.mounted) await showDialog(context: context, builder: (_) => const _AppStep(app: 'instagram', count: 1));
      } else {
        await menu(file);
      }
    case 'facebook':
      final kind = await showModalBottomSheet<String>(
          context: context,
          useRootNavigator: true,
          backgroundColor: context.col.surface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => const _FacebookKind());
      if (kind == null || !context.mounted) return;
      if (kind == 'story') {
        BizApi.shared('facebook', productId: productId);
        if (await DirectShare.story('facebook', file, text: caption)) return;
        if (context.mounted) await menu(file);
        return;
      }
      BizApi.shared('facebook_post', productId: productId);
      final f = (post == null ? null : await post()) ?? file;
      if (!context.mounted) return;
      _kitToast(context, 'تم نسخ النص، الصقه في المنشور');
      if (await DirectShare.facebookPost([f]) || await DirectShare.send('facebook', [f], caption)) return;
      if (context.mounted) await menu(f);
    case 'tiktok':
      BizApi.shared('tiktok', productId: productId);
      if (await _kitToPhotos([file])) {
        if (context.mounted) {
          await showDialog(context: context, builder: (_) => const _AppStep(app: 'tiktok', count: 1, savedTitle: true));
        }
      } else if (context.mounted) {
        _kitToast(context, 'اسمح لباهي بحفظ الصور من إعدادات الهاتف، أو استخدم «تطبيق آخر» بدلاً من ذلك');
      }
    case 'save':
      BizApi.shared('save', productId: productId);
      final ok = await _kitToPhotos([file]);
      if (context.mounted) _kitToast(context, ok ? 'تم حفظ الصورة في صورك' : 'اسمح لباهي بحفظ الصور من إعدادات الهاتف');
    default: // other: the phone's share menu, WITH the picture
      BizApi.shared('share', productId: productId);
      await menu(file);
  }
}

/// Board share 2B: Facebook takes a story (the 9:16 picture) or a post (the 4:5 picture with the text and link).
class _FacebookKind extends StatelessWidget {
  const _FacebookKind();
  @override
  Widget build(BuildContext context) {
    Widget row(String key, IconData icon, String title, String sub) => InkWell(
          onTap: () => Navigator.pop(context, key),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border))),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: const Color(0xFFE7F0FE).withValues(alpha: context.isDark ? 0.15 : 1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: const Color(0xFF1877F2), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: _t(16, FontWeight.w800, context.col.ink0)),
                  Text(sub, style: _t(13, FontWeight.w500, context.col.ink2)),
                ]),
              ),
              Icon(Icons.chevron_left_rounded, color: context.col.ink3),
            ]),
          ),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
          const SizedBox(height: 14),
          Text('انشر على فيسبوك', style: _t(20, FontWeight.w900, context.col.ink0)),
          const SizedBox(height: 6),
          row('story', Icons.smartphone_rounded, 'قصة', 'الصورة الطولية 9:16'),
          row('post', Icons.image_outlined, 'منشور', 'الصورة 4:5 مع النص والرابط'),
          const SizedBox(height: 14),
          SizedBox(
            height: 50,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                  backgroundColor: context.col.surfaceSoft, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text('إلغاء', style: _t(15.5, FontWeight.w700, context.col.ink0)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  const _PrimaryButton({required this.label, this.onTap, this.busy = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: busy ? null : onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(label, style: _t(17, FontWeight.w800, Colors.white)),
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S4 · Choose your code  →  S5 · Code ready
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class BusinessJoinScreen extends ConsumerStatefulWidget {
  /// true = a member changing her code (once), not joining.
  final bool change;
  const BusinessJoinScreen({super.key, this.change = false});
  @override
  ConsumerState<BusinessJoinScreen> createState() => _BusinessJoinScreenState();
}

class _BusinessJoinScreenState extends ConsumerState<BusinessJoinScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool? _ok;
  String? _msg;
  bool _checking = false, _busy = false, _filled = false;

  /// A letter the field cannot take (Arabic, a space, a symbol) was just typed and dropped: say why.
  bool _dropped = false;
  String? _done; // the code, once created (S5)

  /// Her code today, when changing it: the same code again would use up the one change for nothing (audit 22 Dec).
  String? get _current => widget.change ? ref.read(bizHubProvider).valueOrNull?.member?.code.toUpperCase() : null;
  static const _sameCode = 'هذا كودك الحالي، اكتب كوداً مختلفاً';

  /// The short terms; the cap per new customer comes from the programme (audit 16 Dec: it was shown nowhere).
  static List<String> _termsFor(BizProgramme? p) => [
        _terms[0],
        'بحد أقصى ${pct(p?.firstCap ?? 100)} د.ل عن أول طلب لكل عميل جديد',
        ..._terms.skip(1),
      ];

  static const _terms = [
    'تُحتسب المكافأة للعملاء الجدد على باهي فقط',
    'تُصرف المكافأة بعد التوصيل وانتهاء مدة الإرجاع',
    'لا تُحتسب طلباتك الشخصية',
    'يُربط كل عميل بأول كود يستخدمه فقط',
    'يحق لباهي إيقاف أي كود يُساء استخدامه',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final code = v.trim().toUpperCase();
    setState(() {
      _ok = null;
      _msg = null;
    });
    if (code.length < 4) return;
    if (code == _current) {
      setState(() {
        _ok = false;
        _msg = _sameCode;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _check(code));
  }

  Future<void> _check(String code) async {
    setState(() => _checking = true);
    try {
      final r = await BizApi.checkCode(code);
      if (!mounted || _ctrl.text.trim().toUpperCase() != code) return;
      setState(() {
        _ok = r.ok;
        _msg = r.message;
      });
    } catch (e) {
      // Shown (it was set but never displayed), and the button stays off until a check succeeds.
      if (mounted && _ctrl.text.trim().toUpperCase() == code) {
        setState(() {
          _ok = false;
          _msg = bizError(e, true);
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _submit() async {
    final code = _ctrl.text.trim().toUpperCase();
    if (code == _current) {
      setState(() {
        _ok = false;
        _msg = _sameCode;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final got = widget.change ? await BizApi.changeCode(code) : await BizApi.join(code);
      ref.invalidate(bizHubProvider);
      if (!mounted) return;
      if (widget.change) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('كودك الجديد: $got')));
        context.pop();
      } else {
        setState(() => _done = got);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _msg = bizError(e, true);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The code's font size: 30 on most phones, smaller on a 320 pt phone or with large text, so 12 characters and
  /// «متاح ✓» fit without the start of the code scrolling out of view (audit 22 Dec).
  static double _codeSize(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Screen − list padding (40) − field padding (32) − «متاح ✓» (~84), for 12 characters at ~0.76 em with spacing.
    final room = MediaQuery.sizeOf(context).width - 40 - 32 - 84;
    return (room / (12 * 0.76) / scale).clamp(14.0, 30.0);
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    if (!_filled && hub?.suggestedCode != null && !widget.change) {
      _filled = true;
      final suggested = hub!.suggestedCode!;
      // Not during build: setting the text notifies the field, which then rebuilds mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _ctrl.text.isNotEmpty) return;
        _ctrl.text = suggested;
        _check(suggested);
      });
    }
    if (_done != null) return _ReadyView(code: _done!);
    final valid = _ok == true && !_checking;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(widget.change ? 'غيّر كودك' : 'اختر كودك', style: _t(17, FontWeight.w800, context.col.ink0)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 22, 20, 24), children: [
        Text('كودك التسويقي', style: _t(24, FontWeight.w800, context.col.ink0)),
        const SizedBox(height: 4),
        Text('يُدخله عملاؤك عند الطلب أو يصلهم عبر رابطك. يمكنك تغييره مرة واحدة فقط.',
            style: _t(14, FontWeight.w500, context.col.ink3, h: 1.55)),
        if (widget.change) ...[
          const SizedBox(height: 12),
          // What happens to what she already shared (the server keeps her old code pointing to her).
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: _tealSoft.withValues(alpha: context.isDark ? 0.10 : 0.6), borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: _tealDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Text('بعد الحفظ لا يمكنك تغيير الكود مرة أخرى. روابطك ومنشوراتك السابقة تبقى تعمل، ويُحتسب لك من يطلب بها.',
                    style: _t(13, FontWeight.w600, context.col.ink0, h: 1.5)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 18),
        // The whole field is left-to-right: the code on the left, «متاح ✓» on the right (board S4).
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: _ctrl,
            onChanged: _onChanged,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword, // Latin letters and digits, no autocorrect bar
            maxLength: 12,
            inputFormatters: [
              // Arabic letters (and spaces, symbols) are dropped by the next filter: remember it to say why.
              TextInputFormatter.withFunction((o, n) {
                final dropped = RegExp(r'[^A-Za-z0-9]').hasMatch(n.text);
                if (dropped != _dropped) setState(() => _dropped = dropped);
                return n;
              }),
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
              TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toUpperCase())),
            ],
            style: _t(_codeSize(context), FontWeight.w900, context.col.ink0).copyWith(letterSpacing: _codeSize(context) / 7.5),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'MYCODE25',
              hintStyle: _t(_codeSize(context), FontWeight.w800, context.col.ink4).copyWith(letterSpacing: _codeSize(context) / 7.5),
              contentPadding: const EdgeInsets.fromLTRB(20, 20, 12, 20),
              filled: valid,
              fillColor: _tealSoft.withValues(alpha: context.isDark ? 0.10 : 0.5),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: _ok == false ? AppColors.danger : (valid ? AppColors.primary : context.col.border), width: valid ? 2 : 1.3)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: _ok == false ? AppColors.danger : AppColors.primary, width: 2)),
              suffixIcon: _checking
                  ? const Padding(
                      padding: EdgeInsets.all(16), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                  : _ok == true
                      ? Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('متاح', style: _t(15, FontWeight.w800, AppColors.success)),
                            const SizedBox(width: 8),
                            const Icon(Icons.check_rounded, color: AppColors.success, size: 24),
                          ]),
                        )
                      : null,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _ok == false && _msg != null
              ? _msg!
              : _dropped
                  ? 'اكتب الكود بأحرف إنجليزية وأرقام'
                  : 'من 4 إلى 12 حرفاً إنجليزياً أو رقماً، وفيه حرف واحد على الأقل. لا تُقبل أسماء العلامات التجارية والكلمات المحجوزة.',
          style: _t(13, FontWeight.w500, _ok == false || _dropped ? AppColors.danger : context.col.ink3, h: 1.45),
        ),
        if (!widget.change) ...[
          const SizedBox(height: 34),
          Text('باختصار', style: _t(18, FontWeight.w800, context.col.ink0)),
          const SizedBox(height: 12),
          for (var i = 0; i < _termsFor(hub?.programme).length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), shape: BoxShape.circle),
                  child: Text('${i + 1}', style: _t(12, FontWeight.w800, AppColors.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(_termsFor(hub?.programme)[i], style: _t(15, FontWeight.w500, context.col.ink0, h: 1.45))),
              ]),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: () =>
                  launchUrl(Uri.parse(hub?.programme?.termsUrl ?? 'https://baahy.com/business/terms'), mode: LaunchMode.inAppBrowserView),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('اطّلع على الشروط والأحكام كاملة', style: _t(14.5, FontWeight.w800, AppColors.primary)),
              ),
            ),
          ),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: _PrimaryButton(
            label: widget.change ? 'حفظ الكود الجديد' : 'أوافق، أنشئ كودي',
            busy: _busy,
            onTap: valid ? _submit : null,
          ),
        ),
      ),
    );
  }
}

class _ReadyView extends StatelessWidget {
  final String code;
  const _ReadyView({required this.code});
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _navy2,
          body: Stack(children: [
            // Board S5: navy with a soft teal glow behind the code, and confetti.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.45),
                    radius: 0.95,
                    colors: [Color(0xFF155E78), Color(0xFF12284E), Color(0xFF101D45)],
                    stops: [0, 0.55, 1],
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: BizConfetti()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
                child: Column(children: [
                  const Spacer(flex: 3),
                  Text('كودك جاهز', style: _t(28, FontWeight.w800, Colors.white)),
                  const SizedBox(height: 26),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.fromLTRB(16, 26, 16, 18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12))],
                    ),
                    child: Column(children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child:
                            Text(code, textDirection: TextDirection.ltr, style: _t(42, FontWeight.w900, _navy2).copyWith(letterSpacing: 4)),
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم نسخ كودك $code')));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.copy_rounded, size: 18, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Text('نسخ الكود', style: _t(15, FontWeight.w800, AppColors.primary)),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 26),
                  Text('شاركه الآن، وستبدأ بالربح فور استلام أول عميل لطلبه',
                      textAlign: TextAlign.center, style: _t(16, FontWeight.w500, Colors.white.withValues(alpha: 0.88), h: 1.55)),
                  const Spacer(flex: 5),
                  _PrimaryButton(label: 'شاركه الآن', onTap: () => showBizShareSheet(context)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      // The hub is under this screen (it opened «ابدأ الآن»): go back to it, now the member view, rather
                      // than stacking a second hub on it (audit 22 Dec). Opened on its own: go to the hub.
                      // (_submit already invalidated bizHubProvider, so the hub below re-reads as a member.)
                      onPressed: () => context.canPop() ? context.pop() : context.go('/business'),
                      style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      child: Text('الذهاب إلى بزنس مع باهي', style: _t(17, FontWeight.w800, Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      );
}

/// Confetti from the boards (S5, S11, S12): fixed pieces that drift into place once.
class BizConfetti extends StatefulWidget {
  final int seed;
  const BizConfetti({super.key, this.seed = 7});
  @override
  State<BizConfetti> createState() => _BizConfettiState();
}

class _BizConfettiState extends State<BizConfetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _ConfettiPainter(Curves.easeOutCubic.transform(_c.value), widget.seed)),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final int seed;
  _ConfettiPainter(this.t, this.seed);
  static const _colors = [
    Color(0xFF1FD7E2),
    Color(0xFF6FD6DE),
    Color(0xFF5FCBD6),
    Color(0xFFE5B93A),
    Color(0xFFE58AAE),
    Color(0xFFE6EAEF),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(seed);
    final paint = Paint();
    for (var i = 0; i < 22; i++) {
      // Mostly the top half and the sides, never over the middle of the card.
      final x = r.nextDouble() * size.width;
      var y = r.nextDouble() * size.height * 0.5;
      if (x > size.width * 0.15 && x < size.width * 0.85 && y > size.height * 0.30) y -= size.height * 0.18;
      final w = 7.0 + r.nextDouble() * 9, h = 9.0 + r.nextDouble() * 12;
      final angle = r.nextDouble() * pi;
      paint.color = _colors[r.nextInt(_colors.length)].withValues(alpha: 0.9 * t);
      canvas.save();
      canvas.translate(x, y - (1 - t) * 60);
      canvas.rotate(angle + (1 - t) * 1.2);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(2.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S6 · Share sheet
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

/// One product (from the product page, a pick or a delivered order) or, with no product, her general card.
Future<void> showBizShareSheet(BuildContext context,
    {int? productId, String? productName, String? image, int? price, int? oldPrice, String? url}) {
  return showModalBottomSheet(
    context: context,
    useRootNavigator: true, // above the tab bar
    isScrollControlled: true,
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _ShareSheet(
      item: productId == null
          ? null
          : _ShareItem(id: productId, name: productName ?? '', image: image, price: price, oldPrice: oldPrice, url: url),
    ),
  );
}

class _ShareItem {
  final int id;
  final String name;
  final String? image, url;
  final int? price, oldPrice;
  const _ShareItem({required this.id, required this.name, this.image, this.price, this.oldPrice, this.url});
}

class _ShareSheet extends ConsumerWidget {
  final _ShareItem? item;
  const _ShareSheet({this.item});

  String _link(BizMember m, _ShareItem? it) {
    if (it == null) return m.shareUrl;
    if (it.url != null && it.url!.isNotEmpty) return it.url!;
    return '${m.shareUrl}${m.shareUrl.contains('?') ? '&' : '?'}p=${it.id}';
  }

  String _message(BizHub hub, _ShareItem? it) {
    final m = hub.member!;
    final p = hub.programme;
    final d = pct(p?.discount ?? 10);
    final head = it == null ? 'تسوّق من باهي' : it.name;
    // «\u200E» keeps «10%» in that order once pasted into WhatsApp (plain text), as the kit caption does.
    return '$head\nخصم \u200E$d%* على طلبك الأول بكود ${m.code} (*تطبق الشروط)\n${_link(m, it)}';
  }

  Future<void> _go(BuildContext context, BizHub hub, String format, _ShareItem? it) async {
    final m = hub.member!;
    if (format != 'pictures') BizApi.shared(format, productId: it?.id);
    switch (format) {
      case 'message':
        final text = _message(hub, it);
        final wa = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
        if (!await launchUrl(wa)) await SharePlus.instance.share(ShareParams(text: text));
      case 'qr':
        if (!context.mounted) return;
        await showDialog(
            context: context, builder: (_) => _QrDialog(code: m.code, link: _link(m, it), cap: hub.programme?.discountCap ?? 39));
      default: // status / story: the 9:16 card
        if (!context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => BizCardScreen(
            target: format == 'story' ? 'instagram' : 'whatsapp',
            code: m.code,
            link: _link(m, it),
            discount: hub.programme?.discount ?? 10,
            discountCap: hub.programme?.discountCap,
            productName: it?.name,
            image: it?.image,
            productId: it?.id,
            price: it?.price,
            oldPrice: it?.oldPrice,
            caption: _message(hub, it),
          ),
        ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(bizHubProvider).valueOrNull;
    final m = hub?.member;
    if (hub == null || m == null) {
      return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: AppColors.primary)));
    }
    // A paused code cannot be shared, wherever the sheet was opened from (audit 22 Dec).
    if (!m.active) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('كودك موقوف حالياً', style: _t(19, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 6),
            Text('لا يمكن مشاركة الكود أثناء الإيقاف. للاستفسار تواصل مع فريق باهي.',
                style: _t(14, FontWeight.w500, context.col.ink2, h: 1.5)),
            if (m.pausedReason != null) ...[
              const SizedBox(height: 6),
              Text('السبب: ${m.pausedReason}', style: _t(13.5, FontWeight.w500, context.col.ink2, h: 1.5)),
            ],
            const SizedBox(height: 16),
            _PrimaryButton(label: 'حسناً', onTap: () => Navigator.of(context).pop()),
          ]),
        ),
      );
    }
    final picks = ref.watch(bizPicksProvider).valueOrNull ?? const [];
    final p = hub.programme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82, // v2 is taller: from a product too, so the ready posts show without scrolling
      minChildSize: 0.4,
      maxChildSize: 0.94,
      builder: (ctx, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(18, 10, 18, 24), children: [
        Center(
            child: Container(
                width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
        const SizedBox(height: 16),
        // Board «بطريقتك» v2 (Emad 24 Dec: «شارك واكسب»; share your code your own way first, ready posts optional).
        Text('شارك واكسب', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(24, FontWeight.w900, context.col.ink0)),
        const SizedBox(height: 4),
        // Her own rate this month, not the programme's top one (Emad, 2026-12-16 review note 2).
        Text(
            'خصم ${pctS(p?.discount ?? 10)} لعميلك، وعمولة ${pctS(hub.month?.rate ?? (p != null && p.levels.isNotEmpty ? p.levels.first.rate : 10))} لك',
            style: _t(14.5, FontWeight.w500, context.col.ink2)),
        if (item != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            if (item!.image != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                    imageUrl: Product.resolveImageUrl(item!.image) ?? '',
                    width: 48,
                    height: 48,
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => const SizedBox(width: 48, height: 48)),
              ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(item!.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(13.5, FontWeight.w700, context.col.ink0))),
          ]),
        ],
        const SizedBox(height: 16),
        _CodeCard(code: m.code, onCopied: () => BizApi.shared('code', productId: item?.id)),
        const SizedBox(height: 22),
        // Board share round 3 (Emad 29 Dec 2026): no app buttons on the sheet; her link first, then the pictures.
        Text('شارك الرابط', style: _t(18, FontWeight.w800, context.col.ink0)),
        const SizedBox(height: 2),
        Text(item != null ? 'الرابط يحمل كودك، فيفتح المنتج بخصم عميلك' : 'الرابط يحمل كودك، فيفتح باهي بخصم عميلك',
            style: _t(14, FontWeight.w500, context.col.ink2)),
        const SizedBox(height: 12),
        Row(children: [
          _WayButton(
              icon: Icons.ios_share_rounded,
              label: 'مشاركة…',
              solid: true,
              onTap: () {
                BizApi.shared('share', productId: item?.id);
                SharePlus.instance.share(ShareParams(text: _message(hub, item)));
              }),
          const SizedBox(width: 10),
          // From a product: that product's link (with her code); otherwise her general link.
          _WayButton(
              icon: Icons.link_rounded,
              label: 'نسخ الرابط',
              onTap: () {
                BizApi.shared('link', productId: item?.id);
                Clipboard.setData(ClipboardData(text: _link(m, item)));
                _kitToast(context, 'تم نسخ الرابط');
              }),
        ]),
        const SizedBox(height: 22),
        Text('أو انشر صورة', style: _t(18, FontWeight.w800, context.col.ink0)),
        const SizedBox(height: 12),
        _PicturesEntry(item: item, code: m.code, link: _link(m, item), onTap: () => _go(context, hub, 'pictures', item)),
        if (picks.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('منتجات مقترحة للمشاركة اليوم', style: _t(18, FontWeight.w800, context.col.ink0)),
          const SizedBox(height: 12),
          // Board S6: four tiles across, the rest scroll.
          SizedBox(
            // Square image + price + reward + share lines; was a fixed 156 that overflowed on wide phones / large text,
            // then 64 for the lines, 3 px short on iPhone 17 Pro so «شارك» was cut off (22 Dec).
            height: (MediaQuery.sizeOf(context).width - 36 - 24) / 4 + 74 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: picks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final k = picks[i];
                final it = _ShareItem(id: k.id, name: k.name, image: k.image, price: k.price, oldPrice: k.oldPrice, url: k.shareUrl);
                final w = (MediaQuery.sizeOf(context).width - 36 - 24) / 4;
                return SizedBox(
                  width: w,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: () => safePush(context, '/product/${k.id}'),
                      child: Container(
                        width: w,
                        height: w,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: AppColors.cardImageBg, borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.all(6),
                        child: CachedNetworkImage(
                            imageUrl: Product.resolveImageUrl(k.image) ?? '',
                            fit: BoxFit.contain,
                            memCacheWidth: 300,
                            errorWidget: (_, __, ___) => const SizedBox.shrink()),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(_lyd(context, k.price), style: _t(14, FontWeight.w900, context.col.ink0)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('مكافأتك: ${k.rewardVaries ? 'حتى ' : ''}${_lyd(context, k.reward)}',
                          maxLines: 1, style: _t(12, FontWeight.w800, AppColors.success)),
                    ),
                    const SizedBox(height: 2),
                    GestureDetector(
                      // Swap this sheet for the product's own, never a sheet on top of a sheet.
                      onTap: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        showBizShareSheet(nav.context,
                            productId: it.id, productName: it.name, image: it.image, price: it.price, oldPrice: it.oldPrice, url: it.url);
                      },
                      child: Row(children: [
                        const Icon(Icons.ios_share_rounded, size: 14, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Text('شارك', style: _t(13, FontWeight.w800, AppColors.primary)),
                      ]),
                    ),
                  ]),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(child: Text(_footnote(context, p), style: _t(11.5, FontWeight.w400, context.col.ink3))),
      ]),
    );
  }
}

/// Board share round 3: the sheet's one way into the pictures («صور جاهزة للنشر»).
class _PicturesEntry extends ConsumerWidget {
  final _ShareItem? item;
  final String code, link;
  final VoidCallback onTap;
  const _PicturesEntry({required this.item, required this.code, required this.link, required this.onTap});

  Widget _thumb(BuildContext context, Widget child) => Container(
        width: 36,
        height: 64,
        margin: const EdgeInsetsDirectional.only(end: 5),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: AppColors.cardImageBg, borderRadius: BorderRadius.circular(6), border: Border.all(color: context.col.border)),
        child: IgnorePointer(child: child),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Widget> thumbs;
    if (item != null) {
      // From a product: its picture is that product's story.
      thumbs = [
        _thumb(
            context,
            CachedNetworkImage(
                imageUrl: Product.resolveImageUrl(item!.image) ?? '',
                fit: BoxFit.contain,
                memCacheWidth: 150,
                errorWidget: (_, __, ___) => const SizedBox.shrink())),
      ];
    } else {
      // The three designs of the general card, drawn small (as the picture screen's own picker).
      final d = ref.watch(kitDataProvider((kind: 'app', ref: null))).valueOrNull;
      final cfg = ref.watch(appConfigProvider);
      final a = d == null ? null : AdvData.of(d, cfg, code: code, link: link.isEmpty ? null : link);
      thumbs = [
        for (final st in AdvStyle.values.reversed)
          _thumb(context, a == null ? const SizedBox.shrink() : FittedBox(fit: BoxFit.cover, child: SizedBox(width: 108, height: 192, child: BizAdvert(style: st, story: true, data: a)))),
      ];
    }
    return Material(
      color: context.col.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: context.col.border, width: 1.2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            ...thumbs,
            const SizedBox(width: 7),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('صور جاهزة للنشر', style: _t(16, FontWeight.w800, context.col.ink0)),
                const SizedBox(height: 3),
                Text('بكودك وكود QR، لواتساب وإنستغرام وفيسبوك وتيك توك', style: _t(13, FontWeight.w500, context.col.ink2, h: 1.45)),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: context.col.ink3),
          ]),
        ),
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  final String code;
  final VoidCallback onCopied;
  const _CodeCard({required this.code, required this.onCopied});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Clipboard.setData(ClipboardData(text: code));
          onCopied();
          _kitToast(context, 'تم نسخ كودك $code');
        },
        child: CustomPaint(
          // Drawn over the filled card: as a background painter the fill covered the inner half of the dashes.
          foregroundPainter: const _DashedBorder(color: AppColors.primary, radius: 14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.12 : 1), borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('كودك', style: _t(12.5, FontWeight.w600, context.col.ink2)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(code, textDirection: TextDirection.ltr, maxLines: 1, style: _t(30, FontWeight.w800, context.col.ink0)),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('اضغط للنسخ', style: _t(14, FontWeight.w800, _tealDeep)),
                  const SizedBox(width: 5),
                  const Icon(Icons.copy_rounded, size: 17, color: _tealDeep),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _DashedBorder extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedBorder({required this.color, required this.radius});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, (d + 5).clamp(0, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color || old.radius != radius;
}

/// One of the three «بطريقتك» buttons: equal widths; the share one solid tiffany.
class _WayButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool solid;
  final VoidCallback onTap;
  const _WayButton({required this.icon, required this.label, required this.onTap, this.solid = false});
  @override
  Widget build(BuildContext context) {
    final fg = solid ? Colors.white : context.col.ink0;
    return Expanded(
      child: Material(
        color: solid ? AppColors.primary : context.col.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: solid ? BorderSide.none : BorderSide(color: context.col.border, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 21, color: fg),
              const SizedBox(width: 8),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: _t(15.5, FontWeight.w800, fg)))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _QrDialog extends StatelessWidget {
  final String code, link;
  final num cap;
  const _QrDialog({required this.code, required this.link, required this.cap});
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            QrImageView(data: link, size: 230, backgroundColor: Colors.white),
            const SizedBox(height: 14),
            Text('خصم ${pctS(bizDiscountPct)} على طلبك الأول', style: _t(16, FontWeight.w800, _navy2)),
            Text('*تطبق الشروط', style: _t(12.5, FontWeight.w500, const Color(0xFF5B6270))),
            const SizedBox(height: 4),
            // Shrinks to fit: a 12-character code at large text is wider than the dialog (22 Dec).
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(code, textDirection: TextDirection.ltr, style: _t(26, FontWeight.w900, AppColors.primary).copyWith(letterSpacing: 2))),
            const SizedBox(height: 10),
            TextButton(onPressed: () => Navigator.pop(context), child: Text('إغلاق', style: _t(14, FontWeight.w700, _navy2))),
          ]),
        ),
      );
}

// ── The 9:16 card (status / story) ─────────────────────────────────────────────────────────────────────────────

class BizCardScreen extends StatefulWidget {
  final String code, link, caption;

  /// Where «مشاركة» sends the card: 'instagram' = Instagram story editor, 'whatsapp' = WhatsApp (status on top),
  /// null = the phone's share window. A phone that cannot go direct falls back to the share window.
  final String? target;
  final num discount;
  final num? discountCap;
  final String? productName, image, title, subtitle;
  final int? price, oldPrice;

  /// The product shared, so baahy.com can draw its story (24 Dec 2026); without it the card is drawn here.
  final int? productId;

  /// The old cream general card even without a product (the advert's fallback when its data cannot load).
  final bool legacy;
  const BizCardScreen(
      {super.key,
      required this.code,
      required this.link,
      required this.caption,
      this.target,
      this.discount = 10,
      this.discountCap,
      this.productName,
      this.image,
      this.price,
      this.oldPrice,
      this.title,
      this.subtitle,
      this.productId,
      this.legacy = false});

  /// No product and no title of its own: the general card, which is the «download Baahy» advert.
  bool get general => !legacy && productName == null && image == null && title == null;
  @override
  State<BizCardScreen> createState() => _BizCardScreenState();
}

class _BizCardScreenState extends State<BizCardScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  /// The story baahy.com drew for this product (shown and shared as is); null = the card drawn here.
  String? _serverFile;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    final id = widget.productId;
    if (id != null && !widget.general) {
      _asking = true;
      () async {
        final dir = await getTemporaryDirectory();
        final files = await kitServerPictures((kind: 'product', ref: '$id'),
            fmt: 'story', grid: 4, style: 'white', price: widget.price != null, name: false, dir: dir.path);
        if (!mounted) return;
        setState(() {
          _serverFile = files?.first;
          _asking = false;
        });
      }();
    }
  }

  /// The picture as a file: baahy.com's story when it drew one, else the card drawn here at 1080 px.
  Future<File> _file() async {
    if (_serverFile != null) return File(_serverFile!);
    final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/baahy-${widget.code}-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(data!.buffer.asUint8List());
    return f;
  }

  /// Facebook «منشور»: baahy.com's 4:5 picture of this product (null = the story is posted).
  Future<String?> _post() async {
    final id = widget.productId;
    if (id == null) return null;
    final dir = await getTemporaryDirectory();
    final files = await kitServerPictures((kind: 'product', ref: '$id'),
        fmt: 'post45', grid: 4, style: 'white', price: widget.price != null, name: false, dir: dir.path);
    return files?.first;
  }

  Future<void> _share(String ch) async {
    if (_asking || _busy) return;
    setState(() => _busy = true);
    try {
      final f = await _file();
      if (!mounted) return;
      await _sendPicture(context, ch, f.path, widget.caption, productId: widget.productId, post: _post);
    } catch (_) {
      if (mounted) _kitToast(context, 'تعذّرت المشاركة، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The kit story (board kit-stories-APPROVED-v2, 17 Dec): one product, or the general «شارك كودك» story.
  Widget _story() {
    final w = widget;
    final product = w.productName != null || w.image != null;
    final d = KitData(
        kind: product ? 'product' : 'app',
        title: w.productName ?? w.title ?? '',
        link: w.link,
        code: w.code,
        discount: w.discount,
        products: product
            ? [KitProduct(id: 0, price: w.price ?? 0, oldPrice: w.oldPrice, name: bizCleanName(w.productName ?? ''), image: w.image)]
            : const []);
    return product
        ? KitStoryProduct(d: d, p: d.products.first, showPrice: w.price != null)
        : KitStoryCode(d: d, productCount: bizHubProducts);
  }

  @override
  Widget build(BuildContext context) => widget.general
      ? _BizAdvertCardScreen(w: widget)
      : Scaffold(
        backgroundColor: const Color(0xFF1B1F24),
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            title: Text('صور جاهزة للنشر', style: _t(17, FontWeight.w700, Colors.white))),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: _asking
                      ? const Center(child: CircularProgressIndicator(color: Colors.white))
                      : _serverFile != null
                          ? Image.file(File(_serverFile!), fit: BoxFit.contain)
                          : RepaintBoundary(key: _key, child: _story()),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _PictureChannels(busy: _busy || _asking, onPick: _share),
          ]),
        ),
      );
}

/// Drawn at any size: every measure is a fraction of the card's width, so the shared PNG is the same at 1080 px.
class BizShareCard extends StatelessWidget {
  final String code, link;
  final num discount;

  /// «بحد أقصى 39 د.ل» under the discount, so a big order is not promised more than it gets.
  final num? discountCap;
  final String? productName, image, title, subtitle;
  final int? price, oldPrice;
  const BizShareCard(
      {super.key,
      required this.code,
      required this.link,
      this.discount = 10,
      this.discountCap,
      this.productName,
      this.image,
      this.price,
      this.oldPrice,
      this.title,
      this.subtitle});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        double u(double px) => px * w / 1080; // measures from the 1080-wide board
        final img = Product.resolveImageUrl(image);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            decoration: const BoxDecoration(
              gradient:
                  LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF6EFE6), Color(0xFFEADFCD)]),
            ),
            child: Column(children: [
              // The general card (no product): the wordmark block sits centred above the code band.
              if (img == null) const Spacer() else SizedBox(height: u(170)),
              if (img != null)
                SizedBox(
                  width: u(800),
                  height: u(800),
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      width: u(800),
                      height: u(800),
                      // White core: most product photos are shot on white, so they melt into the circle instead of
                      // showing as a white square on the cream card.
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [Colors.white, Colors.white, Color(0xFFF3EADD)], stops: [0, 0.8, 1])),
                    ),
                    Padding(
                      padding: EdgeInsets.all(u(140)),
                      child: CachedNetworkImage(imageUrl: img, fit: BoxFit.contain, errorWidget: (_, __, ___) => const SizedBox.shrink()),
                    ),
                  ]),
                )
              else
                SizedBox(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Image.asset('assets/images/logo_wordmark.png', width: u(520)),
                    SizedBox(height: u(60)),
                    Text(title ?? 'كل ما تحتاجه في مكان واحد',
                        textAlign: TextAlign.center, style: _t(u(64), FontWeight.w900, _navy2, h: 1.3)),
                    SizedBox(height: u(20)),
                    Text(subtitle ?? 'توصيل إلى باب بيتك',
                        textAlign: TextAlign.center, style: _t(u(40), FontWeight.w500, const Color(0xFF5B6270))),
                  ]),
                ),
              SizedBox(height: u(40)),
              if (productName != null)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(90)),
                  child: Text(productName!,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: _t(u(44), FontWeight.w800, _navy2, h: 1.35)),
                ),
              if (price != null) ...[
                SizedBox(height: u(26)),
                Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('$price', style: _t(u(96), FontWeight.w900, _navy2, h: 1)),
                  SizedBox(width: u(14)),
                  Text('د.ل', style: _t(u(48), FontWeight.w600, _navy2)),
                  if (oldPrice != null && oldPrice! > price!) ...[
                    SizedBox(width: u(34)),
                    Text('$oldPrice د.ل',
                        style: _t(u(40), FontWeight.w500, const Color(0xFF8A8F98)).copyWith(decoration: TextDecoration.lineThrough)),
                  ],
                ]),
              ],
              const Spacer(),
              Container(
                margin: EdgeInsets.symmetric(horizontal: u(90)),
                padding: EdgeInsets.all(u(40)),
                decoration: BoxDecoration(color: _navy2, borderRadius: BorderRadius.circular(u(44))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('خصم ${pctS(discount)} على طلبك الأول', style: _t(u(38), FontWeight.w800, Colors.white)),
                      Text('*تطبق الشروط', style: _t(u(28), FontWeight.w500, Colors.white70)),
                      SizedBox(height: u(14)),
                      Row(children: [
                        Text('بكود ', style: _t(u(32), FontWeight.w500, Colors.white70)),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(code,
                                textDirection: TextDirection.ltr,
                                style: _t(u(58), FontWeight.w900, AppColors.primary).copyWith(letterSpacing: u(3))),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  Container(
                    padding: EdgeInsets.all(u(12)),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(20))),
                    child: QrImageView(data: link, size: u(156), padding: EdgeInsets.zero, backgroundColor: Colors.white),
                  ),
                ]),
              ),
              if (img != null) ...[
                SizedBox(height: u(60)),
                Image.asset('assets/images/logo_wordmark.png', height: u(70)),
                SizedBox(height: u(110)),
              ] else
                SizedBox(height: u(150)),
            ]),
          ),
        );
      });
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S10 · Withdraw  →  S11 · First payout
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

Future<void> showBizWithdrawSheet(BuildContext context, WidgetRef ref, BizHub hub) async {
  final m = hub.member!;
  if (m.balance <= 0) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('لا يوجد رصيد متاح للسحب بعد. تصبح المكافأة متاحة بعد التوصيل وانتهاء مدة الإرجاع.')));
    return;
  }
  final result = await showModalBottomSheet<Map>(
    context: context,
    useRootNavigator: true, // above the tab bar
    isScrollControlled: true,
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _WithdrawSheet(hub: hub),
  );
  ref.invalidate(bizHubProvider);
  if (result == null) return;
  final toWallet = result['method'] == 'wallet';
  // The wallet changed: the account's balance (and the Account tab, which follows it) must show it now (audit 22 Dec).
  if (toWallet) unawaited(ref.read(authProvider.notifier).refreshProfile());
  if (!context.mounted) return;
  final added = result['total_to_wallet'] ?? result['amount'];
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(toWallet
          ? (added is num ? 'أُضيفت ${added.toInt()} د.ل إلى محفظتك' : 'أُضيف المبلغ إلى محفظتك')
          : 'تم تسجيل طلب السحب، ويصلك التحويل خلال يومين إلى ثلاثة أيام عمل')));
}

class _WithdrawSheet extends ConsumerStatefulWidget {
  final BizHub hub;
  const _WithdrawSheet({required this.hub});
  @override
  ConsumerState<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<_WithdrawSheet> {
  String _method = 'wallet';
  bool _busy = false, _askBank = false;
  String? _error;
  final _iban = TextEditingController(), _holder = TextEditingController(), _bank = TextEditingController();

  @override
  void dispose() {
    _iban.dispose();
    _holder.dispose();
    _bank.dispose();
    super.dispose();
  }

  /// A Libyan IBAN: LY, 2 check digits, then 21 digits (25 characters), as the server checks it.
  static final _lyIban = RegExp(r'^LY\d{23}$');

  /// The bank form, for a first bank withdrawal or to change the saved account. Her saved holder name is filled in;
  /// the IBAN is not known here (only its last 4), so empty = keep the saved one.
  void _openBankForm() {
    final m = widget.hub.member!;
    if (_holder.text.isEmpty && m.bankHolder != null) _holder.text = m.bankHolder!;
    if (_bank.text.isEmpty && m.bankName != null) _bank.text = m.bankName!;
    setState(() {
      _method = 'bank';
      _askBank = true;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final m = widget.hub.member!;
    final bankMin = widget.hub.programme?.bankMin ?? 50;
    if (_method == 'bank') {
      if (m.balance < bankMin) {
        setState(() => _error = 'الحد الأدنى للسحب إلى الحساب المصرفي ${bankMin.toInt()} د.ل');
        return;
      }
      if (!m.hasBank && !_askBank) {
        _openBankForm();
        return;
      }
    }
    final iban = _iban.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (_askBank) {
      if (_holder.text.trim().isEmpty) {
        setState(() => _error = 'أدخل اسم صاحب الحساب');
        return;
      }
      // Required the first time; when changing saved details, empty keeps the saved IBAN.
      if ((iban.isNotEmpty || !m.hasBank) && !_lyIban.hasMatch(iban)) {
        setState(() => _error = 'رقم IBAN الليبي يبدأ بـ LY ويليه 23 رقماً (25 خانة)');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final w = await BizApi.withdraw(
        method: _method,
        iban: _askBank && iban.isNotEmpty ? iban : null,
        holder: _askBank ? _holder.text.trim() : null,
        bank: _askBank && _bank.text.trim().isNotEmpty ? _bank.text.trim() : null,
      );
      if (mounted) Navigator.pop(context, {...w, 'method': _method});
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.hub.member!;
    final p = widget.hub.programme;
    final bonus = p?.walletBonus ?? 20;
    // Same sum as the server: the balance plus the bonus rounded down (was 1 د.ل short at some rates, audit 16 Dec).
    final toWallet = m.balance + (m.balance * bonus / 100).floor();
    final bankMin = (p?.bankMin ?? 50).toInt();
    final label = _askBank
        ? 'تأكيد وسحب ${m.balance} د.ل'
        : _method == 'wallet'
            ? 'سحب $toWallet د.ل إلى المحفظة'
            : 'سحب ${m.balance} د.ل إلى حسابي المصرفي';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
            const SizedBox(height: 18),
            Text('سحب الأرباح', style: _t(22, FontWeight.w900, context.col.ink0)),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('المتاح للسحب:  ', style: _t(15, FontWeight.w500, context.col.ink2)),
              _money(context, m.balance, 18, context.col.ink0),
            ]),
            const SizedBox(height: 18),
            if (!_askBank) ...[
              _Option(
                selected: _method == 'wallet',
                title: 'إلى محفظتك في باهي',
                sub: 'في أي وقت ودون حد أدنى، تُضاف فوراً لتتسوق بها في باهي',
                badge: '+${pctL(bonus)}',
                trailing: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  _money(context, m.balance, 14, context.col.ink3, w: FontWeight.w500),
                  const SizedBox(width: 8),
                  _money(context, toWallet, 24, context.col.ink0),
                ]),
                onTap: () => setState(() => _method = 'wallet'),
              ),
              const SizedBox(height: 12),
              // Below the minimum it says so up front instead of failing after the tap (audit 16 Dec).
              Opacity(
                opacity: m.balance < bankMin ? 0.5 : 1,
                child: _Option(
                  selected: _method == 'bank',
                  title: 'إلى حسابي المصرفي',
                  sub: m.balance < bankMin
                      ? 'متاح عند بلوغ رصيدك $bankMin د.ل'
                      : m.hasBank && m.ibanLast4 != null
                          ? 'خلال يومين إلى ثلاثة أيام عمل · الحد الأدنى $bankMin د.ل · ****${m.ibanLast4}'
                          : 'خلال يومين إلى ثلاثة أيام عمل · الحد الأدنى $bankMin د.ل',
                  icon: Icons.account_balance_outlined,
                  trailing: _money(context, m.balance, 24, context.col.ink0),
                  onTap: () {
                    if (m.balance >= bankMin) setState(() => _method = 'bank');
                  },
                ),
              ),
              // Saved details could never be changed (audit 22 Dec): the form opens again from here.
              if (m.hasBank)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _openBankForm,
                    icon: const Icon(Icons.edit_outlined, size: 16, color: _tealDeep),
                    label: Text('تعديل الحساب المصرفي', style: _t(13.5, FontWeight.w700, _tealDeep)),
                  ),
                ),
            ] else ...[
              Row(children: [
                // Back to the wallet / bank choice without leaving the sheet.
                IconButton(
                  onPressed: () => setState(() {
                    _askBank = false;
                    _error = null;
                  }),
                  tooltip: 'رجوع',
                  icon: Icon(Icons.arrow_back_rounded, color: context.col.ink0),
                ),
                Expanded(
                    child: Text(m.hasBank ? 'تعديل حسابك المصرفي' : 'بيانات حسابك المصرفي',
                        style: _t(16, FontWeight.w800, context.col.ink0))),
              ]),
              const SizedBox(height: 10),
              _Field(ctrl: _holder, label: 'اسم صاحب الحساب'),
              const SizedBox(height: 10),
              _Field(ctrl: _bank, label: 'اسم المصرف'),
              const SizedBox(height: 10),
              _Field(
                ctrl: _iban,
                label: 'رقم الحساب الدولي IBAN',
                ltr: true,
                upper: true,
                keyboard: TextInputType.visiblePassword,
                maxLength: 25,
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]'))],
                hint: 'LY…',
                helper: m.hasBank && m.ibanLast4 != null
                    ? 'يبدأ بـ LY ويليه 23 رقماً. اتركه فارغاً للإبقاء على الحساب المنتهي بـ ${m.ibanLast4}'
                    : 'يبدأ بـ LY ويليه 23 رقماً (25 خانة)',
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
            ],
            const SizedBox(height: 22),
            _PrimaryButton(label: label, busy: _busy, onTap: _submit),
          ]),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;

  /// Left-to-right Latin text (links, handles, phone, pixel ids, IBAN): no autocorrect or suggestions, a URL keyboard
  /// unless [keyboard] says otherwise, and NO capitals (a link or handle must stay as typed, audit 22 Dec).
  final bool ltr;

  /// Capital letters as she types (IBAN): only where asked.
  final bool upper;
  final TextInputType? keyboard;
  final int? maxLength;
  final List<TextInputFormatter> formatters;
  final String? hint, helper;
  const _Field(
      {required this.ctrl,
      required this.label,
      this.ltr = false,
      this.upper = false,
      this.keyboard,
      this.maxLength,
      this.formatters = const [],
      this.hint,
      this.helper});
  @override
  Widget build(BuildContext context) => TextField(
        controller: ctrl,
        textDirection: ltr ? TextDirection.ltr : null,
        textCapitalization: upper ? TextCapitalization.characters : (ltr ? TextCapitalization.none : TextCapitalization.words),
        autocorrect: !ltr,
        enableSuggestions: !ltr,
        keyboardType: keyboard ?? (ltr ? TextInputType.url : null),
        maxLength: maxLength,
        inputFormatters: [
          ...formatters,
          if (upper) TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toUpperCase())),
        ],
        style: _t(15, FontWeight.w600, context.col.ink0),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: _t(13, FontWeight.w500, context.col.ink3),
          counterText: '',
          hintText: hint,
          hintTextDirection: ltr ? TextDirection.ltr : null,
          hintStyle: _t(14, FontWeight.w500, context.col.ink4),
          helperText: helper,
          helperMaxLines: 2,
          helperStyle: _t(12, FontWeight.w500, context.col.ink3),
          filled: false,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
        ),
      );
}

class _Option extends StatelessWidget {
  final bool selected;
  final String title, sub;
  final String? badge;
  final IconData? icon;
  final Widget trailing;
  final VoidCallback onTap;
  const _Option(
      {required this.selected, required this.title, required this.sub, this.badge, this.icon, required this.trailing, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? _tealSoft.withValues(alpha: context.isDark ? 0.08 : 0.5) : context.col.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.primary : context.col.border, width: selected ? 2 : 1.2),
          ),
          child: Column(children: [
            Row(children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? AppColors.primary : context.col.ink4, size: 26),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: _t(17, FontWeight.w800, context.col.ink0))),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(9999)),
                  child: Text(badge!, textDirection: TextDirection.ltr, style: _t(13, FontWeight.w800, Colors.white)),
                ),
              if (icon != null) Icon(icon, size: 26, color: context.col.ink0),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(sub, style: _t(13, FontWeight.w500, context.col.ink2))),
              trailing,
            ]),
          ]),
        ),
      );
}

/// S11: the first reward has become available. Tiffany, confetti, the amount, then share or withdraw.
class _FirstRewardScreen extends StatelessWidget {
  final BizHub hub;
  final VoidCallback onWithdraw;
  const _FirstRewardScreen({required this.hub, required this.onWithdraw});

  @override
  Widget build(BuildContext context) {
    final m = hub.member!;
    // The customer whose reward became available: «confirmed» on the server («delivered» = still pending), first name
    // only. Several at once: no name, and «أرباحك الأولى» since the amount is all of them (audit 16 Dec).
    final ready = hub.customers.where((c) => c.status == 'confirmed' && c.amount > 0).toList();
    final String? who = ready.length == 1 ? ready.first.name.trim().split(RegExp(r'\s+')).first : null;
    final several = ready.length > 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                    center: Alignment(0, -0.35),
                    radius: 1.1,
                    colors: [Color(0xFF6FE3EA), AppColors.primary, Color(0xFF12BAC5)],
                    stops: [0, 0.55, 1]),
              ),
            ),
          ),
          const Positioned.fill(child: BizConfetti(seed: 11)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(icon: const Icon(Icons.close_rounded, color: _navy2), onPressed: () => Navigator.pop(context)),
                ),
                const Spacer(flex: 3),
                Text(several ? 'أرباحك الأولى' : 'مكافأتك الأولى', style: _t(26, FontWeight.w900, _navy2)),
                const SizedBox(height: 4),
                // Shrinks for a 4-digit amount / large text instead of running off the screen.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${m.balance.toInt()}', style: _t(112, FontWeight.w900, Colors.white, h: 1.1)),
                      TextSpan(text: ' د.ل', style: _t(50, FontWeight.w800, Colors.white)),
                    ]),
                    textDirection: TextDirection.rtl,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                    who != null
                        ? 'وصل طلب $who، وأصبحت مكافأتك متاحة'
                        : several
                            ? 'استلم عملاؤك طلباتهم، وأصبحت أرباحك متاحة'
                            : 'استلم عميلك طلبه، وأصبحت مكافأتك متاحة',
                    textAlign: TextAlign.center,
                    style: _t(18, FontWeight.w500, _navy2, h: 1.5)),
                const Spacer(flex: 5),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => BizCardScreen(
                        code: m.code,
                        link: m.shareUrl,
                        title: '${several ? 'أرباحي الأولى' : 'مكافأتي الأولى'} ${m.balance.toInt()} د.ل من باهي',
                        // The band under it already says the discount; the subtitle says something else (audit 16 Dec).
                        subtitle: 'تسوّق كل ما تحتاجه من باهي، والتوصيل إلى باب بيتك',
                        discount: hub.programme?.discount ?? 10,
                        discountCap: hub.programme?.discountCap,
                        caption: 'جرّب باهي بكودي ${m.code} واحصل على '
                            '${hub.programme?.offerAr ?? 'خصم ${pct(bizDiscountPct)}% على طلبك الأول'}\n${m.shareUrl}',
                      ),
                    )),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _navy2, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: Text('شارك إنجازك', style: _t(18, FontWeight.w800, Colors.white)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: onWithdraw,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    child: Text('سحب الأرباح', style: _t(18, FontWeight.w800, _navy2)),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S12 · Level reached
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

/// The counted noun after a number above 2, by its last two digits: 3–10 plural (عملاء جدد), 11–99 singular
/// accusative (عميلاً جديداً), a round hundred singular genitive (100 عميل جديد). Audit 16 Dec: «100 عميلاً» was wrong.
String _countedNewCustomers(int n) => '$n ${_newCustomersNoun(n)}';

/// The noun alone, as it follows the number [n] written in digits («100 عميل جديد», «30 عميلاً جديداً»).
String _newCustomersNoun(int n) {
  final r = n % 100;
  if (n == 0) return 'عملاء جدد';
  if (n == 2) return 'عميلان جديدان';
  if (n == 1 || (n >= 100 && (r == 0 || r == 1 || r == 2))) return 'عميل جديد';
  if (r >= 3 && r <= 10) return 'عملاء جدد';
  return 'عميلاً جديداً';
}

/// A level's range: «1–29 عميلاً جديداً», «100 عميل جديد فأكثر» (the noun agrees with the number it follows).
String _levelRange(BizLevel l) =>
    l.to == null ? '${_countedNewCustomers(l.from)} فأكثر' : '\u2066${l.from}–${l.to}\u2069 ${_newCustomersNoun(l.to!)}';

/// «لمدة 90 يوماً», «لمدة 7 أيام», «لمدة يومين»: days counted correctly.
String _daysAr(int n) {
  final r = n % 100;
  if (n == 1) return 'يوم واحد';
  if (n == 2) return 'يومين';
  if (r >= 3 && r <= 10) return '$n أيام';
  if (r >= 11 && r <= 99) return '$n يوماً';
  return '$n يوم';
}

/// «بلغت 30 عميلاً جديداً»: the counted noun agrees with the number.
String _newCustomers(int n) => n == 1
    ? 'عميلاً جديداً واحداً'
    : n == 2
        ? 'عميلين جديدين'
        : _countedNewCustomers(n);

/// «تبقّى لك عميلان جديدان»: the same count as the subject of the sentence (nominative).
String _newCustomersNom(int n) => n == 1
    ? 'عميل جديد واحد'
    : n == 2
        ? 'عميلان جديدان'
        : _countedNewCustomers(n);

/// S12: a level reached this month. Navy veil with confetti, a white card: what it means, what it added.
Future<void> showBizLevelUp(BuildContext context, BizHub hub) {
  final m = hub.month!;
  // Reaching a level whose rate is the same as the one below (مؤثر 15% → شريك 15%) recalculates nothing: say what the
  // level adds instead, and do not repeat the «+N» the earlier level already showed (audit 16 Dec).
  final levels = hub.programme?.levels ?? const <BizLevel>[];
  final prev = levels.where((l) => l.level == m.level - 1).firstOrNull;
  final cur = levels.where((l) => l.level == m.level).firstOrNull;
  final sameRate = prev != null && prev.rate == m.rate;
  final repeat = cur?.repeatRate;
  final days = hub.programme?.repeatDays ?? 90;
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: Alignment(0, -0.7), radius: 1.2, colors: [Color(0xFF14405C), _navy, Color(0xFF0E1C40)]),
              ),
            ),
          ),
          const Positioned.fill(child: BizConfetti(seed: 3)),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                decoration: BoxDecoration(color: ctx.col.surface, borderRadius: BorderRadius.circular(28)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 104,
                    height: 104,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _tealSoft.withValues(alpha: ctx.isDark ? 0.15 : 1), shape: BoxShape.circle),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.primary, Color(0xFF16BEC8)]),
                      ),
                      child: const Icon(Icons.group_outlined, color: Colors.white, size: 42),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('أصبحت ${_asPredicate(m.levelName)}!', style: _t(28, FontWeight.w900, ctx.col.ink0)),
                  const SizedBox(height: 4),
                  Text('بلغت ${_newCustomers(m.count)} هذا الشهر', style: _t(16, FontWeight.w500, ctx.col.ink2)),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                    decoration:
                        BoxDecoration(color: _tealSoft.withValues(alpha: ctx.isDark ? 0.12 : 0.7), borderRadius: BorderRadius.circular(20)),
                    child: Column(children: [
                      if (sameRate && repeat != null && repeat > 0)
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'تربح الآن أيضاً '),
                            TextSpan(text: pctL(repeat), style: _t(16, FontWeight.w900, ctx.col.ink0)),
                            TextSpan(text: ' من الطلبات التالية لعملائك الجدد، لمدة ${_daysAr(days)} من أول طلب لكل منهم، ما دمت في هذا المستوى كل شهر'),
                          ]),
                          textAlign: TextAlign.center,
                          style: _t(15.5, FontWeight.w600, ctx.col.ink0, h: 1.5),
                        )
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'أُعيد احتساب طلبات هذا الشهر بنسبة '),
                              TextSpan(text: pctL(m.rate), style: _t(16, FontWeight.w900, ctx.col.ink0)),
                            ]),
                            maxLines: 1,
                            style: _t(15.5, FontWeight.w600, ctx.col.ink0),
                          ),
                        ),
                      if (m.rerateAdded > 0 && !sameRate) ...[
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '\u2066+${m.rerateAdded}\u2069', style: _t(44, FontWeight.w900, _tealDeep, h: 1.15)),
                            TextSpan(text: ' د.ل', style: _t(20, FontWeight.w700, _tealDeep)),
                          ]),
                          textDirection: TextDirection.rtl,
                        ),
                        Text('أُضيفت إلى رصيدك قيد الانتظار', style: _t(14.5, FontWeight.w500, ctx.col.ink2)),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 18),
                  _PrimaryButton(label: 'متابعة', onTap: () => Navigator.pop(ctx)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    ),
  );
}

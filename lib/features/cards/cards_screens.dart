// Prepaid cards «الكروت» screens, built to the approved boards (17 Dec 2026,
// ~/baahy Marketing/prepaid-cards-2026-12-17) with Emad's final rules: tiffany only on «اشترِ الآن», the
// success tick and text links; selected tab ink; grey tags; outline cards, radius 12; no green; formal Arabic.
//   2/3 department · 4 brand page · 7A/7B/7C/8 «بطاقاتك جاهزة» (CardsReadyScreen) · 10 «كروتي».
//   Entry points (home strip, categories tile, order «البطاقات» section) are in cards_entry.dart.
import 'dart:async';
import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/order.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/cart_provider.dart';
import '../../core/providers/reorder_provider.dart';
import '../../core/services/analytics_service.dart';
import '../../core/utils/l10n.dart';
import '../../core/utils/navigation.dart';
import '../../shared/theme/app_theme.dart';
import '../checkout/screens/order_confirmed_screen.dart' show runOrderPlacedEffects;
import '../checkout/widgets/split_orders_card.dart' show SplitOrderPart;
import 'cards_api.dart';

export 'cards_api.dart';

part 'cards_widgets.dart';
part 'cards_entry.dart';

/// The page frame: white page, dark status bar icons on light.
Widget _frame(BuildContext context, Widget body, {Widget? bar}) {
  final p = _Cp(context);
  return AnnotatedRegion<SystemUiOverlayStyle>(
    value: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: bar,
    ),
  );
}

Widget _spinner(BuildContext context) => Center(
    child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: _Cp(context).t)));

Widget _message(BuildContext context, String text, {VoidCallback? retry}) {
  final p = _Cp(context);
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(text, textAlign: TextAlign.center, style: _t(14.5, FontWeight.w500, p.i2, h: 1.5)),
        if (retry != null) ...[
          const SizedBox(height: 14),
          SizedBox(width: 160, child: _Btn(context.s.retry, small: true, onTap: retry)),
        ],
      ]),
    ),
  );
}

/// The pill tabs; the selected one is ink.
class _Pills extends StatelessWidget {
  final List<String> labels;
  final int? selected;
  final ValueChanged<int> onTap;
  const _Pills({required this.labels, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final on = i == selected;
          return GestureDetector(
            onTap: () => onTap(i),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? p.i0 : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: on ? p.i0 : p.bd2),
              ),
              child: Text(labels[i], style: _t(14, FontWeight.w500, on ? p.bg : p.i0)),
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2 / 3 · «الكروت»: search, three tabs, the brand grid
// ═══════════════════════════════════════════════════════════════════════════════

class CardsDepartmentScreen extends ConsumerStatefulWidget {
  const CardsDepartmentScreen({super.key});
  @override
  ConsumerState<CardsDepartmentScreen> createState() => _CardsDepartmentScreenState();
}

class _CardsDepartmentScreenState extends ConsumerState<CardsDepartmentScreen> {
  final _q = TextEditingController();
  int _tab = 0;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final async = ref.watch(cardsCatalogProvider);
    final cat = async.valueOrNull;
    final query = _norm(_q.text);
    final searching = query.isNotEmpty;

    Widget body;
    if (cat == null) {
      body = _spinner(context);
    } else if (!cat.enabled) {
      body = _message(context, context.tr('هذا القسم غير متاح حالياً', 'This section is not available right now'));
    } else {
      // Tab 0 is «الكل», the default (Emad 21 Dec 2026); the server's tabs follow.
      final tab = _tab <= 0 || cat.tabs.isEmpty ? null : cat.tabs[(_tab - 1).clamp(0, cat.tabs.length - 1)];
      final brands = searching
          ? cat.brands.where((b) => _norm(b.name).contains(query) || _norm(b.nameEn).contains(query)).toList()
          : cat.brands.where((b) => tab == null || b.group == tab.key).toList();
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (cat.tabs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _Pills(
              labels: [context.tr('الكل', 'All'), for (final t in cat.tabs) context.isAr ? t.title : t.titleEn],
              selected: searching ? null : _tab,
              onTap: (i) {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() {
                  _tab = i;
                  _q.clear();
                });
              },
            ),
          ),
        Expanded(
          child: brands.isEmpty
              ? _message(
                  context,
                  searching
                      ? context.tr('لا توجد نتائج', 'No results')
                      : context.tr('لا توجد كروت هنا حالياً', 'No cards here yet'))
              : LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - 32 - 20) / 3;
                  return GridView.builder(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 16,
                      // Tile, 7 gap, one line of name (13 × 1.3, with room for Tajawal's tall metrics).
                      mainAxisExtent: w / 1.58 + 7 + MediaQuery.textScalerOf(context).scale(22),
                    ),
                    itemCount: brands.length,
                    itemBuilder: (context, i) => _BrandCell(brands[i]),
                  );
                }),
        ),
      ]);
    }

    return _frame(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Top(context.tr('الكروت', 'Prepaid cards'),
            sub: context.tr('تصل فوراً بعد الدفع', 'Delivered instantly after payment')),
        // Search: filters the brands on the page.
        Container(
          height: 44,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: p.bd)),
          child: Row(children: [
            _Ic(_I.search, size: 18, color: p.i3),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                cursorColor: AppColors.primary,
                style: _t(14.5, FontWeight.w500, p.i0),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: context.tr('ابحث عن كرت، مثلاً ليبيانا', 'Search for a card, e.g. Libyana'),
                  hintStyle: _t(14.5, FontWeight.w400, p.i3),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_q.text.isNotEmpty)
              GestureDetector(
                onTap: () => setState(_q.clear),
                behavior: HitTestBehavior.opaque,
                child: Padding(padding: const EdgeInsets.all(4), child: _Ic(_I.close, size: 16, color: p.i3)),
              ),
          ]),
        ),
        Expanded(child: body),
      ]),
    );
  }
}

/// Solo Card's store page (Emad 21 Dec 2026): the card types with the department's tabs under the store's
/// banner, not the ordinary product grid. Sits inside the store page's scroll view, so it does not scroll.
class CardsStoreGrid extends StatefulWidget {
  final CardsCatalog catalog;
  const CardsStoreGrid({super.key, required this.catalog});
  @override
  State<CardsStoreGrid> createState() => _CardsStoreGridState();
}

class _CardsStoreGridState extends State<CardsStoreGrid> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final cat = widget.catalog;
    // Tab 0 is «الكل», the default, as on the «الكروت» screen.
    final tab = _tab <= 0 || cat.tabs.isEmpty ? null : cat.tabs[(_tab - 1).clamp(0, cat.tabs.length - 1)];
    final brands = cat.brands.where((b) => tab == null || b.group == tab.key).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cat.tabs.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: _Pills(
            labels: [context.tr('الكل', 'All'), for (final t in cat.tabs) context.isAr ? t.title : t.titleEn],
            selected: _tab,
            onTap: (i) => setState(() => _tab = i),
          ),
        ),
      if (brands.isEmpty)
        SizedBox(height: 160, child: _message(context, context.tr('لا توجد كروت هنا حالياً', 'No cards here yet')))
      else
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 32 - 20) / 3;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 16,
              mainAxisExtent: w / 1.58 + 7 + MediaQuery.textScalerOf(context).scale(22),
            ),
            itemCount: brands.length,
            itemBuilder: (context, i) => _BrandCell(brands[i]),
          );
        }),
      SizedBox(height: 60 + MediaQuery.paddingOf(context).bottom),
    ]);
  }
}

class _BrandCell extends StatelessWidget {
  final CardBrand brand;
  const _BrandCell(this.brand);

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return GestureDetector(
      onTap: () => safePush(context, '/cards/${brand.productId}'),
      behavior: HitTestBehavior.opaque,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: p.bd)),
          child: _BrandArt(brand),
        ),
        const SizedBox(height: 7),
        Text(brand.label(context.isAr),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: _t(13, FontWeight.w500, p.i0, h: 1.3)),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 4 · Brand page (v4): value cards, several at once, 5 in all
// ═══════════════════════════════════════════════════════════════════════════════

class CardBrandScreen extends ConsumerStatefulWidget {
  final int productId;
  const CardBrandScreen({required this.productId, super.key});
  @override
  ConsumerState<CardBrandScreen> createState() => _CardBrandScreenState();
}

class _CardBrandScreenState extends ConsumerState<CardBrandScreen> {
  /// variation id → how many.
  final _picked = <int, int>{};
  bool _howOpen = false, _busy = false;

  int get _count => _picked.values.fold(0, (a, b) => a + b);

  /// What still fits: the order's limit less the cards already in the cart (audit 17 Dec).
  int _room(CardDetail d) {
    final inCart = ref.read(cartProvider).cardCount;
    return (d.maxCards < CartState.maxCards ? d.maxCards : CartState.maxCards) - inCart;
  }

  void _plus(CardDetail d, CardValue v) {
    if (_count >= _room(d)) {
      HapticFeedback.lightImpact();
      _snack(context, _limit(d));
      return;
    }
    setState(() => _picked[v.variationId] = (_picked[v.variationId] ?? 0) + 1);
  }

  void _minus(CardValue v) {
    setState(() {
      final n = (_picked[v.variationId] ?? 0) - 1;
      if (n <= 0) {
        _picked.remove(v.variationId);
      } else {
        _picked[v.variationId] = n;
      }
    });
  }

  String _hint(CardDetail d) => context.tr('يمكنك اختيار أكثر من قيمة، حتى ${d.maxCards} كروت في الطلب',
      'You can pick more than one value, up to ${d.maxCards} cards per order');

  /// The limit message, saying how many are already in the cart when that is why.
  String _limit(CardDetail d) {
    final inCart = ref.read(cartProvider).cardCount;
    if (inCart <= 0) return _hint(d);
    return context.tr('حتى ${d.maxCards} كروت في الطلب، وفي سلتك \u2066$inCart\u2069 منها',
        'Up to ${d.maxCards} cards per order; $inCart are already in your cart');
  }

  /// Both buttons add each picked value as its own cart line. «اشترِ الآن» then goes straight to checkout for only
  /// those cards, never the rest of the cart (Emad 22 Dec 2026); leaving checkout takes them back out of the cart.
  Future<void> _add(CardDetail d, {required bool buy}) async {
    if (_count == 0 || _busy) return;
    if (buy && !ref.read(authProvider).isLoggedIn) {
      safePush(context, '/signin');
      return;
    }
    // The department was switched off (or this is an old link): nothing goes into the cart.
    if (!ref.read(cardsEnabledProvider)) {
      _snack(context, context.tr('الكروت غير متاحة حالياً', 'Cards are not available right now'));
      return;
    }
    if (_count > _room(d)) {
      _snack(context, _limit(d));
      return;
    }
    setState(() => _busy = true);
    try {
      final product = await CardsApi.cartProduct(d);
      final cart = ref.read(cartProvider.notifier);
      final lines = <BuyNowLine>[];
      for (final v in d.values) {
        final q = _picked[v.variationId] ?? 0;
        if (q <= 0) continue;
        final variation = product.variations.where((x) => x.id == v.variationId).firstOrNull;
        await cart.add(product, variation: variation, qty: q);
        lines.add((productId: product.id, variationId: variation?.id, quantity: q));
        Analytics.instance.addToCart(id: '${product.id}', name: product.name, price: v.price, quantity: q);
      }
      if (!mounted) return;
      setState(() => _picked.clear());
      if (buy) {
        ref.read(reorderSessionProvider.notifier).state = null;
        ref.read(buyNowLinesProvider.notifier).state = lines;
        safePush(context, '/checkout');
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(context.s.addedToCart),
            // A bar with a button stays until closed unless told otherwise (Flutter 3.3x+): Emad 22 Dec, it followed
            // him across every screen. It leaves after the usual 4 seconds.
            persist: false,
            action: SnackBarAction(label: context.s.viewCart, onPressed: () => context.go('/cart')),
          ));
      }
    } catch (_) {
      if (mounted) _snack(context, _cardsError(context));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final async = ref.watch(cardDetailProvider(widget.productId));
    final d = async.valueOrNull;
    if (d == null) {
      return _frame(
        context,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Top(context.tr('الكروت', 'Prepaid cards')),
          Expanded(
            child: async.hasError
                ? _message(context, _cardsError(context),
                    retry: () => ref.invalidate(cardDetailProvider(widget.productId)))
                : _spinner(context),
          ),
        ]),
      );
    }

    final total = d.values.fold<double>(0, (s, v) => s + v.price * (_picked[v.variationId] ?? 0));
    final how = (d.howToUse ?? '').trim();

    return _frame(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // No «رصيد هاتف · يصل فوراً» line: a Libyana card needs no explaining (Emad 17 Dec).
        _Top(d.brand.label(context.isAr)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(context.tr('اختر القيمة', 'Choose a value'), style: _t(16, FontWeight.w700, p.i0)),
              ),
              LayoutBuilder(builder: (context, box) {
                final w = (box.maxWidth - 20) / 3;
                return Wrap(
                  spacing: 10,
                  runSpacing: 16,
                  children: [
                    for (final v in d.values)
                      SizedBox(
                        width: w,
                        child: _ValueTile(
                          brand: d.brand,
                          value: v,
                          qty: _picked[v.variationId] ?? 0,
                          onPlus: () => _plus(d, v),
                          onMinus: () => _minus(v),
                        ),
                      ),
                  ],
                );
              }),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_hint(d), style: _t(11.5, FontWeight.w400, p.i3)),
              ),
              if (how.isNotEmpty)
                GestureDetector(
                  onTap: () => setState(() => _howOpen = !_howOpen),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    margin: const EdgeInsets.only(top: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: _cardBox(p),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(
                            child: Text(context.tr('طريقة الاستخدام', 'How to use'),
                                style: _t(14.5, FontWeight.w700, p.i0))),
                        AnimatedRotation(
                          turns: _howOpen ? (Directionality.of(context) == TextDirection.rtl ? -0.25 : 0.25) : 0,
                          duration: const Duration(milliseconds: 180),
                          child: _Ic(_I.chev, size: 16, color: p.i3, mirror: true),
                        ),
                      ]),
                      if (_howOpen)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(how, style: _t(13, FontWeight.w400, p.i2, h: 1.6)),
                        ),
                    ]),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(spacing: 16, runSpacing: 6, children: [
                  _note(context, _I.card, context.tr('يُدفع إلكترونياً فقط', 'Paid online only')),
                  _note(context, _I.info,
                      context.tr('لا يُسترجع بعد ظهور الكود', 'Not refundable once the code is shown')),
                ]),
              ),
            ],
          ),
        ),
      ]),
      bar: Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(color: p.bg, border: Border(top: BorderSide(color: p.bd))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: context.tr('المجموع', 'Total')),
                  if (_count > 0) ...[
                    const TextSpan(text: ' · '),
                    if (_count >= 3 || !context.isAr) ...[
                      TextSpan(text: '$_count', style: _t(14, FontWeight.w700, p.i0)),
                      TextSpan(text: context.isAr ? ' كروت' : (_count == 1 ? ' card' : ' cards')),
                    ] else
                      TextSpan(text: _cardsCount(context, _count)),
                  ],
                ]),
                style: _t(14, FontWeight.w400, p.i2),
              ),
            ),
            Text.rich(TextSpan(children: [
              TextSpan(text: '\u2066${cardAmount(total)}\u2069', style: _t(22, FontWeight.w700, p.i0)),
              TextSpan(text: ' ${context.s.lydUnit}', style: _t(13, FontWeight.w400, p.i0)),
            ])),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _Btn(context.s.buyNow,
                  primary: true, busy: _busy, onTap: _count == 0 ? null : () => _add(d, buy: true)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Btn(context.s.addToCart, onTap: _count == 0 || _busy ? null : () => _add(d, buy: false)),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _note(BuildContext context, _I icon, String text) {
    final p = _Cp(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _Ic(icon, size: 16, color: p.i3),
      const SizedBox(width: 8),
      Flexible(child: Text(text, style: _t(13, FontWeight.w400, p.i2, h: 1.5))),
    ]);
  }
}

/// One value: the card in brand art with the amount below. Not picked = white «+» circle; picked = white
/// «− n +» pill and a thin ink ring; sold out = greyed, «غير متوفر», no control.
class _ValueTile extends StatelessWidget {
  final CardBrand brand;
  final CardValue value;
  final int qty;
  final VoidCallback onPlus, onMinus;
  const _ValueTile(
      {required this.brand, required this.value, required this.qty, required this.onPlus, required this.onMinus});

  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  static const _shadow = [BoxShadow(color: Color(0x2E000000), blurRadius: 4, offset: Offset(0, 1))];

  Widget _sign(String s) => Text(s, style: _t(20, FontWeight.w700, AppColors.primary, h: 1));

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final soldOut = !value.inStock;
    final on = qty > 0 && !soldOut;

    Widget art = _BrandArt(brand);
    if (soldOut) art = Opacity(opacity: 0.45, child: ColorFiltered(colorFilter: _grey, child: art));

    final card = Stack(clipBehavior: Clip.none, children: [
      Container(
        foregroundDecoration: on
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.i0, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
              )
            : null,
        child: art,
      ),
      if (!soldOut && !on)
        PositionedDirectional(
          end: 6,
          bottom: 6,
          child: GestureDetector(
            onTap: onPlus,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: _shadow),
              child: _sign('+'),
            ),
          ),
        ),
      if (on)
        Positioned(
          left: 0,
          right: 0,
          bottom: 6,
          child: Center(
            child: Container(
              height: 28,
              width: 84,
              decoration:
                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: _shadow),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                      onTap: onPlus, behavior: HitTestBehavior.opaque, child: Center(child: _sign('+'))),
                ),
                Text('$qty', style: _t(14, FontWeight.w700, AppColors.ink0)),
                Expanded(
                  child: GestureDetector(
                      onTap: onMinus,
                      behavior: HitTestBehavior.opaque,
                      // At 1 the − is the trash (removes this amount), in the same tiffany.
                      child: Center(
                          child: qty > 1
                              ? _sign('−')
                              : const Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.primary))),
                ),
              ]),
            ),
          ),
        ),
    ]);

    return GestureDetector(
      // The whole card picks it the first time; after that the pill's signs do.
      onTap: soldOut || on ? null : onPlus,
      behavior: HitTestBehavior.opaque,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        card,
        const SizedBox(height: 7),
        // International card: its face value big («1$»), what she pays under it (29 Dec 2026).
        if (value.label != null) ...[
          Text('\u2066${value.label}\u2069', textAlign: TextAlign.center, style: _t(18, FontWeight.w800, p.i0)),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '\u2066${cardAmount(value.price)}\u2069', style: _t(13, FontWeight.w700, p.i1)),
              TextSpan(text: ' ${context.s.lydUnit}', style: _t(11.5, FontWeight.w500, p.i2)),
            ]),
            textAlign: TextAlign.center,
          ),
        ] else
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '\u2066${cardAmount(value.value)}\u2069', style: _t(18, FontWeight.w800, p.i0)),
            TextSpan(text: ' ${context.s.lydUnit}', style: _t(12.5, FontWeight.w500, p.i1)),
          ]),
          textAlign: TextAlign.center,
        ),
        if (soldOut)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(context.tr('نفدت الكمية', 'Sold out'),
                textAlign: TextAlign.center, style: _t(11.5, FontWeight.w400, p.i3)),
          ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 7A / 7B / 7C / 8 · «بطاقاتك جاهزة»: polls the order's cards while they are being issued
// ═══════════════════════════════════════════════════════════════════════════════

/// Open after payment with `/orders/{id}/cards-ready`. Polls `/orders/{id}/cards` every 1.5 s while the
/// cards are being issued (at most about 60 s), then shows each code, or the failure block in its place.
class CardsReadyScreen extends ConsumerStatefulWidget {
  final int orderId;

  /// The checkout's answer when this opens right after paying (null from a link or a notification): the
  /// Purchase event and the other orders of a mixed cart come from it.
  final Map<String, dynamic>? checkout;
  const CardsReadyScreen({required this.orderId, this.checkout, super.key});
  @override
  ConsumerState<CardsReadyScreen> createState() => _CardsReadyScreenState();
}

class _CardsReadyScreenState extends ConsumerState<CardsReadyScreen> {
  OrderCards? _data;
  Order? _order;
  Timer? _timer;
  final _since = DateTime.now();
  bool _timedOut = false;

  static const _every = Duration(milliseconds: 1500);
  static const _maxWait = Duration(seconds: 60);

  bool _waiting(OrderCards? d) => d == null || d.issuing || d.cards.isEmpty;

  /// The checkout's other orders (the products of a mixed cart): each has its own delivery (audit 17 Dec).
  late final List<SplitOrderPart> _others = widget.checkout == null
      ? const []
      : SplitOrderPart.parse(widget.checkout!).where((o) => o.id != widget.orderId).toList();

  @override
  void initState() {
    super.initState();
    if (widget.checkout != null) runOrderPlacedEffects(ref, widget.checkout!, () => mounted);
    _poll();
    CardsApi.order(widget.orderId).then((o) {
      if (mounted && o != null) setState(() => _order = o);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final d = await CardsApi.forOrder(widget.orderId);
      if (!mounted) return;
      setState(() => _data = d);
    } catch (_) {/* try again on the next tick */}
    if (!mounted) return;
    if (_waiting(_data)) {
      if (DateTime.now().difference(_since) < _maxWait) {
        _timer = Timer(_every, _poll);
      } else {
        setState(() => _timedOut = true);
      }
    } else {
      ref.invalidate(orderCardsProvider(widget.orderId));
    }
  }

  // Right after paying, the page under this one is the cart she just emptied (Emad 22 Dec: «closed it, it opened
  // my cart and it was empty»): leaving goes home. From a link or a notification it goes back where she was.
  void _close() => widget.checkout == null && context.canPop() ? context.pop() : context.go('/home');

  /// The way on, as on every order confirmation: the order (its cards are there too) or more shopping.
  Widget _bar(BuildContext context) {
    final p = _Cp(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: p.bg, border: Border(top: BorderSide(color: p.bd))),
      child: Row(children: [
        Expanded(child: _Btn(context.tr('عرض الطلب', 'View order'), primary: true,
            onTap: () => context.go('/orders/${widget.orderId}'))),
        const SizedBox(width: 10),
        Expanded(child: _Btn(context.tr('متابعة التسوق', 'Continue shopping'), onTap: () => context.go('/home'))),
      ]),
    );
  }

  String get _number {
    final n = _order?.orderNumber ?? '#${widget.orderId}';
    return n.startsWith('#') ? n : '#$n';
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final waiting = _waiting(d);
    return PopScope(
      canPop: widget.checkout == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _frame(context, waiting ? _issuing(context, d) : _ready(context, d!),
          bar: waiting && !_timedOut ? null : _bar(context)),
    );
  }

  // 7A
  Widget _issuing(BuildContext context, OrderCards? d) {
    final p = _Cp(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(24, 72, 24, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        Center(
          child: SizedBox(
            width: 96,
            height: 96,
            // Still spinning after the 60 s wait: issuing goes on at the server, only this screen stops asking.
            child: CircularProgressIndicator(
                strokeWidth: 5, color: p.t, backgroundColor: p.tl, strokeCap: StrokeCap.round),
          ),
        ),
        const SizedBox(height: 22),
        Text(context.tr('جارٍ إصدار كروتك…', 'Issuing your cards…'),
            textAlign: TextAlign.center, style: _t(21, FontWeight.w700, p.i0)),
        const SizedBox(height: 8),
        Text(
          _timedOut
              ? context.tr('يستغرق الإصدار وقتاً أطول من المعتاد. ستجد كروتك في «كروتي» فور صدورها.',
                  'This is taking longer than usual. Your cards will be in «My cards» as soon as they are issued.')
              : context.tr('تم الدفع. يستغرق الإصدار بضع ثوانٍ،\nيُرجى عدم إغلاق الشاشة.',
                  'Payment received. Issuing takes a few seconds,\nplease keep this screen open.'),
          textAlign: TextAlign.center,
          style: _t(14, FontWeight.w400, p.i2, h: 1.6),
        ),
        const SizedBox(height: 30),
        for (final c in d?.cards ?? const <CardRow>[])
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.bd))),
            child: Row(children: [
              if (c.brand != null) _BrandArt(c.brand!, small: true),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${c.brand?.label(context.isAr) ?? ''} · ${_cardWhat(context, c)}',
                    style: _t(14.5, FontWeight.w500, p.i0)),
              ),
              _state(context, c),
            ]),
          ),
      ],
    );
  }

  Widget _state(BuildContext context, CardRow c) {
    final p = _Cp(context);
    if (c.issued) return _tick(p, 22);
    if (c.failed) return const _Ic(_I.alert, size: 22, color: AppColors.danger);
    return SizedBox(
      width: 22,
      height: 22,
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: CircularProgressIndicator(strokeWidth: 3, color: p.t, backgroundColor: p.tl),
      ),
    );
  }

  // 7B / 7C / 8
  Widget _ready(BuildContext context, OrderCards d) {
    final p = _Cp(context);
    final issued = d.cards.where((c) => c.issued).length;
    final anyFailed = d.cards.any((c) => c.failed);
    final cardIds = {for (final c in d.cards) c.brand?.productId};
    final products = (_order?.allItems ?? const <OrderItem>[]).where((i) => !cardIds.contains(i.productId)).toList();

    final String sub;
    if (anyFailed) {
      sub = context.tr('صدرت $issued من ${d.cards.length} كروت', '$issued of ${d.cards.length} cards issued');
    } else if (products.isNotEmpty || _others.isNotEmpty) {
      sub = '${context.tr('طلب رقم', 'Order')} \u2066$_number\u2069';
    } else {
      sub = '${_cardsCount(context, d.cards.length)} · ${context.tr('طلب رقم', 'Order')} \u2066$_number\u2069 · '
          '${context.tr('تجدها دائماً في «كروتي»', 'always in «My cards»')}';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
        child: Row(children: [
          _tick(p, 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('كروتك جاهزة', 'Your cards are ready'), style: _t(20, FontWeight.w700, p.i0, h: 1.3)),
              Text(sub, maxLines: 2, style: _t(12.5, FontWeight.w400, p.i2)),
            ]),
          ),
          _RoundBtn(icon: _I.close, onTap: _close),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            // v5 compact (Emad 17 Dec): issued codes grouped by brand + amount, failed cards in their own block.
            for (final (i, g) in _groupCards(d.cards.where((c) => c.issued)).indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              _CardGroup(g, key: ValueKey('g${g.first.id}')),
            ],
            for (final c in d.cards.where((c) => !c.issued)) ...[
              const SizedBox(height: 10),
              _FailedBlock(c),
            ],
            for (final o in _others) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 10),
                child: Text(context.tr('المنتجات', 'Products'), style: _t(16, FontWeight.w700, p.i0)),
              ),
              GestureDetector(
                onTap: o.id == null ? null : () => safePush(context, '/orders/${o.id}'),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: _cardBox(p),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${context.tr('طلب رقم', 'Order')} \u2066${o.orderNumber}\u2069',
                            style: _t(14.5, FontWeight.w700, p.i0)),
                        const SizedBox(height: 2),
                        Text(context.tr('يصلك خلال 24 ساعة من تأكيد الطلب، وسنُعلمك عند خروجه للتوصيل',
                                'Arrives within 24 hours of confirmation; we will let you know when it is out for delivery'),
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(12.5, FontWeight.w400, p.i2, h: 1.4)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.arrow_forward_ios_rounded, size: 13, color: p.i3),
                  ]),
                ),
              ),
            ],
            if (products.isNotEmpty && _others.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 10),
                child: Text(context.tr('المنتجات', 'Products'), style: _t(16, FontWeight.w700, p.i0)),
              ),
              GestureDetector(
                onTap: () => safePush(context, '/orders/${widget.orderId}'),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: _cardBox(p),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 56,
                        height: 56,
                        color: p.img,
                        child: products.first.productImage == null
                            ? null
                            : CachedNetworkImage(
                                imageUrl: products.first.productImage!, fit: BoxFit.cover, memCacheWidth: 168),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(context.tr('طلبك قيد التجهيز', 'Your order is being prepared'),
                            style: _t(14.5, FontWeight.w700, p.i0)),
                        const SizedBox(height: 2),
                        Text(
                          '${context.isAr ? products.first.productNameAr : products.first.productName} · '
                          '${context.tr('سنُعلمك عند خروجه للتوصيل', 'we will let you know when it is out for delivery')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _t(12.5, FontWeight.w400, p.i2, h: 1.4),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    ]);
  }
}

/// The success tick: the one tiffany mark besides the main button and links.
Widget _tick(_Cp p, double size) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.t, shape: BoxShape.circle),
      child: _Ic(_I.check, size: size * 0.53, color: Colors.white, stroke: 3),
    );

// ═══════════════════════════════════════════════════════════════════════════════
// 10 · «كروتي»: every card she bought, newest first; codes hidden
// ═══════════════════════════════════════════════════════════════════════════════

class MyCardsScreen extends ConsumerStatefulWidget {
  const MyCardsScreen({super.key});
  @override
  ConsumerState<MyCardsScreen> createState() => _MyCardsScreenState();
}

class _MyCardsScreenState extends ConsumerState<MyCardsScreen> {
  static const _filters = ['all', 'unused', 'used'];
  int _f = 0, _page = 0, _gen = 0;
  bool _more = true, _loading = false, _failed = false;
  final _rows = <CardRow>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _switch(int f) {
    if (f == _f) return;
    _gen++;
    setState(() {
      _f = f;
      _rows.clear();
      _page = 0;
      _more = true;
      _loading = false;
      _failed = false;
    });
    _load();
  }

  Future<void> _load() async {
    if (_loading || !_more) return;
    final gen = _gen;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await CardsApi.mine(_filters[_f], page: _page + 1);
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows.addAll(r.rows);
        _page++;
        _more = r.more;
      });
    } catch (_) {
      if (mounted && gen == _gen) setState(() => _failed = true);
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  void _used(CardRow c, bool used) {
    setState(() {
      final i = _rows.indexWhere((r) => r.id == c.id);
      if (i < 0) return;
      // «الكل» keeps the card (now greyed or not); the filtered tabs let it go.
      if (_filters[_f] == 'all') {
        _rows[i] = c.withUsed(used);
      } else {
        _rows.removeAt(i);
      }
    });
    if (c.orderId != null) ref.invalidate(orderCardsProvider(c.orderId!));
  }

  @override
  Widget build(BuildContext context) {
    Widget list;
    if (_rows.isEmpty && _loading) {
      list = _spinner(context);
    } else if (_rows.isEmpty && _failed) {
      list = _message(context, _cardsError(context), retry: _load);
    } else if (_rows.isEmpty) {
      list = _message(context, context.tr('لا توجد كروت هنا', 'No cards here'));
    } else {
      list = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (!_failed && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _load();
          return false;
        },
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
          itemCount: _rows.length + (_loading ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            if (i >= _rows.length) return SizedBox(height: 48, child: _spinner(context));
            final c = _rows[i];
            final sub = [
              if (c.boughtAt != null) _day(context, c.boughtAt!),
              if (c.orderId != null) '${context.tr('طلب', 'Order')} \u2066#${c.orderId}\u2069',
            ].join(' · ');
            if (c.failed) return _FailedBlock(c);
            if (!c.issued) return _PendingBlock(c);
            return _HiddenCodeBlock(
              c,
              key: ValueKey('m${c.id}-${c.used}'),
              sub: sub.isEmpty ? null : sub,
              undo: _filters[_f] == 'used',
              onUsed: (u) => _used(c, u),
            );
          },
        ),
      );
    }
    return _frame(
      context,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Top(context.tr('كروتي', 'My cards')),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _Pills(
            labels: [context.tr('الكل', 'All'), context.tr('غير مستخدمة', 'Unused'), context.tr('مستخدمة', 'Used')],
            selected: _f,
            onTap: _switch,
          ),
        ),
        Expanded(child: list),
      ]),
    );
  }
}

/// A card still being issued (rare outside «بطاقاتك جاهزة»): brand + value and a small spinner.
class _PendingBlock extends StatelessWidget {
  final CardRow card;
  const _PendingBlock(this.card);
  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(p),
      child: _BrandLine(
        card,
        trailing: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: p.t, backgroundColor: p.tl)),
      ),
    );
  }
}

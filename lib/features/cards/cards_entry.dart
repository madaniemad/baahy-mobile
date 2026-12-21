// Entry points into the cards department and the order's «البطاقات» section. All hidden while the server
// says the department is off for her (`GET /cards` → enabled:false).
part of 'cards_screens.dart';

/// 1A · Home: one slim strip under the category circles; opens the department.
class CardsHomeStrip extends ConsumerWidget {
  const CardsHomeStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(cardsEnabledProvider)) return const SizedBox.shrink();
    final p = _Cp(context);
    return GestureDetector(
      onTap: () => safePush(context, '/cards'),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: _cardBox(p),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.img, borderRadius: BorderRadius.circular(12)),
            child: _Ic(_I.bolt, size: 22, color: p.i0),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('اشحن رصيدك', 'Top up your credit'), style: _t(15.5, FontWeight.w700, p.i0, h: 1.3)),
              Text(
                context.tr('ليبيانا، المدار، والإنترنت · الرمز يصلك خلال ثوانٍ',
                    'Libyana, Almadar and internet · your code in seconds'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _t(12.5, FontWeight.w400, p.i2),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          _Ic(_I.chev, size: 18, color: p.i3, mirror: true),
        ]),
      ),
    );
  }
}

/// 1B · Categories page: the last tile (Emad 21 Dec 2026). Shows the department's picture from the server
/// (`GET /cards` → tile_image, set on the category in the admin) like the other category cards; the typeset
/// icon tile until one is set or while it loads. Same frame and label as the other cards so the grid stays even.
class CardsCategoryTile extends ConsumerWidget {
  final bool isDark;
  const CardsCategoryTile({required this.isDark, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = _Cp(context);
    final img = ref.watch(cardsCatalogProvider).valueOrNull?.tileImage;
    final iconTile = Stack(children: [
      Center(child: _Ic(_I.cards, size: 54, color: p.i1, stroke: 1.6)),
      PositionedDirectional(top: 8, start: 8, child: _Tag(context.tr('فوري', 'Instant'))),
    ]);
    return GestureDetector(
      onTap: () => safePush(context, '/cards'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: img == null
                ? iconTile
                : CachedNetworkImage(
                    imageUrl: img,
                    fit: BoxFit.cover,
                    memCacheWidth: 500,
                    placeholder: (_, __) => iconTile,
                    errorWidget: (_, __, ___) => iconTile,
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            context.tr('الكروت', 'Prepaid cards'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _t(11, FontWeight.w700, p.i0, h: 1.3),
          ),
        ),
      ]),
    );
  }
}

/// 9 · Order details: the «البطاقات» section, codes hidden behind «إظهار الرمز». Nothing when the order
/// has no cards.
class OrderCardsSection extends ConsumerWidget {
  final int orderId;
  const OrderCardsSection({required this.orderId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(orderCardsProvider(orderId)).valueOrNull?.cards ?? const <CardRow>[];
    if (cards.isEmpty) return const SizedBox.shrink();
    final p = _Cp(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(context.tr('الكروت', 'Prepaid cards'), style: _t(16, FontWeight.w700, p.i0)),
        ),
        for (final (i, c) in cards.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          if (c.failed)
            _FailedBlock(c)
          else if (!c.issued)
            _PendingBlock(c)
          else
            _HiddenCodeBlock(c,
                key: ValueKey('o${c.id}-${c.used}'), onUsed: (_) => ref.invalidate(orderCardsProvider(orderId))),
        ],
      ]),
    );
  }
}

/// A line's thumbnail outside the cards screens (cart, checkout, order lists). A card shows its brand tile, as on
/// the card page (card art → colour gradient with the name → neutral), 1.58 wide, fitted in the [size] slot;
/// anything else shows [child]. [isCard] marks a card even before the catalogue has loaded; order lines carry no
/// flag, so they are matched to the catalogue by product id (studio, 17 Dec).
class CardThumbOr extends ConsumerWidget {
  final int productId;
  final String name;
  final double size;
  final bool isCard;
  final Widget child;
  const CardThumbOr(
      {required this.productId, required this.name, required this.size, required this.child, this.isCard = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brands = ref.watch(cardsCatalogProvider).valueOrNull?.brands ?? const <CardBrand>[];
    CardBrand? brand;
    for (final b in brands) {
      if (b.productId == productId) brand = b;
    }
    if (brand == null && !isCard) return child;
    brand ??= CardBrand(productId: productId, name: name, nameEn: name, art: const CardArt());
    return SizedBox(
      width: size,
      height: size,
      child: Center(child: SizedBox(width: size, child: _BrandArt(brand, compact: size < 64))),
    );
  }
}

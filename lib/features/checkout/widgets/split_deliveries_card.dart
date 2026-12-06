import 'package:flutter/material.dart';
import '../../../core/models/cart.dart';
import '../../../core/providers/cart_split_provider.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/optimized_network_image.dart';

// Cart split checkout, as on the approved board (admin-design/cart-split, Emad 2026-12-06).
// Emad's masculine «توصيل» throughout: never «توصيلة» or «دفعة» (which also means a payment).

/// Amber «changed» palette (state 3), fixed and semantic like the bank-transfer card's.
({Color bg, Color border, Color ink}) _amber(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? (bg: const Color(0xFF241A06), border: const Color(0xFF5A4410), ink: const Color(0xFFFCD34D))
        : (bg: const Color(0xFFFFFAEB), border: const Color(0xFFFEDF89), ink: const Color(0xFFB54708));

/// «منتج واحد / منتجان / 3 منتجات».
String splitItemCount(BuildContext context, int n) => context.isAr
    ? (n == 1 ? 'منتج واحد' : (n == 2 ? 'منتجان' : '$n منتجات'))
    : (n == 1 ? '1 item' : '$n items');

/// A changed amount: the old figure struck out beside the new one, highlighted. Two separate Text
/// widgets so the bidi algorithm never merges the two numbers into one.
class ChangedAmount extends StatelessWidget {
  final String old;
  final String now;
  final TextStyle? style;
  const ChangedAmount({required this.old, required this.now, this.style, super.key});

  @override
  Widget build(BuildContext context) {
    final a = _amber(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(old,
          style: TextStyle(
              fontSize: 11.5,
              color: context.col.ink3,
              decoration: TextDecoration.lineThrough,
              decorationColor: context.col.ink3)),
      const SizedBox(width: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: a.bg, borderRadius: BorderRadius.circular(4)),
        child: Text(now, style: style),
      ),
    ]);
  }
}

/// A highlighted amount with no old figure beside it (the total after a change).
class HighlightedAmount extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const HighlightedAmount({required this.text, this.style, super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: _amber(context).bg, borderRadius: BorderRadius.circular(4)),
        child: Text(text, style: style),
      );
}

/// State 3: the server refused the order because the delivery split changed (nothing placed or charged).
class SplitChangedBanner extends StatelessWidget {
  const SplitChangedBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final a = _amber(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: a.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: a.border),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Icons.info_outline_rounded, size: 17, color: a.ink),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              context.tr('تغيّر توزيع التوصيل. راجع الرسوم الجديدة ثم أكّد الطلب.',
                  'The delivery split has changed. Review the new fees, then confirm the order.'),
              style: TextStyle(fontSize: 13, height: 1.5, color: a.ink)),
        ),
      ]),
    );
  }
}

/// The checkout block «طلبك يحتاج توصيلين منفصلين» (states 1 and 2). One card per delivery with its
/// stores, thumbnails and fee, and a selection circle: all selected by default, the last selected one
/// cannot be unselected, and an unselected one dims and stays in the cart.
class SplitDeliveriesCard extends StatelessWidget {
  /// The full cart's plan: the cards always show it, whatever is selected.
  final CartSplitPlan plan;
  /// The cart lines, for thumbnails (matched by product + variation).
  final List<CartItem> items;
  /// Selection circles (not on a reorder, which orders everything).
  final bool selectable;
  /// Unselected deliveries (SplitDelivery.index).
  final Set<int> off;
  final ValueChanged<int>? onToggle;
  /// State 3: each delivery's fee before the change, by SplitDelivery.index.
  final Map<int, double> oldFees;

  const SplitDeliveriesCard({
    required this.plan,
    required this.items,
    this.selectable = false,
    this.off = const {},
    this.onToggle,
    this.oldFees = const {},
    super.key,
  });

  List<String> _imagesFor(SplitDelivery d) {
    final out = <String>[];
    for (final l in d.items) {
      for (final i in items) {
        if (i.productId == l.productId && i.variationId == l.variationId) {
          final img = i.image;
          if (img != null && img.isNotEmpty) out.add(img);
          break;
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final n = plan.deliveries.length;
    final title = n == 2
        ? context.tr('طلبك يحتاج توصيلين منفصلين', 'Your order needs two separate deliveries')
        : context.tr('طلبك يحتاج $n توصيلات منفصلة', 'Your order needs $n separate deliveries');
    final why = n == 2
        ? context.tr('متاجر المنتجات في طلبك بعيدة كثيراً عن بعضها وتحتاج توصيلين مع مندوبين منفصلين.',
            'The stores in your order are far apart, so it needs two deliveries with separate drivers.')
        : context.tr('متاجر المنتجات في طلبك بعيدة كثيراً عن بعضها وتحتاج $n توصيلات مع مندوبين منفصلين.',
            'The stores in your order are far apart, so it needs $n deliveries with separate drivers.');

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.col.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.local_shipping_outlined, size: 17, color: context.col.ink0),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: context.col.ink0)),
              ),
            ]),
            const SizedBox(height: 3),
            Text(why, style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
          ]),
        ),
        for (var i = 0; i < n; i++)
          _DeliveryPart(
            delivery: plan.deliveries[i],
            number: i + 1,
            first: i == 0,
            images: _imagesFor(plan.deliveries[i]),
            selectable: selectable,
            selected: !off.contains(plan.deliveries[i].index),
            onTap: selectable && onToggle != null ? () => onToggle!(plan.deliveries[i].index) : null,
            oldFee: oldFees[plan.deliveries[i].index],
          ),
      ]),
    );
  }
}

class _DeliveryPart extends StatelessWidget {
  final SplitDelivery delivery;
  final int number;
  final bool first;
  final List<String> images;
  final bool selectable;
  final bool selected;
  final VoidCallback? onTap;
  final double? oldFee;

  const _DeliveryPart({
    required this.delivery,
    required this.number,
    required this.first,
    required this.images,
    required this.selectable,
    required this.selected,
    this.onTap,
    this.oldFee,
  });

  @override
  Widget build(BuildContext context) {
    final d = delivery;
    final lyd = context.s.lydUnit;
    final noFee = d.fee <= 0.0001;
    // The cheaper delivery says why; never «مجاني», since free-delivery offers do not apply here.
    final note = noFee
        ? context.tr('توصيل بدون رسوم لأنه ضمن الطلب نفسه', 'No delivery fee because it is part of the same order')
        : d.reduced
            ? context.tr('توصيل مخفّض لأنه ضمن الطلب نفسه', 'Reduced delivery because it is part of the same order')
            : null;
    final dim = selectable && !selected;
    final feeStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: context.col.ink0);
    final feeText = '${fmtPrice(d.fee)} $lyd';
    final changed = oldFee != null && (oldFee! - d.fee).abs() > 0.0001;
    final stores = [
      ...d.storeNames,
      splitItemCount(context, d.itemCount),
    ].join(' · ');

    Widget faded(Widget w) => Opacity(opacity: dim ? 0.42 : 1, child: w);

    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: faded(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('توصيل طلب $number', 'Delivery $number'),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: context.col.ink0)),
            const SizedBox(height: 2),
            Text(stores, style: TextStyle(fontSize: 12.5, color: context.col.ink2)),
            if (images.isNotEmpty) ...[
              const SizedBox(height: 5),
              _Thumbs(images: images),
            ],
          ])),
        ),
        const SizedBox(width: 8),
        faded(Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          changed
              ? ChangedAmount(old: fmtPrice(oldFee!), now: feeText, style: feeStyle)
              : Text(feeText, style: feeStyle),
          Text(context.s.shippingCost, style: TextStyle(fontSize: 11.5, color: context.col.ink3)),
        ])),
      ]),
      if (dim) ...[
        const SizedBox(height: 4),
        Text(context.tr('لن يُطلب الآن، وتبقى منتجاته في السلة.',
                'Not ordered now; its items stay in your cart.'),
            style: TextStyle(fontSize: 12, color: context.col.ink2)),
      ] else if (note != null) ...[
        const SizedBox(height: 4),
        Text(note, style: const TextStyle(fontSize: 12, color: AppColors.teal700)),
      ],
    ]);

    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: first ? null : BoxDecoration(border: Border(top: BorderSide(color: context.col.border))),
      child: selectable
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 1), child: _Circle(on: selected)),
              const SizedBox(width: 10),
              Expanded(child: body),
            ])
          : body,
    );
    if (onTap == null) return content;
    return Semantics(
      checked: selected,
      button: true,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _Circle extends StatelessWidget {
  final bool on;
  const _Circle({required this.on});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? AppColors.primary : context.col.surface,
          border: Border.all(color: on ? AppColors.primary : context.col.ink3, width: 1.6),
        ),
        child: on ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
      );
}

class _Thumbs extends StatelessWidget {
  final List<String> images;
  const _Thumbs({required this.images});

  @override
  Widget build(BuildContext context) {
    const max = 3;
    final shown = images.take(max).toList();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final url in shown) ...[
        Container(
          width: 30,
          height: 30,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: context.col.border),
          ),
          child: OptimizedNetworkImage(
            url: url,
            width: 30,
            height: 30,
            fit: BoxFit.contain,
            memCacheWidth: 90,
            variantWidth: 200,
            error: Container(color: context.col.surfaceSoft),
          ),
        ),
        const SizedBox(width: 4),
      ],
      if (images.length > max)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 2),
          child: Text('+${images.length - max}', style: TextStyle(fontSize: 12, color: context.col.ink3)),
        ),
    ]);
  }
}

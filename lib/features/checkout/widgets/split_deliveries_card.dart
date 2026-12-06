import 'package:flutter/material.dart';
import '../../../core/models/cart.dart';
import '../../../core/providers/cart_split_provider.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/optimized_network_image.dart';

/// Cart split (phase 2): the checkout's deliveries when the stores are far apart. Functional
/// placeholder; the design team restyles it. Shown only when the server answered `status: split`.
class SplitDeliveriesCard extends StatelessWidget {
  final CartSplitPlan plan;
  /// The checkout's lines, for thumbnails (matched by product + variation).
  final List<CartItem> items;
  /// Cash on delivery chosen: each driver is paid his own delivery's amount.
  final bool cashOnDelivery;
  const SplitDeliveriesCard({required this.plan, required this.items, this.cashOnDelivery = false, super.key});

  String? _imageFor(SplitLine l) {
    for (final i in items) {
      if (i.productId == l.productId && (l.variationId == null || i.variationId == l.variationId)) {
        return i.image;
      }
    }
    return null;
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.col.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.local_shipping_outlined, size: 18, color: AppColors.adaptive(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(why, style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
        if (cashOnDelivery) ...[
          const SizedBox(height: 2),
          Text(context.tr('الدفع عند الاستلام: تدفع لكل مندوب مبلغ طلبه.',
                  'Cash on delivery: you pay each driver the amount of his order.'),
              style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
        ],
        for (var i = 0; i < n; i++) ...[
          Divider(height: 20, color: context.col.border),
          _DeliveryRow(
            delivery: plan.deliveries[i],
            number: i + 1,
            images: plan.deliveries[i].items.map(_imageFor).whereType<String>().toList(),
          ),
        ],
      ]),
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  final SplitDelivery delivery;
  final int number;
  final List<String> images;
  const _DeliveryRow({required this.delivery, required this.number, required this.images});

  @override
  Widget build(BuildContext context) {
    final d = delivery;
    final noFee = d.fee <= 0.0001;
    final fee = context.tr('التوصيل ${fmtPrice(d.fee)} د.ل', 'Delivery ${fmtPrice(d.fee)} LD');
    // Never «مجاني» (Emad 2026-12-06): say why this delivery costs less or nothing.
    final why = noFee
        ? context.tr('توصيل بدون رسوم لأنه ضمن الطلب نفسه',
            'No delivery fee because this delivery is part of the same order')
        : d.reduced
            ? context.tr('توصيل مخفّض لأنه ضمن الطلب نفسه',
                'Reduced delivery because this delivery is part of the same order')
            : null;
    final count = d.itemCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('توصيل طلب $number', 'Delivery $number'),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            if (d.storeNames.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(d.storeNames.join(context.isAr ? '، ' : ', '),
                  style: TextStyle(fontSize: 12.5, color: context.col.ink1)),
            ],
            const SizedBox(height: 2),
            Text(
                context.isAr
                    ? (count == 1 ? 'منتج واحد' : (count == 2 ? 'منتجان' : '$count منتجات'))
                    : (count == 1 ? '1 item' : '$count items'),
                style: TextStyle(fontSize: 12, color: context.col.ink3)),
          ]),
        ),
        const SizedBox(width: 10),
        Text(fee,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: noFee ? AppColors.success : context.col.ink0)),
      ]),
      if (why != null) ...[
        const SizedBox(height: 3),
        Text(why, style: TextStyle(fontSize: 11.5, color: context.col.ink3)),
      ],
      if (images.isNotEmpty) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: images.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: OptimizedNetworkImage(
                url: images[i],
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                memCacheWidth: 80,
                variantWidth: 200,
                error: Container(width: 40, height: 40, color: context.col.surfaceSoft),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

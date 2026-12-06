import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';

double? _numOrNull(dynamic v) {
  if (v is num) return v.toDouble();
  if (v == null) return null;
  return double.tryParse(v.toString());
}

int? _intOrNull(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}');
}

/// One order of a checkout that the cart split turned into 2+ orders.
class SplitOrderPart {
  final int? id;
  final String orderNumber;
  final int part;
  final double? total;
  final double? subtotal;
  final double? amountDue;
  final List<String> storeNames;

  const SplitOrderPart({
    this.id,
    required this.orderNumber,
    required this.part,
    this.total,
    this.subtotal,
    this.amountDue,
    this.storeNames = const [],
  });

  /// The checkout's orders from the confirmation data: `split_orders` (from the order / payment
  /// answer: `orders`, or `order_ids` + `order_numbers`) merged with `checkout_orders` (from
  /// GET /orders/{id} of delivery 1). Empty unless there are 2+ orders.
  static List<SplitOrderPart> parse(Map<String, dynamic> data) {
    final merged = <String, Map<String, dynamic>>{};
    for (final key in const ['split_orders', 'checkout_orders']) {
      final list = data[key];
      if (list is! List) continue;
      for (final o in list) {
        if (o is! Map) continue;
        final num = (o['order_number'] ?? '').toString();
        final k = num.isNotEmpty ? num : 'id:${o['id']}';
        final cur = merged.putIfAbsent(k, () => <String, dynamic>{});
        o.forEach((field, v) {
          if (v != null && cur[field] == null) cur[field.toString()] = v;
        });
      }
    }
    if (merged.length < 2) return const [];
    var i = 0;
    final parts = merged.values.map((o) {
      i++;
      final names = o['store_names'];
      return SplitOrderPart(
        id: _intOrNull(o['id']),
        orderNumber: (o['order_number'] ?? '').toString(),
        part: _intOrNull(o['checkout_part']) ?? i,
        total: _numOrNull(o['total']),
        subtotal: _numOrNull(o['subtotal']),
        amountDue: _numOrNull(o['amount_due']),
        storeNames: names is List
            ? names.map((n) => n.toString().trim()).where((n) => n.isNotEmpty).toList()
            : const [],
      );
    }).toList()
      ..sort((a, b) => a.part.compareTo(b.part));
    return parts;
  }

  /// The checkout's value (all orders), for the one Purchase event. Falls back to the order shown.
  static double sumTotal(List<SplitOrderPart> parts, Map<String, dynamic> data) {
    final known = parts.where((p) => p.total != null).toList();
    if (known.isNotEmpty) return known.fold(0.0, (s, p) => s + p.total!);
    return _numOrNull(data['total']) ?? 0;
  }

  static double? sumSubtotal(List<SplitOrderPart> parts) =>
      parts.every((p) => p.subtotal != null) ? parts.fold<double>(0.0, (s, p) => s + p.subtotal!) : null;

  /// What the whole checkout still owes (one bank transfer): the server's `amount_due`, else the
  /// orders' own figures when all are known.
  static double? checkoutAmountDue(List<SplitOrderPart> parts, Map<String, dynamic> data) {
    final whole = _numOrNull(data['split_amount_due']);
    if (whole != null) return whole;
    if (parts.every((p) => p.amountDue != null)) return parts.fold<double>(0.0, (s, p) => s + p.amountDue!);
    return null;
  }
}

/// Confirmation screen block for a checkout that became 2+ orders (masculine «توصيل», never «توصيلة» or «دفعة», which
/// also means a payment — Emad 2026-12-06): each order number with its stores and amount due, and
/// «تتبّع توصيل طلب N» to open it. Functional placeholder; the design team restyles it.
class SplitOrdersCard extends StatelessWidget {
  final List<SplitOrderPart> parts;
  /// Cash on delivery: each driver is paid his own delivery's amount.
  final bool cashOnDelivery;
  const SplitOrdersCard({required this.parts, this.cashOnDelivery = false, super.key});

  @override
  Widget build(BuildContext context) {
    final n = parts.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.col.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            n == 2
                ? context.tr('يصلك في توصيلين منفصلين، ولكل توصيل رقم طلب خاص به.',
                    'It arrives in two deliveries, each with its own order number.')
                : context.tr('يصلك في $n توصيلات منفصلة، ولكل توصيل رقم طلب خاص به.',
                    'It arrives in $n deliveries, each with its own order number.'),
            style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w700)),
        if (cashOnDelivery) ...[
          const SizedBox(height: 3),
          Text(context.tr('الدفع عند الاستلام: تدفع لكل مندوب مبلغ طلبه.',
                  'Cash on delivery: you pay each driver the amount of his order.'),
              style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
        ],
        for (final p in parts) ...[
          Divider(height: 18, color: context.col.border),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.go(p.id != null ? '/orders/${p.id}' : '/orders'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(
                          text: context.tr('توصيل طلب ${p.part}  ', 'Delivery ${p.part}  '),
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      TextSpan(
                          text: p.orderNumber.startsWith('#') ? p.orderNumber : '#${p.orderNumber}',
                          style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary)),
                    ])),
                    if (p.storeNames.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(p.storeNames.join(context.isAr ? '، ' : ', '),
                          style: TextStyle(fontSize: 12.5, color: context.col.ink1)),
                    ],
                    const SizedBox(height: 4),
                    Text(context.tr('تتبّع توصيل طلب ${p.part}', 'Track delivery ${p.part}'),
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.adaptive(context))),
                  ]),
                ),
                // That order's own amount due (the server's figure; its total when not sent).
                if ((p.amountDue ?? p.total) != null) ...[
                  const SizedBox(width: 8),
                  Text('${fmtPrice((p.amountDue ?? p.total)!)} ${context.s.lydUnit}',
                      style: const TextStyle(
                          fontFamily: 'PlusJakartaSans', fontSize: 13, fontWeight: FontWeight.w700)),
                ],
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 20, color: context.col.ink3),
              ]),
            ),
          ),
        ],
        Divider(height: 18, color: context.col.border),
        Text(context.tr('يصلك كل توصيل مع مندوب منفصل، وسنوافيك بتحديثات كل طلب.',
                'Each delivery comes with a separate driver, and we will keep you updated on each order.'),
            style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
      ]),
    );
  }
}

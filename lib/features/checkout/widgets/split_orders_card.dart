import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../orders/widgets/bank_transfer_card.dart';
import 'split_deliveries_card.dart' show splitItemCount;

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
  final double? shippingCost;
  final double walletAmount;
  /// Items in this order (from the checkout's plan; null after a payment resumed on a later open).
  final int? itemCount;
  final List<String> storeNames;

  const SplitOrderPart({
    this.id,
    required this.orderNumber,
    required this.part,
    this.total,
    this.subtotal,
    this.amountDue,
    this.shippingCost,
    this.walletAmount = 0,
    this.itemCount,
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
    final counts = data['split_item_counts'] is List ? data['split_item_counts'] as List : const [];
    var i = 0;
    final parts = merged.values.map((o) {
      i++;
      final names = o['store_names'];
      final part = _intOrNull(o['checkout_part']) ?? i;
      return SplitOrderPart(
        id: _intOrNull(o['id']),
        orderNumber: (o['order_number'] ?? '').toString(),
        part: part,
        total: _numOrNull(o['total']),
        subtotal: _numOrNull(o['subtotal']),
        amountDue: _numOrNull(o['amount_due']),
        shippingCost: _numOrNull(o['shipping_cost']),
        walletAmount: _numOrNull(o['wallet_amount']) ?? 0,
        itemCount: part >= 1 && part <= counts.length ? _intOrNull(counts[part - 1]) : null,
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

/// «تم تسجيل طلبك» for one checkout that became 2+ orders (cart split state 4, approved board
/// 2026-12-06). Emad's masculine «توصيل»: never «توصيلة» or «دفعة». No delivery day is promised.
class SplitConfirmedBody extends ConsumerWidget {
  final Map<String, dynamic> data;
  final List<SplitOrderPart> parts;
  const SplitConfirmedBody({required this.data, required this.parts, super.key});

  String _methodLabel(BuildContext context, WidgetRef ref, String id) {
    final isAr = context.isAr;
    for (final m in ref.watch(appConfigProvider).paymentMethods as List) {
      if (m.id == id) return isAr ? m.labelAr : (m.labelEn.isNotEmpty ? m.labelEn : m.labelAr);
    }
    switch (id) {
      case 'cash_on_delivery':
      case 'cash':       return isAr ? 'الدفع عند الاستلام' : 'Cash on delivery';
      case 'wallet':     return isAr ? 'المحفظة'            : 'Wallet';
      case 'lypay':      return isAr ? 'تحويل مصرفي'        : 'Bank transfer';
      case 'moamlat':    return isAr ? 'بطاقة مصرفية'       : 'Bank card';
      case 'tadawel':    return isAr ? 'تداول'              : 'Tadawel';
      case 'mobicash':   return isAr ? 'موبي كاش'           : 'Mobicash';
      case 'paypal':     return 'PayPal';
      case 'yousrpay':   return isAr ? 'يسر باي'            : 'Yousr Pay';
      case 'masrafipay': return isAr ? 'مصرفي باي'          : 'Masrafi Pay';
      case 'saharapay':  return isAr ? 'صحارى باي'          : 'Sahara Pay';
      default:           return id;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = parts.length;
    final lyd = context.s.lydUnit;
    final method = (data['payment_method'] ?? '').toString();
    final cash = method == 'cash_on_delivery' || method == 'cash';
    final wallet = parts.fold<double>(0, (s, p) => s + p.walletAmount);
    final paidBy = method == 'wallet' || wallet <= 0.0001
        ? _methodLabel(context, ref, method)
        : '${_methodLabel(context, ref, 'wallet')} + ${_methodLabel(context, ref, method)}';
    final total = SplitOrderPart.sumTotal(parts, data);
    final orderId = data['id'];
    final ink = context.col.ink2;

    Widget info(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 15, color: ink)),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.5, color: ink))),
          ]),
        );

    return Scaffold(
      backgroundColor: context.col.bg,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 54,
                    height: 54,
                    margin: const EdgeInsets.only(top: 6, bottom: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_rounded, size: 28, color: AppColors.teal700),
                  ),
                ),
                Text(context.tr('تم تسجيل طلبك', 'Your order is placed'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: context.col.ink0)),
                const SizedBox(height: 4),
                Text(
                    n == 2
                        ? context.tr('يصلك في توصيلين منفصلين، ولكل توصيل رقم طلب خاص به.',
                            'It arrives in two separate deliveries, each with its own order number.')
                        : context.tr('يصلك في $n توصيلات منفصلة، ولكل توصيل رقم طلب خاص به.',
                            'It arrives in $n separate deliveries, each with its own order number.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.5, color: ink)),
                const SizedBox(height: 12),

                // One bank transfer for the whole checkout (the receipt goes with both orders).
                if (method == 'lypay' && orderId != null) ...[
                  BankTransferCard(
                    orderId: orderId is int ? orderId : int.tryParse(orderId.toString()) ?? 0,
                    total: SplitOrderPart.checkoutAmountDue(parts, data) ?? total,
                    orderNumbers: [for (final p in parts) p.orderNumber],
                  ),
                  const SizedBox(height: 12),
                ],

                for (final p in parts) _OrderCard(part: p, lyd: lyd),
                const SizedBox(height: 4),
                info(Icons.two_wheeler_outlined,
                    context.tr('يصلك كل توصيل مع مندوب منفصل، وسنوافيك بتحديثات كل طلب.',
                        'Each delivery comes with its own driver, and we will keep you updated on each order.')),
                if (cash)
                  info(Icons.payments_outlined,
                      context.tr('الدفع عند الاستلام: تدفع لكل مندوب مبلغ طلبه.',
                          'Cash on delivery: you pay each driver the amount of his order.')),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.col.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.col.border),
                  ),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(context.tr('المدفوع', 'Paid by'), style: TextStyle(fontSize: 14, color: context.col.ink0)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(paidBy,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.col.ink0)),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(context.s.orderTotal,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.col.ink0)),
                      Text('${fmtPrice(total)} $lyd',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.col.ink0)),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(color: context.col.surface, boxShadow: AppShadows.shadowPop),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () => context.go('/orders'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.col.ink0,
                  side: BorderSide(color: context.col.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(context.tr('طلباتي', 'My orders'),
                    style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontFamilyFallback: ['Tajawal'],
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// «الطلب {number} · توصيل طلب N» with its amount due, then «{stores} · {N منتجات} · التوصيل {fee}»
/// and «تتبّع توصيل طلب N ‹», which opens that order.
class _OrderCard extends StatelessWidget {
  final SplitOrderPart part;
  final String lyd;
  const _OrderCard({required this.part, required this.lyd});

  @override
  Widget build(BuildContext context) {
    final p = part;
    final number = p.orderNumber.startsWith('#') ? p.orderNumber.substring(1) : p.orderNumber;
    final amount = p.amountDue ?? p.total;
    final details = [
      ...p.storeNames,
      if (p.itemCount != null && p.itemCount! > 0) splitItemCount(context, p.itemCount!),
      if (p.shippingCost != null)
        context.tr('التوصيل ${fmtPrice(p.shippingCost!)} $lyd', 'Delivery ${fmtPrice(p.shippingCost!)} $lyd'),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.col.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.go(p.id != null ? '/orders/${p.id}' : '/orders'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(
                    context.tr('الطلب $number · توصيل طلب ${p.part}', 'Order $number · Delivery ${p.part}'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.col.ink0)),
              ),
              if (amount != null) ...[
                const SizedBox(width: 8),
                Text('${fmtPrice(amount)} $lyd',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.col.ink0)),
              ],
            ]),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(details, style: TextStyle(fontSize: 12.5, color: context.col.ink2)),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.col.border))),
              child: Row(children: [
                Expanded(
                  child: Text(context.tr('تتبّع توصيل طلب ${p.part}', 'Track delivery ${p.part}'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.teal700)),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.teal700),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

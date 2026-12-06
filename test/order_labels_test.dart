import 'package:flutter_test/flutter_test.dart';
import 'package:baahy_customer/core/l10n/strings.dart';

void main() {
  const ar = AppStrings(true);
  const en = AppStrings(false);

  test('new backend statuses have Arabic and English labels', () {
    expect(ar.statusLabel('pending_payment'), 'بانتظار الدفع'); // label changed 2026-10-19 (42dd659)
    expect(en.statusLabel('pending_payment'), 'Awaiting payment');
    expect(ar.statusLabel('returned_to_vendor'), 'أُعيد إلى البائع');
    expect(en.statusLabel('returned_to_vendor'), 'Returned to seller');
    expect(ar.statusLabel('failed'), 'تعذّر التوصيل');
    expect(en.statusLabel('failed'), 'Delivery failed');
    expect(ar.statusLabel('partial_return'), 'تم إرجاع جزء من الطلب');
    expect(en.statusLabel('partial_return'), 'Partly returned');
  });

  test('no backend status falls back to the raw string', () {
    const backendStatuses = [
      'pending_payment',
      'pending_confirmation',
      'confirmed',
      'processing',
      'shipped',
      'out_for_delivery',
      'delivered',
      'cancelled',
      'returned',
      'returned_to_vendor',
      'failed',
      'partial_return',
      'refunded',
    ];
    for (final s in backendStatuses) {
      expect(ar.statusLabel(s), isNot(s), reason: 'ar label for $s');
      expect(en.statusLabel(s), isNot(s), reason: 'en label for $s');
    }
  });
}

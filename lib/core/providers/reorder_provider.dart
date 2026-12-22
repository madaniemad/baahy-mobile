import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/cart.dart';

class ReorderSession {
  final List<CartItem> items;
  final Map<String, dynamic>? address;
  final String? paymentMethod;

  const ReorderSession({
    required this.items,
    this.address,
    this.paymentMethod,
  });

  double get subtotal => items.fold(0.0, (s, i) => s + i.total);
}

final reorderSessionProvider = StateProvider<ReorderSession?>((ref) => null);

/// «اشترِ الآن» on a prepaid card (Emad 22 Dec 2026): checkout goes straight to payment for only these cart lines,
/// the cards just picked, never the rest of the cart. Null = checkout orders the cart as usual. Cleared wherever
/// the reorder session is; leaving checkout without ordering takes the picked cards back out of the cart.
typedef BuyNowLine = ({int productId, int? variationId, int quantity});
final buyNowLinesProvider = StateProvider<List<BuyNowLine>?>((ref) => null);

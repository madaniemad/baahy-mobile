import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/review.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../core/utils/navigation.dart';

final _reviewsProvider = FutureProvider.family<List<Review>, int>((ref, productId) async {
  final res = await ApiClient.instance.dio.get('/products/$productId/reviews',
    queryParameters: {'per_page': 50});
  return Review.parseList(res.data['data']);
});

class ReviewsScreen extends ConsumerStatefulWidget {
  final int productId;
  const ReviewsScreen({required this.productId, super.key});

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  int? _filterRating;

  void _showWriteReview() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (_) => _WriteReviewSheet(
        productId: widget.productId,
        onSubmitted: () => ref.refresh(_reviewsProvider(widget.productId)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(_reviewsProvider(widget.productId));

    return Scaffold(
      backgroundColor: context.col.surface,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showWriteReview,
        backgroundColor: context.col.ink0,
        icon: Icon(Icons.edit_outlined, color: context.col.bg, size: 18),
        label: Text(context.s.writeYourReview,
          style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontWeight: FontWeight.w700, color: context.col.bg)),
      ),
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => goBack(context),
        ),
        title: Text(context.s.reviews,
          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: reviewsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (_, __) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.wifi_off_rounded, size: 48, color: context.col.ink3),
            const SizedBox(height: 12),
            Text(context.s.loadReviewsFailed, style: TextStyle(color: context.col.ink2)),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => ref.refresh(_reviewsProvider(widget.productId)),
              child: Text(context.s.retry)),
          ]),
        ),
        data: (reviews) {
          if (reviews.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.star_border_rounded, size: 56, color: context.col.border),
                const SizedBox(height: 12),
                Text(context.s.noReviews,
                  style: TextStyle(color: context.col.ink3, fontSize: 15)),
              ]),
            );
          }

          // Compute stats
          final avg = reviews.fold(0.0, (s, r) => s + r.rating) / reviews.length;
          final counts = List.generate(5, (i) =>
            reviews.where((r) => r.rating == 5 - i).length);

          final filtered = _filterRating == null
              ? reviews
              : reviews.where((r) => r.rating == _filterRating).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Rating summary ──────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.col.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(children: [
                      Text(avg.toStringAsFixed(1),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 48, fontWeight: FontWeight.w800, height: 1)),
                      const SizedBox(height: 6),
                      RatingBarIndicator(
                        rating: avg,
                        itemSize: 18,
                        itemBuilder: (_, __) =>
                          const Icon(Icons.star_rounded, color: AppColors.gold),
                      ),
                      const SizedBox(height: 4),
                      Text(context.s.reviewCountN(reviews.length),
                        style: TextStyle(fontSize: 12, color: context.col.ink3)),
                    ]),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        children: List.generate(5, (i) {
                          final star = 5 - i;
                          final count = counts[i];
                          final pct = reviews.isEmpty ? 0.0 : count / reviews.length;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2.5),
                            child: Row(children: [
                              Text('$star',
                                style: TextStyle(fontFamily: 'PlusJakartaSans',
                                  fontSize: 12, fontWeight: FontWeight.w600, color: context.col.ink2)),
                              const SizedBox(width: 4),
                              const Icon(Icons.star_rounded, size: 12, color: AppColors.gold),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: pct,
                                    minHeight: 7,
                                    backgroundColor: context.col.border,
                                    color: AppColors.gold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(width: 22,
                                child: Text('$count',
                                  textAlign: TextAlign.end,
                                  style: TextStyle(fontFamily: 'PlusJakartaSans',
                                    fontSize: 12, color: context.col.ink3))),
                            ]),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ── Filter chips ────────────────────────────────────────
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _filterChip(context.s.all, null),
                    const SizedBox(width: 8),
                    ...List.generate(5, (i) {
                      final star = 5 - i;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: _filterChip('$star ★', star),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Review list ─────────────────────────────────────────
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Center(
                    child: Text(context.s.noReviewsForN(_filterRating ?? 0),
                      style: TextStyle(color: context.col.ink3)),
                  ),
                )
              else
                ...filtered.map((r) => _ReviewCard(review: r)),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, int? rating) {
    final isSelected = _filterRating == rating;
    return GestureDetector(
      onTap: () => setState(() => _filterRating = rating),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? context.col.ink0 : context.col.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: isSelected ? context.col.ink0 : context.col.border),
        ),
        child: Text(label,
          style: TextStyle(
            fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? context.col.bg : context.col.ink1,
          )),
      ),
    );
  }
}

const _reviewMonthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const _reviewMonthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Short localised review date ("5 Oct 2026" / "5 أكتوبر 2026"). Empty when the server string
/// cannot be parsed, so the raw text is never shown.
String _shortReviewDate(String? raw, bool isAr) {
  final d = DateTime.tryParse((raw ?? '').trim());
  if (d == null) return '';
  final l = d.isUtc ? d.toLocal() : d;
  final months = isAr ? _reviewMonthsAr : _reviewMonthsEn;
  return '${l.day} ${months[l.month - 1]} ${l.year}';
}

class _ReviewCard extends StatelessWidget {
  final Review review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    final date = _shortReviewDate(review.createdAt, context.isAr);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.col.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary.withValues(alpha: 0.2),
              child: Text(
                review.reviewerName.isNotEmpty ? review.reviewerName[0] : context.tr('؟', '?'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.primary, fontSize: 15)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(review.reviewerName.isNotEmpty ? review.reviewerName : context.tr('مجهول', 'Anonymous'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (date.isNotEmpty)
                  Text(date,
                    style: TextStyle(fontSize: 11, color: context.col.ink3)),
              ],
            )),
            Row(children: List.generate(5, (i) => Icon(
              i < review.rating ? Icons.star_rounded : Icons.star_border_rounded,
              size: 15, color: AppColors.gold))),
          ]),
          if (review.body.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(review.body,
              style: TextStyle(fontSize: 13.5, color: context.col.ink1, height: 1.6)),
          ],
          if (review.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(review.photos[i],
                    width: 72, height: 72, fit: BoxFit.cover),
                ),
              ),
            ),
          ],
          if (review.reply != null) ...[
            const SizedBox(height: 10),
            _ShopReply(review: review),
          ],
        ],
      ),
    );
  }
}

/// The shop's public answer under a review.
class _ShopReply extends StatelessWidget {
  final Review review;
  const _ShopReply({required this.review});

  @override
  Widget build(BuildContext context) {
    final date = _shortReviewDate(review.repliedAt, context.isAr);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.storefront_outlined, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(context.s.shopReply,
              style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'],
                fontSize: 12.5, fontWeight: FontWeight.w700, color: context.col.ink0)),
          ),
          if (date.isNotEmpty)
            Text(date, style: TextStyle(fontSize: 11, color: context.col.ink3)),
        ]),
        const SizedBox(height: 6),
        Text(review.reply!,
          textAlign: TextAlign.start,
          style: TextStyle(fontSize: 13, color: context.col.ink1, height: 1.5)),
      ]),
    );
  }
}

class _WriteReviewSheet extends StatefulWidget {
  final int productId;
  final VoidCallback onSubmitted;
  const _WriteReviewSheet({required this.productId, required this.onSubmitted});

  @override
  State<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends State<_WriteReviewSheet> {
  double _rating = 5;
  final _ctrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) return;
    setState(() => _loading = true);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    try {
      // Stars alone are published at once; a comment waits for review (2026-11-15). The server says which.
      final res = await ApiClient.instance.dio.post(
        '/reviews',
        data: {
          'product_id': widget.productId,
          'rating': _rating.toInt(),
          'comment': _ctrl.text.trim(),
        },
      );
      widget.onSubmitted();
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(((res.data is Map ? (isAr ? res.data['message'] : (res.data['message_en'] ?? res.data['message'])) : null) ?? context.s.reviewSent).toString()),
            backgroundColor: AppColors.success,
          ));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      // The server only lets buyers review (403 with its own message); show that, not a generic failure.
      var msg = context.s.requestFailed;
      if (e is DioException && e.response?.statusCode == 403) {
        final d = e.response?.data is Map ? e.response?.data as Map : const {};
        final m = isAr ? d['message'] : (d['message_en'] ?? d['message']);
        msg = m?.toString() ??
            context.tr('يمكنك تقييم المنتج بعد استلامه.', 'You can review this product once you have received it.');
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: context.col.border,
                borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text(context.s.writeYourReview,
            style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Center(
            child: RatingBar.builder(
              initialRating: _rating,
              minRating: 1,
              itemSize: 36,
              itemBuilder: (_, __) => const Icon(Icons.star_rounded, color: AppColors.gold),
              onRatingUpdate: (r) => setState(() => _rating = r),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            maxLines: 4,
            textDirection: Directionality.of(context),
            decoration: InputDecoration(
              hintText: context.s.shareThoughtsHint,
              hintStyle: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 13, color: context.col.ink3),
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
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _loading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.col.ink0,
                foregroundColor: context.col.bg,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _loading
                ? SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: context.col.bg, strokeWidth: 2))
                : Text(context.s.publishReview,
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

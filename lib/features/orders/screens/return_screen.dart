import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import '../../../shared/widgets/optimized_network_image.dart';
import '../../../core/api/api_client.dart';
import '../../../core/utils/delivery.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/personal_items_note.dart';
import '../../../core/models/order.dart' show parsePersonalItem;
import '../../../core/models/product.dart' show kPersonalItemNoteAr, kPersonalItemNoteEn;
import 'package:sentry_flutter/sentry_flutter.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/utils/navigation.dart';
import '../../wallet/screens/wallet_screen.dart' show showWalletTopUp;
import 'exchange_pick_screen.dart';

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0.0;
  return 0.0;
}

// Provider returns {items, shippingCost}
final _orderDataProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>(
  (ref, orderId) async {
    try {
      final res   = await ApiClient.instance.dio.get('/orders/$orderId');
      final order = res.data['data'];
      final groups = (order?['vendor_groups'] as List?) ?? [];
      final items  = <Map<String, dynamic>>[];
      for (final g in groups) {
        items.addAll(((g['items'] as List?) ?? []).map((i) => Map<String, dynamic>.from(i)));
      }
      // Personal items (order_items.personal_item, 2026-11-19): only then is the server's reason list
      // read, for its personal_ok flags and the two fault reasons. Without one nothing changes.
      List<_ReturnReason>? serverReasons;
      if (items.any((i) => parsePersonalItem(i['personal_item']) == true)) {
        try {
          final r = await ApiClient.instance.dio.get('/returns/reasons');
          serverReasons = _ReturnReason.parseList(r.data is Map ? r.data['data'] : null);
        } catch (e, st) {
          // The local list below carries the same flags; the server re-checks on submit anyway.
          Sentry.captureException(e, stackTrace: st);
        }
      }
      return {
        'items':            items,
        'reasons':          serverReasons,
        'shipping_cost':    _d(order?['shipping_cost']),
        // shipping_rates.exchange_allowed for the delivery city — on for Tripoli and Benghazi.
        // The server re-checks it, so this only decides what we offer.
        'exchange_allowed': order?['exchange_allowed'] == true,
      };
    } catch (e, st) {
      debugPrint('[ReturnScreen] _orderDataProvider error for order $orderId: $e');
      Sentry.captureException(e, stackTrace: st);
      rethrow;
    }
  });

// Reason key definitions.
//
// Mirrors ReturnRequest::REASONS on the backend, which validates reason_key against exactly
// these. The list is hardcoded rather than fetched from /returns/reasons, so a reason added on
// the server does not reach anyone until this app ships.
//
// isFree only decides whether a fee is previewed — it is never rendered next to a reason. The
// customer says why they are returning something; whether it costs them is the team's call
// after review, and quoting it here would pre-empt an answer an admin can still change.
//
// personalOk mirrors ReturnPolicy::PERSONAL_REASONS: the only reasons a personal item (order line
// personal_item == true, 2026-11-19) may be returned for. 'damaged' and 'expired' exist for those
// items and are offered only on an order that has one, so every other order sees the same six.
class _ReturnReason {
  final String key;
  final String labelAr;
  final String labelEn;
  final bool isFree;
  final bool personalOk;
  const _ReturnReason(this.key, this.labelAr, this.labelEn, this.isFree, {this.personalOk = false});

  /// GET /returns/reasons → rows {key, label_ar, label_en, personal_ok}. The fee class is not public,
  /// so it comes from the local list (unknown key = paid). Null when the answer is unusable.
  static List<_ReturnReason>? parseList(dynamic raw) {
    if (raw is! List) return null;
    final out = <_ReturnReason>[];
    for (final r in raw) {
      if (r is! Map) continue;
      final key = r['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final local = _kAllReasons.where((l) => l.key == key).firstOrNull;
      final ar = r['label_ar']?.toString().trim() ?? '';
      final en = r['label_en']?.toString().trim() ?? '';
      out.add(_ReturnReason(
        key,
        ar.isNotEmpty ? ar : (local?.labelAr ?? key),
        en.isNotEmpty ? en : (local?.labelEn ?? key),
        local?.isFree ?? false,
        personalOk: r['personal_ok'] == true || r['personal_ok'] == 1,
      ));
    }
    return out.isEmpty ? null : out;
  }
}

const _kAllReasons = [
  _ReturnReason('wrong_item',       'استلمت منتجاً خاطئاً',        'Received the wrong item',        true,  personalOk: true),
  _ReturnReason('not_as_described', 'المنتج لا يطابق الوصف',       'Does not match the description', true,  personalOk: true),
  _ReturnReason('size_doesnt_fit',  'المقاس غير مناسب',            'Size does not fit',              false),
  _ReturnReason('changed_mind',     'غيّرت رأيي',                  'Changed my mind',                false),
  _ReturnReason('quality_issue',    'مشكلة في الجودة',             'Quality issue',                  false, personalOk: true),
  _ReturnReason('damaged',          'وصل تالفاً أو به عيب',         'Arrived damaged or defective',   true,  personalOk: true),
  _ReturnReason('expired',          'منتهي الصلاحية',              'Expired',                        true,  personalOk: true),
  _ReturnReason('other',            'سبب آخر',                     'Other reason',                   false),
];

/// Reasons that exist only for personal items: hidden on every other order.
const _kPersonalOnlyKeys = {'damaged', 'expired'};

final _kReasons = _kAllReasons.where((r) => !_kPersonalOnlyKeys.contains(r.key)).toList();

class ReturnScreen extends ConsumerStatefulWidget {
  final int orderId;
  final DateTime? returnDeadline;
  const ReturnScreen({required this.orderId, this.returnDeadline, super.key});

  @override
  ConsumerState<ReturnScreen> createState() => _ReturnScreenState();
}

class _ReturnScreenState extends ConsumerState<ReturnScreen> {
  int _step = 0;
  // item_id → qty (0 = not selected)
  final Map<int, int> _selected = {};
  String? _reasonKey;
  // What she wants out of this, asked separately from why. Reason and resolution are
  // orthogonal: 'the size is wrong' and 'I want a bigger one' are both true at once.
  String _resolution = 'refund';
  bool _exchangeAllowed = false;
  // She chooses how she is paid (Emad, 2026-10-21): wallet credit or bank transfer. The account
  // is asked for only for a transfer; an exchange needs none.
  String _refundMethod = 'wallet';
  final _bankNameCtrl = TextEditingController();
  final _accountNameCtrl = TextEditingController();
  final _accountNumberCtrl = TextEditingController();

  bool get _wantsTransfer => _resolution == 'refund' && _refundMethod == 'bank_transfer';
  bool get _bankDetailsMissing => _wantsTransfer &&
      (_bankNameCtrl.text.trim().isEmpty ||
       _accountNameCtrl.text.trim().isEmpty ||
       _accountNumberCtrl.text.trim().isEmpty);
  final _notesCtrl = TextEditingController();
  final List<XFile> _images = [];
  bool _loading = false;

  // What she will get back, before she sends it (Emad, 2026-10-21): POST /returns/quote runs the
  // server's own refund arithmetic for the selected items and reason. Sending the request with it
  // shown (quote_shown) is her yes to the amount — approval only asks again if it later drops.
  Map<String, dynamic>? _quote;
  bool _quoting = false;
  int _quoteSeq = 0;

  Future<void> _fetchQuote() async {
    final items = _selected.entries
        .where((e) => e.value > 0)
        .map((e) => {'order_item_id': e.key, 'qty_returned': e.value})
        .toList();
    if (items.isEmpty) return;
    final seq = ++_quoteSeq;
    setState(() => _quoting = true);
    try {
      final res = await ApiClient.instance.dio.post('/returns/quote', data: {
        'order_id':   widget.orderId,
        'reason_key': _reasonKey,
        'resolution': _exchangeAllowed ? _resolution : 'refund',
        // Reward credit never goes to a bank, so the split depends on how she is paid.
        'refund_method': _refundMethod,
        'items':      items,
      });
      if (!mounted || seq != _quoteSeq) return;
      setState(() { _quote = Map<String, dynamic>.from(res.data['data'] as Map); _quoting = false; });
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      if (mounted && seq == _quoteSeq) setState(() { _quote = null; _quoting = false; });
    }
  }

  // «اختر البديل» (Emad 30 Dec 2026): with «استبدال» she picks the replacement for each line here, sees what it
  // costs against what she paid (POST /returns/exchange-quote), and how she pays a difference. On send the server
  // places the replacement order at once: no staff review.
  final Map<int, ExchangePickResult> _picks = {};
  Map<String, dynamic>? _exQuote;
  bool _exQuoting = false;
  String? _exError;
  int _exSeq = 0;
  String _exPay = 'cash_on_delivery'; // preselected (Emad 30 Dec 2026, rule 6)
  Map<String, dynamic>? _exDone; // what the server said after sending, for the done screen
  String? _exPaidBy; // the online method the difference was paid with
  double _exDue = 0, _exToWallet = 0;

  bool get _isExchange => _exchangeAllowed && _resolution == 'exchange' && !_personalSelected;

  List<Map<String, dynamic>> get _selectedLines =>
      _items.where((i) => (_selected[i['id'] as int? ?? 0] ?? 0) > 0).toList();

  bool get _allPicked => _selectedLines.isNotEmpty && _selectedLines.every((i) => _picks.containsKey(i['id'] as int? ?? 0));

  /// What she paid for a line, from the server's quote (coupons and discounts spread over the order); null until
  /// there is one: the list price would overstate it.
  double? _paidFor(Map<String, dynamic> item) {
    final id = item['id'] as int? ?? 0;
    final row = ((_exQuote?['rows'] as List?) ?? const []).cast<Map>().where((r) => r['order_item_id'] == id).firstOrNull;
    return row == null ? null : _d(row['paid']);
  }

  Future<void> _fetchExQuote() async {
    final seq = ++_exSeq;
    if (!_isExchange || _reasonKey == null || !_allPicked) {
      setState(() { _exQuote = null; _exError = null; _exQuoting = false; });
      return;
    }
    setState(() { _exQuoting = true; _exError = null; });
    try {
      final res = await ApiClient.instance.dio.post('/returns/exchange-quote', data: {
        'order_id': widget.orderId,
        'reason_key': _reasonKey,
        'items': [
          for (final i in _selectedLines)
            {
              'order_item_id': i['id'],
              'qty_returned': _selected[i['id'] as int? ?? 0],
              'product_id': _picks[i['id'] as int? ?? 0]!.product.id,
              'variation_id': _picks[i['id'] as int? ?? 0]!.variation?.id,
            }
        ],
      });
      if (!mounted || seq != _exSeq) return;
      setState(() { _exQuote = Map<String, dynamic>.from(res.data['data'] as Map); _exQuoting = false; });
    } catch (e, st) {
      if (!mounted || seq != _exSeq) return;
      String? msg;
      if (e is DioException && e.response?.data is Map) msg = (e.response!.data as Map)['message']?.toString();
      if (msg == null) Sentry.captureException(e, stackTrace: st);
      setState(() { _exQuote = null; _exQuoting = false; _exError = msg ?? (context.isAr ? 'حدث خطأ، حاول مجدداً' : 'Error, please try again'); });
    }
  }

  Future<void> _openPick(Map<String, dynamic> item) async {
    final id = item['id'] as int? ?? 0;
    final name = (context.isAr && (item['product_name_ar']?.toString().isNotEmpty ?? false))
        ? item['product_name_ar'].toString()
        : (item['product_name'] ?? item['name'] ?? '').toString().split('\n').first;
    final r = await safePush<ExchangePickResult>(context, '/returns/exchange-pick',
        extra: ExchangePickArgs(
          categoryId: (item['category_id'] as num?)?.toInt(),
          returnedName: name,
          returnedLabel: item['variation_label']?.toString(),
          paid: _paidFor(item),
        ));
    if (r == null || !mounted) return;
    setState(() => _picks[id] = r);
    _fetchExQuote();
  }

  String _m(double n) => '${fmtPrice(n)} ${context.s.lydUnit}';

  /// Board 01: one row per returned line. Not chosen = the dashed «اختر البديل» row; chosen = «البديل» · «تغيير».
  Widget _exchangePicks() {
    final s = context.s;
    final col = context.col;
    TextStyle st(double size, FontWeight w, Color c) =>
        TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c, height: 1.4);
    return Column(children: [
      for (final item in _selectedLines) () {
        final id = item['id'] as int? ?? 0;
        final p = _picks[id];
        if (p == null) {
          return GestureDetector(
            onTap: () => _openPick(item),
            child: CustomPaint(
              painter: _DashedBorder(color: AppColors.primary),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.exPickTitle, style: st(14.5, FontWeight.w800, col.ink0)),
                      const SizedBox(height: 2),
                      Text(s.exPickSub(_paidFor(item) == null ? null : fmtPrice(_paidFor(item)!)), style: st(12, FontWeight.w500, col.ink2)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
                    child: Text(s.exPickTitle, style: st(12.5, FontWeight.w800, Colors.white)),
                  ),
                ]),
              ),
            ),
          );
        }
        final img = p.image;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: col.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: col.border),
          ),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 52, height: 52,
                child: img != null
                    ? OptimizedNetworkImage(url: img, fit: BoxFit.cover, memCacheWidth: 120, variantWidth: 400)
                    : Container(color: col.surfaceSoft),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.exReplacement, style: st(11.5, FontWeight.w600, col.ink3)),
                Text(context.isAr && p.product.nameAr.isNotEmpty ? p.product.nameAr : p.product.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: st(13.5, FontWeight.w700, col.ink0)),
                Text([if (p.optionLabel.isNotEmpty) '\u2067${p.optionLabel}\u2069', '\u2067${_m(p.unitPrice)}\u2069'].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: st(12, FontWeight.w500, col.ink2)),
              ]),
            ),
            TextButton(
              onPressed: () => _openPick(item),
              child: Text(s.exChange, style: st(13, FontWeight.w700, AppColors.teal700)),
            ),
          ]),
        );
      }(),
    ]);
  }

  /// Boards 04–07: what goes back, what comes, the trip fee, and the difference (to pay, none, or to her wallet).
  Widget? _exchangeSummary() {
    if (!_allPicked || _reasonKey == null) return null;
    final s = context.s;
    final col = context.col;
    TextStyle st(double size, FontWeight w, Color c) =>
        TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c, height: 1.4);
    if (_exError != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
        ),
        child: Text(_exError!, style: st(13, FontWeight.w600, AppColors.danger)),
      );
    }
    final q = _exQuote;
    if (q == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final rows = ((q['rows'] as List?) ?? const []).cast<Map>();
    final fee = _d(q['fee']);
    final due = _d(q['due']);
    final toWallet = _d(q['to_wallet']);
    Widget line(String title, String sub, String amount, {Color? amountColor, String? note}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: st(13.5, FontWeight.w700, col.ink0)),
                if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: st(12, FontWeight.w500, col.ink2)),
                if (note != null) Text(note, style: st(11.5, FontWeight.w500, col.ink3)),
              ]),
            ),
            const SizedBox(width: 10),
            Text(amount, style: st(13.5, FontWeight.w700, amountColor ?? col.ink0)),
          ]),
        );
    return AnimatedOpacity(
      opacity: _exQuoting ? 0.5 : 1,
      duration: const Duration(milliseconds: 150),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.6)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.exSummaryTitle, style: st(14.5, FontWeight.w800, col.ink0)),
            const SizedBox(height: 10),
            for (final r in rows) ...[
              line(s.exGoesBack, '${r['returned_name'] ?? ''}${(r['qty'] ?? 1) > 1 ? ' ×${r['qty']}' : ''}',
                  '− ${_m(_d(r['paid']))}', note: s.exReturnedValue),
              line(s.exYouGet, [r['name'] ?? '', if ((r['label'] ?? '').toString().isNotEmpty) r['label']].join(' · '),
                  _m(_d(r['total'])), note: s.exTodayPrice),
            ],
            if (fee > 0)
              line(s.exTripFee, '', _m(fee), note: s.exTripFeeNote)
            else
              line(s.exTripFee, '', s.exNoFee, note: _reasonKey == 'wrong_item' ? s.exNoFeeWrong : s.exNoFeeOurs),
            Divider(height: 14, color: AppColors.primary.withValues(alpha: 0.35)),
            if (due > 0)
              Row(children: [
                Expanded(child: Text(s.exDueTitle, style: st(14, FontWeight.w800, col.ink0))),
                Text(_m(due), style: st(15, FontWeight.w800, col.ink0)),
              ])
            else if (toWallet > 0) ...[
              Row(children: [
                Expanded(child: Text(s.exToWallet, style: st(14, FontWeight.w800, col.ink0))),
                Text(_m(toWallet), style: st(15, FontWeight.w800, col.ink0)),
              ]),
              Text(s.exToWalletSub, style: st(11.5, FontWeight.w500, col.ink3)),
            ] else
              Row(children: [
                const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.exNoDiff, style: st(14, FontWeight.w800, col.ink0)),
                    Text(s.exNoDiffSub, style: st(12, FontWeight.w500, col.ink2)),
                  ]),
                ),
              ]),
          ]),
        ),
        if (due > 0) ...[
          const SizedBox(height: 16),
          Text(s.exPayHow, style: st(15, FontWeight.w700, col.ink0)),
          const SizedBox(height: 10),
          _ExPayCards(
            selected: _exPay,
            due: due,
            walletBalance: _d(q['wallet_balance']),
            onChanged: (m) => setState(() => _exPay = m),
            onTopUp: () => safePush(context, '/wallet').then((_) { if (mounted) _fetchExQuote(); }),
          ),
        ],
      ]),
    );
  }

  String? _exCaption() {
    final q = _exQuote;
    if (q == null || !_allPicked) return null;
    final due = _d(q['due']);
    if (due <= 0) return null;
    if (_exPay == 'cash_on_delivery') return context.s.exPayCod(fmtPrice(due));
    if (_exPay == 'wallet') return context.s.exPayWallet(fmtPrice(due));
    return context.s.exPayOnline;
  }

  String _exButton() {
    final q = _exQuote;
    final due = q == null ? 0.0 : _d(q['due']);
    if (due > 0 && _exPay != 'cash_on_delivery' && _exPay != 'wallet') return context.s.exPayButton(fmtPrice(due));
    return context.s.exSend;
  }

  // Populated from order data
  double _shippingCost = 0.0;
  List<Map<String, dynamic>> _items = [];
  List<_ReturnReason>? _serverReasons;

  bool _isPersonal(Map<String, dynamic> item) => parsePersonalItem(item['personal_item']) == true;

  /// The order has a personal line: the full list (server's when it answered) with its flags.
  bool get _orderHasPersonal => _items.any(_isPersonal);

  /// A personal line is among the selected ones: only fault reasons, no exchange.
  bool get _personalSelected => _items.any((i) => _isPersonal(i) && (_selected[i['id'] as int? ?? 0] ?? 0) > 0);

  List<_ReturnReason> get _reasons =>
      !_orderHasPersonal ? _kReasons : (_serverReasons ?? _kAllReasons);

  bool _reasonAllowed(String key) =>
      !_personalSelected || (_reasons.where((r) => r.key == key).firstOrNull?.personalOk ?? false);

  /// Drop a reason or an exchange a personal line cannot have (the selection changed on step 1's way in).
  void _applyPersonalRule() {
    if (!_personalSelected) return;
    if (_reasonKey != null && !_reasonAllowed(_reasonKey!)) _reasonKey = null;
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountNameCtrl.dispose();
    _accountNumberCtrl.dispose();
    super.dispose();
  }

  double get _itemsValue {
    double total = 0;
    for (final item in _items) {
      final id  = item['id'] as int? ?? 0;
      final qty = _selected[id] ?? 0;
      if (qty > 0) {
        total += _d(item['price']) * qty;
      }
    }
    return total;
  }

  bool get _isFreeReturn =>
      _reasonKey != null && _kAllReasons.firstWhere(
        (r) => r.key == _reasonKey,
        orElse: () => const _ReturnReason('_unknown', '', '', true),
      ).isFree;

  double get _collectionFee => _isFreeReturn ? 0.0 : _shippingCost;
  double get _netRefund     => (_itemsValue - _collectionFee).clamp(0, double.infinity);
  bool   get _isBlocked     => _quote != null
      ? (_quote!['blocked'] == true || _bankDetailsMissing)
      : ((!_isFreeReturn && _itemsValue > 0 && _itemsValue <= _collectionFee) || _bankDetailsMissing);

  void _toggleSelectAll() {
    final returnable = _items.where((item) {
      final maxQty = math.max(0, (item['quantity'] as int? ?? 1) - (item['returned_qty'] as int? ?? 0));
      return maxQty > 0;
    }).toList();
    final allSelected = returnable.isNotEmpty &&
        returnable.every((item) => (_selected[item['id'] as int? ?? 0] ?? 0) > 0);
    setState(() {
      for (final item in returnable) {
        _selected[item['id'] as int? ?? 0] = allSelected ? 0 : 1;
      }
    });
  }

  Future<void> _submit() async {
    if (_reasonKey == null) return;
    if (_isBlocked) return;
    if (_personalSelected && !_reasonAllowed(_reasonKey!)) return;
    if (widget.returnDeadline != null && DateTime.now().isAfter(widget.returnDeadline!)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          context.isAr ? 'انتهت فترة الإرجاع المسموح بها لهذا الطلب' : 'Return period has expired',
          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))));
      return;
    }
    final items = _selected.entries
        .where((e) => e.value > 0)
        .map((e) => {'order_item_id': e.key, 'qty_returned': e.value})
        .toList();
    if (items.isEmpty) return;
    if (_isExchange) return _submitExchange(items);
    setState(() => _loading = true);
    try {
      final formData = FormData();
      formData.fields.add(MapEntry('order_id', widget.orderId.toString()));
      formData.fields.add(MapEntry('reason_key', _reasonKey!));
      formData.fields.add(MapEntry('resolution', _exchangeAllowed ? _resolution : 'refund'));
      formData.fields.add(MapEntry('refund_method', _wantsTransfer ? 'bank_transfer' : 'wallet'));
      // She saw the breakdown: approval will not ask her again unless the amount drops.
      if (_quote != null && _quote!['exchange'] != true && !_quoting) {
        formData.fields.add(const MapEntry('quote_shown', '1'));
      }
      if (_wantsTransfer) {
        formData.fields.add(MapEntry('refund_bank_name', _bankNameCtrl.text.trim()));
        formData.fields.add(MapEntry('refund_account_name', _accountNameCtrl.text.trim()));
        formData.fields.add(MapEntry('refund_account_number', _accountNumberCtrl.text.trim()));
      }
      formData.fields.add(MapEntry('description', _notesCtrl.text.trim()));
      for (var i = 0; i < items.length; i++) {
        formData.fields.add(MapEntry('items[$i][order_item_id]', items[i]['order_item_id'].toString()));
        formData.fields.add(MapEntry('items[$i][qty_returned]', items[i]['qty_returned'].toString()));
      }
      if (_images.isNotEmpty) {
        final files = await Future.wait(_images.map((f) async =>
            MultipartFile.fromFile(f.path, filename: f.name)));
        for (final f in files) {
          formData.files.add(MapEntry('images[]', f));
        }
      }
      await ApiClient.instance.dio.post('/returns', data: formData);
      if (mounted) setState(() { _loading = false; _step = 2; });
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      if (!mounted) return;
      String msg = context.isAr ? 'حدث خطأ، حاول مجدداً' : 'Error, please try again';
      // Extract Arabic error message from API if available
      if (e is DioException) {
        final body = e.response?.data;
        if (body is Map) {
          // message is Arabic; the personal-item refusal (code personal_item) also sends message_en.
          final ar = body['message'];
          final en = body['message_en'];
          final apiMsg = (!context.isAr && en is String && en.isNotEmpty) ? en : (ar is String ? ar : null);
          if (apiMsg != null && apiMsg.isNotEmpty) msg = apiMsg;
        }
      }
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg, style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))));
    }
  }

  /// The exchange with her replacement (board 04–08). Online: the difference is paid first as a wallet top-up of that
  /// amount, then the exchange is sent paid from the wallet; nothing is created if she gives up on the payment. A bank
  /// transfer is not instant: the exchange is saved first and the server sends it when the transfer is credited.
  Future<void> _submitExchange(List<Map<String, dynamic>> items) async {
    final q = _exQuote;
    if (!_allPicked || q == null || _exQuoting) return;
    final due = _d(q['due']);
    var pay = due > 0 ? _exPay : 'cash_on_delivery';
    final s = context.s;
    void snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(m, style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))));
    if (pay == 'wallet' && _d(q['wallet_balance']) + 0.004 < due) {
      snack(s.exWalletShort);
      return;
    }
    final minTopup = ref.read(appConfigProvider).minWalletTopup;
    // Whole dinars (the top-up field takes digits only); a few dirhams over stay in her wallet.
    final topUp = (due < minTopup ? minTopup : due).ceilToDouble();
    String? paidBy;
    if (due > 0 && pay != 'cash_on_delivery' && pay != 'wallet' && pay != 'lypay') {
      final r = await showWalletTopUp(context, amount: topUp, method: pay);
      if (r == null || !mounted) return;
      paidBy = pay;
      // Paid: sent at once from the wallet. Not confirmed yet: saved as waiting, sent when the money lands.
      if (r == 'paid') pay = 'wallet';
    }
    setState(() => _loading = true);
    try {
      final formData = FormData();
      formData.fields.add(MapEntry('order_id', widget.orderId.toString()));
      formData.fields.add(MapEntry('reason_key', _reasonKey!));
      formData.fields.add(const MapEntry('resolution', 'exchange'));
      formData.fields.add(MapEntry('description', _notesCtrl.text.trim()));
      for (var i = 0; i < items.length; i++) {
        final id = items[i]['order_item_id'] as int;
        formData.fields.add(MapEntry('items[$i][order_item_id]', '$id'));
        formData.fields.add(MapEntry('items[$i][qty_returned]', items[i]['qty_returned'].toString()));
        final p = _picks[id]!;
        formData.fields.add(MapEntry('exchange_items[$i][order_item_id]', '$id'));
        formData.fields.add(MapEntry('exchange_items[$i][product_id]', '${p.product.id}'));
        if (p.variation != null) formData.fields.add(MapEntry('exchange_items[$i][variation_id]', '${p.variation!.id}'));
      }
      formData.fields.add(MapEntry('exchange_pay', pay));
      if (_images.isNotEmpty) {
        final files = await Future.wait(_images.map((f) async => MultipartFile.fromFile(f.path, filename: f.name)));
        for (final f in files) {
          formData.files.add(MapEntry('images[]', f));
        }
      }
      final res = await ApiClient.instance.dio.post('/returns', data: formData);
      var state = (res.data is Map && res.data['exchange'] is Map) ? Map<String, dynamic>.from(res.data['exchange'] as Map) : null;
      final rid = (res.data is Map && res.data['data'] is Map) ? (res.data['data'] as Map)['id'] : null;
      // A bank transfer: show its details now; the server sends the exchange once it is credited.
      if (pay == 'lypay' && state?['placed'] != true && rid != null && mounted) {
        await showWalletTopUp(context, amount: topUp, method: 'lypay');
        try {
          final r2 = await ApiClient.instance.dio.post('/returns/$rid/exchange-place');
          state = Map<String, dynamic>.from((r2.data as Map)['data'] as Map);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _exDone = state ?? {'placed': false};
        _exPaidBy = paidBy;
        _exDue = due;
        _exToWallet = _d(q['to_wallet']);
        _step = 2;
      });
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
      if (!mounted) return;
      String msg = context.isAr ? 'حدث خطأ، حاول مجدداً' : 'Error, please try again';
      if (e is DioException && e.response?.data is Map) {
        final m = (e.response!.data as Map)['message'];
        if (m is String && m.isNotEmpty) msg = m;
      }
      setState(() => _loading = false);
      // Her online payment is safe in her wallet whatever happened to the exchange.
      snack(paidBy != null ? '$msg ${s.exPaidToWallet}' : msg);
      if (e is DioException && (e.response?.data is Map) && (e.response!.data as Map)['code'] == 'exchange_pick') _fetchExQuote();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step < 2,
      child: Scaffold(
      backgroundColor: context.col.surface,
      appBar: AppBar(
        backgroundColor: context.col.surface, elevation: 0,
        leading: _step < 2
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              color: context.col.ink0,
              onPressed: () => _step == 0
                  ? Navigator.of(context).pop()
                  : setState(() => _step--))
          : const SizedBox.shrink(),
        title: Text(
          context.isAr
            ? ['اختر المنتجات', 'التفاصيل', 'تم الإرسال'][_step]
            : ['Select Items', 'Details', 'Done'][_step],
          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          if (_step < 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Row(children: List.generate(2, (i) {
                final done   = _step > i;
                final active = _step == i;
                return Expanded(
                  child: Row(children: [
                    Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done || active ? context.col.ink0 : context.col.surfaceSoft,
                      ),
                      child: Center(
                        child: done
                          ? Icon(Icons.check, size: 14, color: context.col.bg)
                          : Text('${i + 1}',
                              style: TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontWeight: FontWeight.w800, fontSize: 12,
                                color: active ? context.col.bg : context.col.ink3)),
                      ),
                    ),
                    if (i < 1)
                      Expanded(child: Container(height: 2,
                        color: _step > 0 ? context.col.ink0 : context.col.border)),
                  ]),
                );
              })),
            ),

          if (widget.returnDeadline != null && _step < 2) ...[
            const SizedBox(height: 8),
            _ReturnPolicyBanner(deadline: widget.returnDeadline!, exchange: _isExchange && _step == 1),
          ],
          const SizedBox(height: 16),
          Expanded(child: _buildStep()),
        ],
      ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _StepItems(
          orderId: widget.orderId,
          selected: _selected,
          onToggle: (id, qty) => setState(() => _selected[id] = qty),
          onLoaded: (items, shippingCost, exchangeAllowed, reasons) {
            _items           = items;
            _shippingCost    = shippingCost;
            _exchangeAllowed = exchangeAllowed;
            _serverReasons   = reasons;
          },
          onSelectAll: _toggleSelectAll,
          onNext: () {
            if (_selected.values.any((v) => v > 0)) {
              setState(() { _applyPersonalRule(); _step = 1; });
              _fetchQuote();
            }
          },
        );
      case 1:
        return _StepReason(
          reasonKey:       _reasonKey,
          notesCtrl:       _notesCtrl,
          images:          _images,
          loading:         _loading,
          itemsValue:      _itemsValue,
          collectionFee:   _collectionFee,
          netRefund:       _netRefund,
          isFree:          _isFreeReturn,
          isBlocked:       _isBlocked,
          resolution:      _resolution,
          exchangeAllowed: _exchangeAllowed,
          reasons:         _reasons,
          personalSelected: _personalSelected,
          quote:           _quote,
          quoting:         _quoting,
          refundMethod:    _refundMethod,
          onRefundMethodChanged: (m) { setState(() => _refundMethod = m); _fetchQuote(); },
          bankNameCtrl:    _bankNameCtrl,
          accountNameCtrl: _accountNameCtrl,
          accountNumberCtrl: _accountNumberCtrl,
          // The submit button is gated on the bank fields being filled, and those live in
          // controllers, so the parent has to rebuild as she types for the gate to lift.
          onBankDetailsChanged: () => setState(() {}),
          onResolutionChanged: (r) { setState(() => _resolution = r); _fetchQuote(); _fetchExQuote(); },
          onReasonChanged: (k) { setState(() => _reasonKey = k); _fetchQuote(); _fetchExQuote(); },
          isExchange:      _isExchange,
          exchangePicks:   _isExchange ? _exchangePicks() : null,
          exchangeSummary: _isExchange ? _exchangeSummary() : null,
          exchangeReady:   _isExchange && _allPicked && _exQuote != null && !_exQuoting,
          exchangeCaption: _isExchange ? _exCaption() : null,
          exchangeButton:  _isExchange ? _exButton() : null,
          onImagesChanged: (imgs) => setState(() {
            _images.clear();
            _images.addAll(imgs);
          }),
          onSubmit: _submit,
        );
      default:
        if (_exDone != null) {
          return _ExchangeDone(
            state: _exDone!,
            lines: [
              for (final i in _selectedLines)
                (i['variation_label']?.toString() ?? '', _picks[i['id'] as int? ?? 0]?.optionLabel ?? ''),
            ],
            due: _exDue,
            toWallet: _exToWallet,
            paidBy: _exPaidBy,
          );
        }
        return const _StepDone();
    }
  }
}

// ── Return policy banner ──────────────────────────────────────────────────────

class _ReturnPolicyBanner extends StatelessWidget {
  final DateTime deadline;
  /// «استبدال» ticked: the same deadline, worded for an exchange (Emad 30 Dec 2026).
  final bool exchange;
  const _ReturnPolicyBanner({required this.deadline, this.exchange = false});

  @override
  Widget build(BuildContext context) {
    // Strip time so June 15 → June 20 = exactly 5, regardless of hour
    final today       = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final deadlineDay = DateTime(deadline.year, deadline.month, deadline.day);
    final daysLeft    = deadlineDay.difference(today).inDays;

    final color = daysLeft <= 2 ? AppColors.danger : AppColors.primary;
    final dateStr = '${deadline.day}/${deadline.month}/${deadline.year}';
    final String label;
    if (exchange) {
      label = daysLeft <= 0
          ? context.s.exPolicyLast(dateStr)
          : context.s.exPolicyLeft(dayCountLabel(daysLeft, context.isAr), dateStr);
    } else if (daysLeft <= 0) {
      label = context.isAr ? 'آخر يوم للإرجاع — ينتهي $dateStr' : 'Last day to return — expires $dateStr';
    } else {
      label = context.isAr
        ? 'متبقٍ ${dayCountLabel(daysLeft, true)} للإرجاع — ينتهي $dateStr'
        : '${dayCountLabel(daysLeft, false)} left to return — deadline $dateStr';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Icon(daysLeft <= 2 ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
          size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
            style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 12, fontWeight: FontWeight.w600,
              color: color)),
        ),
      ]),
    );
  }
}

// ── Step 1: Select items ──────────────────────────────────────────────────────

class _StepItems extends ConsumerWidget {
  final int orderId;
  final Map<int, int> selected;
  final void Function(int id, int qty) onToggle;
  final void Function(List<Map<String, dynamic>> items, double shippingCost, bool exchangeAllowed,
      List<_ReturnReason>? reasons) onLoaded;
  final VoidCallback onSelectAll;
  final VoidCallback onNext;
  const _StepItems({required this.orderId, required this.selected,
    required this.onToggle, required this.onLoaded,
    required this.onSelectAll, required this.onNext});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(_orderDataProvider(orderId));

    return dataAsync.when(
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (_, __) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 40, color: context.col.ink3),
              const SizedBox(height: 12),
              Text(
                context.isAr ? 'فشل تحميل المنتجات' : 'Failed to load items',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], color: context.col.ink2)),
              const SizedBox(height: 4),
              Text(
                context.isAr ? 'تحقق من اتصالك وحاول مجدداً' : 'Check your connection and try again',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 12, color: context.col.ink3)),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref.invalidate(_orderDataProvider(orderId)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.isAr ? 'إعادة المحاولة' : 'Retry',
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
              ),
            ],
          ),
        )),
      data: (data) {
        final items        = (data['items'] as List).cast<Map<String, dynamic>>();
        final shippingCost = data['shipping_cost'] as double;
        final exchangeAllowed = data['exchange_allowed'] == true;
        final reasons = data['reasons'] as List<_ReturnReason>?;
        // Notify parent once loaded
        WidgetsBinding.instance.addPostFrameCallback((_) => onLoaded(items, shippingCost, exchangeAllowed, reasons));

        final returnableCount = items.where((item) {
          final maxQty = math.max(0, (item['quantity'] as int? ?? 1) - (item['returned_qty'] as int? ?? 0));
          return maxQty > 0;
        }).length;
        final allSelected = returnableCount > 0 && items.where((item) {
          final maxQty = math.max(0, (item['quantity'] as int? ?? 1) - (item['returned_qty'] as int? ?? 0));
          return maxQty > 0;
        }).every((item) => (selected[item['id'] as int? ?? 0] ?? 0) > 0);

        return Column(
          children: [
            // Select-all header
            if (returnableCount > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.isAr
                        ? '$returnableCount منتج متاح للإرجاع'
                        : '$returnableCount item${returnableCount == 1 ? '' : 's'} returnable',
                      style: TextStyle(
                        fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 12.5,
                        color: context.col.ink2, fontWeight: FontWeight.w500),
                    ),
                    GestureDetector(
                      onTap: onSelectAll,
                      child: Text(
                        allSelected
                          ? (context.isAr ? 'إلغاء الكل' : 'Deselect all')
                          : (context.isAr ? 'اختر الكل' : 'Select all'),
                        style: const TextStyle(
                          fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 13,
                          color: AppColors.primary, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: context.col.border),
                itemBuilder: (_, i) {
                  final item   = items[i];
                  final id     = item['id'] as int? ?? i;
                  final maxQty = math.max(0, (item['quantity'] as int? ?? 1) - (item['returned_qty'] as int? ?? 0));
                  final qty    = selected[id] ?? 0;
                  // Extract product image from nested product object or direct field
                  String? imageUrl = item['product_image'] as String?;
                  if (imageUrl == null) {
                    final prod = item['product'] as Map<String, dynamic>?;
                    final imgs = prod?['images'];
                    if (imgs is List && imgs.isNotEmpty) {
                      imageUrl = imgs.first.toString();
                    }
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      GestureDetector(
                        onTap: maxQty > 0 ? () => onToggle(id, qty > 0 ? 0 : 1) : null,
                        child: Container(
                          width: 22, height: 22,
                          decoration: BoxDecoration(
                            color: qty > 0 ? AppColors.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: qty > 0 ? AppColors.primary : context.col.borderStrong,
                              width: 1.5),
                          ),
                          child: qty > 0
                              ? Icon(Icons.check_rounded, size: 14, color: context.col.bg)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 48, height: 48,
                          child: imageUrl != null
                            ? OptimizedNetworkImage(url: imageUrl, fit: BoxFit.cover,
                                memCacheWidth: 96,
                                variantWidth: 400,
                                error: Container(
                                  color: context.col.surfaceSoft,
                                  child: Icon(Icons.shopping_bag_outlined, size: 20, color: context.col.ink4)))
                            : Container(color: context.col.surfaceSoft,
                                child: Icon(Icons.shopping_bag_outlined, size: 20, color: context.col.ink4)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          (context.isAr && (item['product_name_ar']?.toString().isNotEmpty ?? false))
                              ? item['product_name_ar'].toString()
                              : (item['product_name'] ?? item['name'] ?? ''),
                          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w600)),
                        if (parsePersonalItem(item['personal_item']) == true)
                          const Padding(
                            padding: EdgeInsets.only(top: 3, bottom: 2),
                            child: _PersonalTag(),
                          ),
                        Text(
                          maxQty == 0
                            ? (context.isAr ? 'تم إرجاعه مسبقاً' : 'Already returned')
                            : (context.isAr ? 'الكمية: $maxQty' : 'Qty: $maxQty'),
                          style: TextStyle(
                            fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 12,
                            color: maxQty == 0 ? AppColors.danger : context.col.ink3)),
                      ])),
                      if (qty > 0) Row(mainAxisSize: MainAxisSize.min, children: [
                        GestureDetector(
                          onTap: qty > 1 ? () => onToggle(id, qty - 1) : () => onToggle(id, 0),
                          child: Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              border: Border.all(color: context.col.border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            // At 1 the − is the trash: it un-picks the item (Emad 17 Dec).
                            child: Icon(qty > 1 ? Icons.remove : Icons.delete_outline_rounded,
                              size: 14, color: context.col.ink1),
                          ),
                        ),
                        Container(
                          width: 32,
                          alignment: Alignment.center,
                          child: Text('$qty',
                            style: const TextStyle(fontFamily: 'PlusJakartaSans',
                              fontWeight: FontWeight.w700, fontSize: 14)),
                        ),
                        GestureDetector(
                          onTap: qty < maxQty ? () => onToggle(id, qty + 1) : null,
                          child: Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: qty < maxQty ? context.col.border : context.col.border.withValues(alpha: 0.3)),
                              borderRadius: BorderRadius.circular(12),
                              color: qty < maxQty ? null : context.col.surfaceSoft,
                            ),
                            child: Icon(Icons.add, size: 14,
                              color: qty < maxQty ? context.col.ink1 : context.col.ink4),
                          ),
                        ),
                      ]),
                    ]),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16,
                MediaQuery.of(context).padding.bottom + 16),
              child: AppButton(
                label: context.isAr ? 'التالي' : 'Next',
                onTap: onNext,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── «منتج شخصي» tag on a personal order line ──────────────────────────────────

class _PersonalTag extends StatelessWidget {
  const _PersonalTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: context.col.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline_rounded, size: 11, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(context.s.personalItemLabel,
            style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'],
              fontSize: 10.5, fontWeight: FontWeight.w600, color: context.col.ink2)),
        ]),
      );
}

// ── Step 2: Reason + fee preview + notes ──────────────────────────────────────

class _StepReason extends StatelessWidget {
  final String? reasonKey;
  final TextEditingController notesCtrl;
  final List<XFile> images;
  final bool loading;
  final double itemsValue;
  final double collectionFee;
  final double netRefund;
  final bool isFree;
  final bool isBlocked;
  final String resolution;
  final bool exchangeAllowed;
  final List<_ReturnReason> reasons;
  /// A personal line is selected: reasons without personalOk and the exchange are greyed out.
  final bool personalSelected;
  final Map<String, dynamic>? quote;
  final bool quoting;
  final String refundMethod;
  final ValueChanged<String> onRefundMethodChanged;
  final TextEditingController bankNameCtrl;
  final TextEditingController accountNameCtrl;
  final TextEditingController accountNumberCtrl;
  final VoidCallback onBankDetailsChanged;
  final ValueChanged<String> onResolutionChanged;
  final ValueChanged<String> onReasonChanged;
  final ValueChanged<List<XFile>> onImagesChanged;
  final VoidCallback onSubmit;
  /// «استبدال» ticked: the replacement rows (under the choice), the summary (under the reasons), and the button.
  final bool isExchange;
  final Widget? exchangePicks;
  final Widget? exchangeSummary;
  final bool exchangeReady;
  final String? exchangeCaption;
  final String? exchangeButton;

  const _StepReason({
    this.isExchange = false, this.exchangePicks, this.exchangeSummary, this.exchangeReady = false,
    this.exchangeCaption, this.exchangeButton,
    required this.reasonKey, required this.notesCtrl, required this.images,
    required this.loading, required this.itemsValue, required this.collectionFee,
    required this.netRefund, required this.isFree, required this.isBlocked,
    required this.resolution, required this.exchangeAllowed, required this.onResolutionChanged,
    required this.reasons, required this.personalSelected,
    required this.quote, required this.quoting, required this.refundMethod, required this.onRefundMethodChanged,
    required this.bankNameCtrl, required this.accountNameCtrl,
    required this.accountNumberCtrl,
    required this.onBankDetailsChanged,
    required this.onReasonChanged, required this.onImagesChanged, required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (exchangeAllowed) ...[
                Text(isAr ? 'ماذا تريد؟' : 'What would you like?',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Row(children: [
                  for (final o in const [
                    ['refund',   'إرجاع واسترداد', 'Return & refund'],
                    ['exchange', 'استبدال',        'Exchange'],
                  ])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => onResolutionChanged(o[0]),
                        child: Opacity(
                         opacity: 1,
                         child: Container(
                          margin: EdgeInsetsDirectional.only(start: o[0] == 'refund' ? 8 : 0),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: resolution == o[0]
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : context.col.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: resolution == o[0] ? AppColors.primary : context.col.border,
                              width: resolution == o[0] ? 2 : 1),
                          ),
                          child: Text(isAr ? o[1] : o[2],
                            style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
                              fontWeight: FontWeight.w600, fontSize: 14)),
                        ),
                        ),
                      ),
                    ),
                ]),
                // Was «سنتواصل معك للاتفاق على البديل…»: she now picks it here (Emad 30 Dec 2026).
                if (exchangePicks != null) ...[
                  const SizedBox(height: 12),
                  exchangePicks!,
                ],
                const SizedBox(height: 20),
              ],
              Text(isExchange ? context.s.exReasonTitle : (isAr ? 'سبب الإرجاع' : 'Return Reason'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              // Personal item selected: the rule, then the reasons it cannot be returned for greyed out.
              if (personalSelected)
                ReturnRuleNote(
                  text: isAr ? kPersonalItemNoteAr : kPersonalItemNoteEn,
                  margin: const EdgeInsets.only(bottom: 10)),
              ...reasons.map((r) {
                final selected = reasonKey == r.key;
                final disabled = personalSelected && !r.personalOk;
                return GestureDetector(
                  onTap: disabled ? null : () => onReasonChanged(r.key),
                  child: Opacity(
                   opacity: disabled ? 0.45 : 1,
                   child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : context.col.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.primary : context.col.border,
                        width: selected ? 2 : 1),
                    ),
                    child: Row(children: [
                      Icon(
                        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        size: 18, color: selected ? AppColors.primary : context.col.ink3),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(isAr ? r.labelAr : r.labelEn,
                          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'],
                            fontWeight: FontWeight.w600, fontSize: 14)),
                      ),
                    ]),
                  ),
                  ),
                );
              }),

              if (exchangeSummary != null) ...[
                const SizedBox(height: 8),
                exchangeSummary!,
                const SizedBox(height: 8),
              ],

              // What she will get back, live, as she picks the reason (Emad, 2026-10-21).
              if (resolution == 'refund' && (quote != null || quoting)) ...[
                const SizedBox(height: 8),
                _QuoteBox(quote: quote, loading: quoting),
                const SizedBox(height: 8),
              ],

              // Every refund goes to the wallet (Emad, 2026-11-26): no bank choice on this screen.
              if (resolution == 'refund') ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.col.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.col.border),
                  ),
                  child: Row(children: [
                    const Icon(Icons.account_balance_wallet_outlined, size: 20, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(
                      isAr
                          ? 'يُضاف المبلغ إلى محفظتك في باهي فور إتمام الإرجاع، ويمكنك استخدامه في أي طلب.'
                          : 'The amount is added to your Baahy wallet once the return is completed, to use on any order.',
                      style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 13))),
                  ]),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 4),
              // The seller decides these two against the listing (Emad, 2026-10-17), so photos
              // and a short note help. Optional: the ask, not a gate.
              if (reasonKey == 'wrong_item' || reasonKey == 'not_as_described') ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    isAr
                        ? 'يُرجى إرفاق صور للمنتج ووصف مختصر لسبب عدم مطابقته، إذ يساعد ذلك البائع على مراجعة طلبك بشكل أسرع.'
                        : 'Please attach photos of the product and a short description of why it does not match — it helps the seller review your request faster.',
                    textAlign: TextAlign.start,
                    style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'],
                      fontSize: 12.5, height: 1.5, color: context.col.ink1)),
                ),
                const SizedBox(height: 12),
              ],
              Text(isAr ? 'ملاحظات إضافية' : 'Additional Notes',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.col.ink1)),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: isAr ? 'صف المشكلة بمزيد من التفصيل...' : 'Describe the issue in more detail...',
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
              Text(isAr ? 'صور المنتج' : 'Product Photos',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.col.ink1)),
              const SizedBox(height: 8),
              SizedBox(
                height: 80,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final picker = ImagePicker();
                        final picked = await picker.pickMultiImage(imageQuality: 70);
                        if (picked.isNotEmpty) {
                          final existingPaths = images.map((f) => f.path).toSet();
                          final newImages = picked.where((f) => !existingPaths.contains(f.path)).toList();
                          final merged = [...images, ...newImages];
                          onImagesChanged(merged.take(5).toList());
                        }
                      },
                      child: Container(
                        width: 80, height: 80,
                        margin: const EdgeInsetsDirectional.only(end: 8),
                        decoration: BoxDecoration(
                          color: context.col.bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.col.border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                              size: 28, color: context.col.ink3),
                            const SizedBox(height: 4),
                            Text(isAr ? 'إضافة' : 'Add',
                              style: TextStyle(fontSize: 11, color: context.col.ink3)),
                          ],
                        ),
                      ),
                    ),
                    ...images.asMap().entries.map((e) => Stack(
                      children: [
                        Container(
                          width: 80, height: 80,
                          margin: const EdgeInsetsDirectional.only(end: 8),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(File(e.value.path), fit: BoxFit.cover),
                          ),
                        ),
                        PositionedDirectional(
                          top: 2, start: 10,
                          child: GestureDetector(
                            onTap: () {
                              final updated = List<XFile>.from(images)..removeAt(e.key);
                              onImagesChanged(updated);
                            },
                            child: Container(
                              width: 20, height: 20,
                              decoration: const BoxDecoration(
                                color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, size: 12, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).padding.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (exchangeCaption != null && exchangeCaption!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(exchangeCaption!, textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: 12.5, color: context.col.ink2)),
              ),
            AppButton(
              label: isExchange ? (exchangeButton ?? context.s.exSend) : (isAr ? 'إرسال طلب الإرجاع' : 'Submit Return Request'),
              loading: loading,
              onTap: isExchange
                  ? ((reasonKey != null && exchangeReady && !loading) ? onSubmit : null)
                  : ((reasonKey != null && !isBlocked && !loading) ? onSubmit : null),
            ),
          ]),
        ),
      ],
    );
  }
}

// ── The refund breakdown (POST /returns/quote) ────────────────────────────────

/// What she paid, each deduction by name, and what comes back — the same figures the refund is
/// paid with (ReturnCustomerNotifier::refundParts on the server).
class _QuoteBox extends StatelessWidget {
  final Map<String, dynamic>? quote;
  final bool loading;
  const _QuoteBox({required this.quote, required this.loading});

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    final q = quote;
    const font = 'Manrope';
    if (q == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final rows   = ((q['rows'] as List?) ?? const []).cast<Map>();
    final refund = _d(q['refund']);
    final worst  = _d(q['worst_refund']);
    String money(double n) => isAr ? '${fmtPrice(n.abs())} د.ل' : '${fmtPrice(n.abs())} LYD';
    TextStyle st(double size, {FontWeight w = FontWeight.w500, Color? c}) =>
        TextStyle(fontFamily: font, fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c ?? context.col.ink1);

    return AnimatedOpacity(
      opacity: loading ? 0.5 : 1,
      duration: const Duration(milliseconds: 150),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isAr ? 'المبلغ الذي سيُعاد إليك' : 'What you will get back',
            style: st(14.5, w: FontWeight.w800, c: context.col.ink0)),
          const SizedBox(height: 10),
          for (final r in rows) ...[
            Row(children: [
              Expanded(child: Text((isAr ? r['ar'] : r['en']).toString(), style: st(13.5))),
              Text('${_d(r['amount']) < 0 ? '− ' : ''}${money(_d(r['amount']))}',
                style: st(13.5, w: FontWeight.w700, c: _d(r['amount']) < 0 ? AppColors.danger : context.col.ink0)),
            ]),
            if ((isAr ? r['note_ar'] : r['note_en']) != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text((isAr ? r['note_ar'] : r['note_en']).toString(), style: st(11.5, c: context.col.ink3)),
              ),
            const SizedBox(height: 6),
          ],
          Divider(height: 14, color: AppColors.primary.withValues(alpha: 0.35)),
          Row(children: [
            Expanded(child: Text(isAr ? 'المبلغ المستحق للاسترجاع' : 'Your refund', style: st(14, w: FontWeight.w800, c: context.col.ink0))),
            Text(money(refund), style: st(15, w: FontWeight.w800, c: context.col.ink0)),
          ]),
          if (q['fee_conditional'] == true && worst != refund)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(isAr ? 'أو ${money(worst)} إذا تبيّن أن المنتج مطابق للوصف.'
                               : 'Or ${money(worst)} if the item turns out to match the description.',
                style: st(11.5, c: context.col.ink3)),
            ),
          if (_d(q['to_wallet_reward']) > 0) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: context.col.surface, borderRadius: BorderRadius.circular(12)),
              child: Text(
                isAr
                    ? '${_d(q['to_bank']) > 0 ? 'يُحوَّل ${money(_d(q['to_bank']))} إلى حسابك المصرفي، و' : ''}يُعاد ${money(_d(q['to_wallet_reward']))} إلى محفظتك لأنها دُفعت من رصيد المكافآت، ورصيد المكافآت لا يُحوَّل نقداً.'
                    : '${_d(q['to_bank']) > 0 ? '${money(_d(q['to_bank']))} goes to your bank account and ' : ''}${money(_d(q['to_wallet_reward']))} back to your wallet, because it was paid with reward credit, which cannot be paid out.',
                style: st(12, c: context.col.ink1)),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            q['blocked'] == true
                ? (q['blocked_message'] ?? '').toString()
                : (isAr ? 'بإرسال الطلب توافق على هذا المبلغ. يمكنك تعديل الطلب أو إلغاؤه قبل استلام المنتج.'
                        : 'By sending the request you agree to this amount. You can change or cancel it until the item is collected.'),
            style: st(11.5, c: q['blocked'] == true ? AppColors.danger : context.col.ink3)),
        ]),
      ),
    );
  }
}

// ── Step 3: Done ──────────────────────────────────────────────────────────────

class _StepDone extends StatelessWidget {
  const _StepDone();

  @override
  Widget build(BuildContext context) {
    final isAr = context.isAr;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
              border: Border.all(color: AppColors.primary, width: 3)),
            child: const Icon(Icons.check_rounded, size: 44, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(isAr ? 'تم إرسال طلب الإرجاع' : 'Return Request Submitted',
            style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(
            isAr
              ? 'سنراجع طلبك ونردّ خلال 24 ساعة. عند الموافقة، سيمرّ سائقنا لاستلام المنتجات من باب منزلك.'
              : 'We\'ll review and respond within 24 hours. Upon approval, our driver will pick up the items from your door.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: context.col.ink2, height: 1.5, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.col.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.col.border),
            ),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(isAr ? 'طريقة الاسترداد' : 'Refund method',
                  style: TextStyle(fontSize: 12.5, color: context.col.ink2, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
                Text(
                  // Was a branch on isFreeReturn, which leaked the free/paid classification —
                  // and is no longer true anyway now that an admin can waive the fee after
                  // submission, flipping the method.
                  isAr ? 'تُحدَّد بعد المراجعة' : 'Confirmed after review',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'])),
              ]),
            ]),
          ),
          const SizedBox(height: 32),
          AppButton(
            label: isAr ? 'تم' : 'Done',
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

// ── «اختر البديل»: the dashed row, the payment cards, the done screen ─────────

class _DashedBorder extends CustomPainter {
  final Color color;
  _DashedBorder({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(Offset.zero & Size(size.width, size.height - 8), const Radius.circular(12));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final m in (Path()..addRRect(rect)).computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// Checkout's payment cards for the difference: cash on delivery first (preselected), the wallet, then the online
/// methods the server offers. An online method is paid as a wallet top-up of the difference (showWalletTopUp).
class _ExPayCards extends ConsumerWidget {
  final String selected;
  final double due, walletBalance;
  final ValueChanged<String> onChanged;
  final VoidCallback onTopUp;
  const _ExPayCards({required this.selected, required this.due, required this.walletBalance, required this.onChanged, required this.onTopUp});

  static String? _icon(String id) => switch (id) {
        'cash_on_delivery' => 'assets/images/payment/cod.png',
        'paypal' => 'assets/images/payment/paypal.png',
        'moamlat' => 'assets/images/payment/moamlat.png',
        'mobicash' => 'assets/images/payment/mobicash.png',
        'tadawul' || 'tadawel' => 'assets/images/payment/tadawul.png',
        'lypay' => 'assets/images/payment/lypay.png',
        'sadad' => 'assets/images/payment/sadad.png',
        'wallet' => 'assets/images/payment/wallet_pay.png',
        _ => null,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = context.isAr;
    final col = context.col;
    final methods = ref.watch(appConfigProvider).paymentMethods.where((m) => m.enabled && m.id != 'wallet').toList();
    final cod = methods.where((m) => m.id == 'cash_on_delivery').firstOrNull;
    final online = methods.where((m) => m.id != 'cash_on_delivery').toList();
    final walletOk = walletBalance + 0.004 >= due;
    TextStyle st(double size, FontWeight w, Color c) =>
        TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c, height: 1.35);

    Widget card(String id, String title, String sub, {String? iconUrl, bool enabled = true, Widget? extra}) {
      final on = selected == id;
      final asset = _icon(id);
      final fallback = asset != null ? Image.asset(asset, fit: BoxFit.contain) : Icon(Icons.credit_card_outlined, size: 18, color: col.ink3);
      return GestureDetector(
        onTap: enabled ? () => onChanged(id) : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: col.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? AppColors.adaptive(context) : col.border, width: on ? 1.5 : 1),
          ),
          child: Row(children: [
            Opacity(opacity: enabled ? 1 : 0.4, child: _ExRadio(selected: on)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: st(14, FontWeight.w700, enabled ? col.ink0 : col.ink3)),
                Text(sub, style: st(11.5, FontWeight.w500, col.ink2)),
              ]),
            ),
            if (extra != null) ...[const SizedBox(width: 8), extra],
            const SizedBox(width: 8),
            Container(
              width: 40, height: 40, padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: col.surfaceSoft, borderRadius: BorderRadius.circular(12)),
              child: iconUrl != null
                  ? Image.network(iconUrl, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback)
                  : fallback,
            ),
          ]),
        ),
      );
    }

    String desc(dynamic m) => isAr
        ? (m.descriptionAr.isNotEmpty ? m.descriptionAr : context.s.noFees)
        : (m.descriptionEn.isNotEmpty ? m.descriptionEn : context.s.noFees);

    return Column(children: [
      card('cash_on_delivery', cod != null ? (isAr ? cod.labelAr : (cod.labelEn.isNotEmpty ? cod.labelEn : cod.labelAr)) : (isAr ? 'الدفع عند الاستلام' : 'Cash on delivery'),
          cod != null ? desc(cod) : context.s.noFees, iconUrl: cod?.iconUrl),
      card('wallet', context.s.walletTitle,
          walletOk ? context.s.walletBalanceLabel(fmtPrice(walletBalance)) : '${context.s.walletBalanceLabel(fmtPrice(walletBalance))} · ${context.s.exWalletShort}',
          enabled: walletOk,
          extra: GestureDetector(
            onTap: onTopUp,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: col.borderStrong)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add, size: 10, color: col.ink2),
                const SizedBox(width: 2),
                Text(context.s.topUpShort, style: st(10, FontWeight.w700, col.ink2)),
              ]),
            ),
          )),
      for (final m in online)
        card(m.id, isAr ? m.labelAr : (m.labelEn.isNotEmpty ? m.labelEn : m.labelAr), desc(m), iconUrl: m.iconUrl),
    ]);
  }
}

class _ExRadio extends StatelessWidget {
  final bool selected;
  const _ExRadio({required this.selected});
  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: selected ? null : Border.all(color: context.col.borderStrong, width: 1.5),
          color: selected ? AppColors.adaptive(context) : Colors.transparent,
        ),
        child: selected
            ? Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: context.col.bg)))
            : null,
      );
}

/// Board 08, with no promise of a staff review (Emad 30 Dec 2026, rule 1): the replacement went to the seller, the
/// driver brings it within 24 h of the seller confirming, and takes the old item first on the same visit.
class _ExchangeDone extends StatelessWidget {
  final Map<String, dynamic> state;
  /// Per line: (returned option, replacement option).
  final List<(String, String)> lines;
  final double due, toWallet;
  final String? paidBy;
  const _ExchangeDone({required this.state, required this.lines, required this.due, required this.toWallet, this.paidBy});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final col = context.col;
    final placed = state['placed'] == true;
    final awaiting = !placed && state['pay_status'] == 'awaiting';
    TextStyle st(double size, FontWeight w, Color c) =>
        TextStyle(fontFamily: 'Manrope', fontFamilyFallback: const ['Tajawal'], fontSize: size, fontWeight: w, color: c, height: 1.5);
    final title = awaiting ? s.exAwaitTitle : s.exSentTitle;
    final body = placed ? s.exSentBody : (awaiting ? s.exAwaitBody(fmtPrice(due)) : s.exFailedBody);
    final returned = lines.map((l) => l.$1).where((x) => x.isNotEmpty).join('، ');
    final coming = lines.map((l) => l.$2).where((x) => x.isNotEmpty).join('، ');
    String? diff;
    if (due > 0) {
      final method = paidBy == null
          ? null
          : (context.isAr
              ? const {'moamlat': 'بطاقة مصرفية', 'tadawel': 'تداول', 'paypal': 'PayPal', 'mobicash': 'موبي كاش', 'sadad': 'سداد'}[paidBy]
              : const {'moamlat': 'bank card', 'tadawel': 'Tadawul', 'paypal': 'PayPal', 'mobicash': 'Mobicash', 'sadad': 'Sadad'}[paidBy]) ?? paidBy;
      final how = paidBy != null
          ? s.exDiffPaidBy(method!)
          : (state['pay_method'] == 'wallet' ? s.exDiffPaidWallet : s.exDiffAtDoor);
      diff = '${s.exDiffLine(fmtPrice(due))} · $how';
    } else if (toWallet > 0) {
      diff = s.exToWalletLine(fmtPrice(toWallet));
    }
    Widget step(int n, String t, String sub) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24, height: 24, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withValues(alpha: 0.12)),
            child: Text('$n', style: st(12, FontWeight.w800, AppColors.teal700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: st(13.5, FontWeight.w700, col.ink0)),
              if (sub.isNotEmpty) Text(sub, style: st(12, FontWeight.w500, col.ink2)),
            ]),
          ),
        ]);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        Center(
          child: Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
              border: Border.all(color: AppColors.primary, width: 3)),
            child: Icon(awaiting ? Icons.schedule_rounded : Icons.check_rounded, size: 44, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: st(22, FontWeight.w800, col.ink0)),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center, style: st(14, FontWeight.w500, col.ink2)),
        if (placed || awaiting) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: col.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: col.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.exAtDoor, style: st(14, FontWeight.w800, col.ink0)),
              const SizedBox(height: 10),
              step(1, s.exStep1, [s.exStep1Sub, if (returned.isNotEmpty) returned].join(' · ')),
              const SizedBox(height: 10),
              step(2, s.exStep2, coming),
              if (diff != null) ...[
                Divider(height: 22, color: col.border),
                Text(diff, style: st(13, FontWeight.w600, col.ink1)),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 28),
        AppButton(
          label: context.isAr ? 'تم' : 'Done',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

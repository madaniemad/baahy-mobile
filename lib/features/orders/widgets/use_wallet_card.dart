import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';

/// «استخدم رصيد محفظتك» on an order waiting for its payment (Emad 2026-11-30): the wallet pays first, the rest
/// waits for the bank transfer. The server works out what the wallet may pay (the same caps as checkout) and
/// takes it (GET/POST /orders/{id}/wallet-pay). Shown only when there is something to take. Mirrors the web
/// `UseWalletCard`.
class UseWalletCard extends StatefulWidget {
  final int orderId;
  final VoidCallback onChanged;
  const UseWalletCard({super.key, required this.orderId, required this.onChanged});

  @override
  State<UseWalletCard> createState() => _UseWalletCardState();
}

class _UseWalletCardState extends State<UseWalletCard> {
  Map<String, dynamic>? _q;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ApiClient.instance.dio.get('/orders/${widget.orderId}/wallet-pay');
      if (mounted) setState(() => _q = Map<String, dynamic>.from(r.data['data'] as Map));
    } catch (_) {/* nothing shown */}
  }

  Future<void> _use() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('تعذّر الدفع من المحفظة', 'Could not pay from the wallet');
    final done = context.tr('تم الدفع من المحفظة', 'Paid from your wallet');
    setState(() => _busy = true);
    try {
      final r = await ApiClient.instance.dio.post('/orders/${widget.orderId}/wallet-pay');
      messenger.showSnackBar(SnackBar(content: Text((r.data is Map ? r.data['message'] : null)?.toString() ?? done)));
      if (mounted) setState(() => _q = null);
      widget.onChanged();
    } on DioException catch (e) {
      final msg = (e.response?.data is Map ? e.response!.data['message'] : null)?.toString();
      messenger.showSnackBar(SnackBar(content: Text(msg ?? failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  double _n(String k) => (_q?[k] as num?)?.toDouble() ?? 0;

  @override
  Widget build(BuildContext context) {
    final q = _q;
    if (q == null || q['can_use'] != true) return const SizedBox.shrink();
    final apply = fmtPrice(_n('apply'));
    final rest = fmtPrice(_n('rest'));
    final unit = context.s.lydUnit;
    final line = context.isAr
        ? '${q['line'] ?? ''}'
        : (q['covers_all'] == true
            ? '$apply $unit is taken from your wallet and the order is paid in full.'
            : '$apply $unit is taken from your wallet; the remaining $rest $unit by bank transfer.');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.col.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.account_balance_wallet_outlined, size: 20, color: context.col.ink0),
            const SizedBox(width: 8),
            Text(context.tr('استخدم رصيد محفظتك', 'Use your wallet balance'),
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: context.col.ink0)),
          ]),
          const SizedBox(height: 6),
          Text('${context.tr('رصيد محفظتك', 'Your wallet balance')}: ${fmtPrice(_n('balance'))} $unit',
              style: TextStyle(fontSize: 12.5, color: context.col.ink2)),
          const SizedBox(height: 6),
          Text(line, style: TextStyle(fontSize: 13.5, height: 1.4, color: context.col.ink0)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              onPressed: _busy ? null : _use,
              child: Text(_busy ? context.tr('جارٍ الدفع…', 'Paying…') : context.tr('استخدم رصيد محفظتك', 'Use your wallet balance')),
            ),
          ),
        ]),
      ),
    );
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/utils/l10n.dart';
import '../../core/utils/navigation.dart';
import '../../shared/theme/app_theme.dart';

/// «طلبات المساعدة» (Emad 2026-12-22): customers write to us ONLY through help requests — no WhatsApp,
/// no email. Here they see every request they sent (on an order or not) with our replies, follow up on
/// the same request, and open one that is not about an order («موضوع آخر»).
final helpRequestsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ApiClient.instance.dio.get('/help-requests');
  return [for (final r in (res.data['data'] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
});

final helpRequestProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, id) async {
  final res = await ApiClient.instance.dio.get('/help-requests/$id');
  return Map<String, dynamic>.from(res.data['data'] as Map);
});

const _font = TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']);

Color helpStatusColor(BuildContext context, String s) => switch (s) {
      'in_progress' => AppColors.warn,
      'resolved' || 'answered' => AppColors.success,
      'declined' => context.col.ink3,
      _ => AppColors.primary,
    };

String _when(BuildContext context, String? iso) {
  final t = DateTime.tryParse(iso ?? '')?.toLocal();
  if (t == null) return '';
  final now = DateTime.now();
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  if (t.year == now.year && t.month == now.month && t.day == now.day) return hm;
  return '${t.day}/${t.month}  $hm';
}

String _err(BuildContext context, Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map) {
      final errors = d['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
      }
      if (d['message'] != null) return d['message'].toString();
    }
  }
  return context.tr('تعذّر الإرسال، حاول مجدداً', 'Could not send, please try again');
}

/// Title of a request: its reason, plus the order it is about.
String helpTitle(BuildContext context, Map r) => context.isAr ? '${r['reason_ar']}' : '${r['reason_en']}';

Widget _statusPill(BuildContext context, Map r) {
  final c = helpStatusColor(context, '${r['status']}');
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
    child: Text(context.isAr ? '${r['status_ar']}' : '${r['status_en']}',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
  );
}

/// «طلب جديد»: about an order (opens «طلباتي», where «تحتاج مساعدة؟» has the order's own options) or anything else.
Future<void> showNewHelpRequestSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheet) {
      Widget row(IconData icon, String title, String sub, VoidCallback onTap) => InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(children: [
                Container(
                  width: 42, height: 42,
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 21, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: _font.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700, color: context.col.ink0)),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 12, height: 1.4, color: context.col.ink3)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: context.col.ink4),
              ]),
            ),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 36, height: 4, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text(context.tr('بخصوص ماذا؟', 'What is it about?'), style: _font.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            row(Icons.receipt_long_rounded, context.tr('طلب اشتريته', 'An order'),
                context.tr('اختر الطلب ثم اضغط «تحتاج مساعدة؟»', 'Pick the order, then tap "Need help?"'), () {
              Navigator.of(sheet).pop();
              safePush(context, '/orders');
            }),
            row(Icons.forum_outlined, context.tr('موضوع آخر', 'Something else'),
                context.tr('الحساب، المحفظة، أو أي سؤال آخر', 'Your account, wallet or any other question'), () {
              Navigator.of(sheet).pop();
              safePush(context, '/help-requests/new');
            }),
          ]),
        ),
      );
    },
  );
}

// ── The list ─────────────────────────────────────────────────────────────────────────────────────────────────

class HelpRequestsScreen extends ConsumerWidget {
  const HelpRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(helpRequestsProvider);
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('طلبات المساعدة', 'Help requests'), style: _font.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => showNewHelpRequestSheet(context),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(context.tr('طلب مساعدة جديد', 'New help request'), style: _font.copyWith(fontWeight: FontWeight.w800, fontSize: 15)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async => ref.invalidate(helpRequestsProvider),
        child: list.when(
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (_, __) => ListView(children: [
            const SizedBox(height: 120),
            Center(child: Text(context.tr('تعذّر التحميل، اسحب للتحديث', 'Could not load, pull to refresh'), style: TextStyle(color: context.col.ink2))),
          ]),
          data: (rows) => rows.isEmpty
              ? ListView(padding: const EdgeInsets.all(32), children: [
                  const SizedBox(height: 60),
                  Icon(Icons.support_agent_rounded, size: 56, color: AppColors.primary.withValues(alpha: 0.7)),
                  const SizedBox(height: 14),
                  Text(context.tr('لا توجد طلبات مساعدة', 'No help requests yet'),
                      textAlign: TextAlign.center, style: _font.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: context.col.ink0)),
                  const SizedBox(height: 6),
                  Text(context.tr('عندما تراسلنا، تجد طلبك وردودنا هنا.', 'When you write to us, your request and our replies appear here.'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.5, color: context.col.ink2)),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _RequestTile(r: rows[i]),
                ),
        ),
      ),
    );
  }
}

class _RequestTile extends ConsumerWidget {
  final Map<String, dynamic> r;
  const _RequestTile({required this.r});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thread = (r['thread'] as List? ?? const []);
    final last = thread.isNotEmpty ? Map<String, dynamic>.from(thread.last as Map) : null;
    final preview = last != null
        ? '${last['from'] == 'customer' ? context.tr('أنت', 'You') : context.tr('باهي', 'Baahy')}: ${last['body']}'
        : (r['details'] ?? '').toString();
    final orderNo = r['order_number']?.toString();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        await safePush(context, '/help-requests/${r['id']}');
        ref.invalidate(helpRequestsProvider);
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.col.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(helpTitle(context, r),
                    style: _font.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: context.col.ink0))),
            _statusPill(context, r),
          ]),
          const SizedBox(height: 4),
          Text(
              [
                if (orderNo != null && orderNo.isNotEmpty) context.tr('الطلب #$orderNo', 'Order #$orderNo'),
                _when(context, r['last_at']?.toString()),
              ].join('  ·  '),
              style: TextStyle(fontSize: 12, color: context.col.ink3)),
          if (preview.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.45, color: context.col.ink2)),
          ],
        ]),
      ),
    );
  }
}

// ── One request: the conversation and the reply box ──────────────────────────────────────────────────────────

class HelpRequestThreadScreen extends ConsumerStatefulWidget {
  final int id;
  const HelpRequestThreadScreen({super.key, required this.id});

  @override
  ConsumerState<HelpRequestThreadScreen> createState() => _HelpRequestThreadScreenState();
}

class _HelpRequestThreadScreenState extends ConsumerState<HelpRequestThreadScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _error;
  int _shown = -1;

  @override
  void initState() {
    super.initState();
    // Always read it fresh: the same request may still be open lower in the stack (order page → conversation → order page …).
    Future.microtask(() { if (mounted) ref.invalidate(helpRequestProvider(widget.id)); });
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Open on the latest message, and follow each new one.
  void _toEnd(int count) {
    if (count == _shown) return;
    _shown = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    FocusScope.of(context).unfocus();
    setState(() { _sending = true; _error = null; });
    try {
      await ApiClient.instance.dio.post('/help-requests/${widget.id}/reply', data: {'body': body});
      _text.clear();
      ref.invalidate(helpRequestProvider(widget.id));
      ref.invalidate(helpRequestsProvider);
    } catch (e) {
      if (mounted) setState(() => _error = _err(context, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _bubble(BuildContext context, {required bool mine, required String body, String? at, List photos = const []}) {
    final links = RegExp(r'https?://[^\s]+').allMatches(body).map((m) => m.group(0)!).toList();
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: mine ? context.col.surface : AppColors.primary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: mine ? Border.all(color: context.col.border) : null,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mine ? context.tr('أنت', 'You') : context.tr('ردّ باهي', 'Baahy'),
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mine ? context.col.ink3 : AppColors.teal700)),
            const SizedBox(height: 3),
            if (body.trim().isNotEmpty) SelectableText(body, style: TextStyle(fontSize: 13.5, height: 1.5, color: context.col.ink0)),
            if (photos.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final p in photos)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(p.toString(), width: 64, height: 64, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64)),
                  ),
              ]),
            ],
            for (final link in links)
              TextButton.icon(
                onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(link.contains('/pay/') ? context.tr('افتح صفحة الدفع', 'Open the payment page') : context.tr('افتح الرابط', 'Open the link')),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: AppColors.primary),
              ),
            if ((at ?? '').isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(_when(context, at), style: TextStyle(fontSize: 10.5, color: context.col.ink4)),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final req = ref.watch(helpRequestProvider(widget.id));
    final r = req.valueOrNull;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(r != null ? helpTitle(context, r) : context.tr('طلب المساعدة', 'Help request'),
            style: _font.copyWith(fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      body: req.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (_, __) => Center(
            child: Text(context.tr('تعذّر تحميل الطلب', 'Could not load the request'), style: TextStyle(color: context.col.ink2))),
        data: (r) {
          final orderId = r['order_id'];
          final orderNo = r['order_number']?.toString();
          final asked = r['requested_date'] ?? r['requested_address'] ?? r['requested_phone'];
          final first = [if (asked != null) asked.toString(), if ((r['details'] ?? '').toString().trim().isNotEmpty) r['details'].toString()]
              .join('\n');
          final thread = [for (final m in (r['thread'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
          final canReply = r['can_reply'] == true;
          _toEnd(thread.length);
          return Column(children: [
            Container(
              width: double.infinity,
              color: context.col.surface,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(children: [
                _statusPill(context, r),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(_when(context, r['created_at']?.toString()),
                        style: TextStyle(fontSize: 12, color: context.col.ink3))),
                if (orderId != null)
                  TextButton(
                    onPressed: () => safePush(context, '/orders/$orderId'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(horizontal: 8)),
                    child: Text(context.tr('عرض الطلب #$orderNo', 'View order #$orderNo'),
                        style: _font.copyWith(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
              ]),
            ),
            Divider(height: 1, color: context.col.border),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async => ref.invalidate(helpRequestProvider(widget.id)),
                child: ListView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  children: [
                    if (first.isNotEmpty || (r['photos'] as List? ?? const []).isNotEmpty)
                      _bubble(context, mine: true, body: first, at: r['created_at']?.toString(), photos: r['photos'] as List? ?? const []),
                    for (final m in thread) _bubble(context, mine: m['from'] == 'customer', body: '${m['body']}', at: m['at']?.toString()),
                    if (thread.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(context.tr('استلمنا طلبك، وسيصلك الرد هنا مع إشعار.', 'We received your request; our reply will appear here with a notification.'),
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: context.col.ink3)),
                      ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(color: context.col.surface, border: Border(top: BorderSide(color: context.col.border))),
                child: canReply
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger)),
                          ),
                        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Expanded(
                            child: TextField(
                              controller: _text,
                              minLines: 1,
                              maxLines: 5,
                              maxLength: 1000,
                              textInputAction: TextInputAction.newline,
                              decoration: InputDecoration(
                                hintText: context.tr('اكتب ردك…', 'Write your reply…'),
                                counterText: '',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 44, width: 44,
                            child: ElevatedButton(
                              onPressed: _sending ? null : _send,
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0, padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                              child: _sending
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : Icon(context.isAr ? Icons.send_rounded : Icons.send_rounded, size: 20,
                                      textDirection: context.isAr ? TextDirection.rtl : TextDirection.ltr),
                            ),
                          ),
                        ]),
                      ])
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          Expanded(
                            child: Text(context.tr('مرّ وقت طويل على هذا الطلب. لإضافة شيء افتح طلباً جديداً.',
                                'This request is too old to reply to. Open a new one to add something.'),
                                style: TextStyle(fontSize: 12.5, color: context.col.ink2)),
                          ),
                          TextButton(
                            onPressed: () => showNewHelpRequestSheet(context),
                            child: Text(context.tr('طلب جديد', 'New request'), style: _font.copyWith(fontWeight: FontWeight.w700)),
                          ),
                        ]),
                      ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ── A request about no order («موضوع آخر») ───────────────────────────────────────────────────────────────────

class NewGeneralHelpRequestScreen extends ConsumerStatefulWidget {
  const NewGeneralHelpRequestScreen({super.key});

  @override
  ConsumerState<NewGeneralHelpRequestScreen> createState() => _NewGeneralHelpRequestScreenState();
}

class _NewGeneralHelpRequestScreenState extends ConsumerState<NewGeneralHelpRequestScreen> {
  final _details = TextEditingController();
  List<XFile> _photos = [];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 70);
    if (picked.isEmpty) return;
    setState(() => _photos = [..._photos, ...picked].take(3).toList());
  }

  Future<void> _submit() async {
    if (_details.text.trim().isEmpty) {
      return setState(() => _error = context.tr('اكتب لنا ما تحتاجه.', 'Tell us what you need.'));
    }
    FocusScope.of(context).unfocus();
    setState(() { _sending = true; _error = null; });
    try {
      final form = FormData();
      form.fields.add(MapEntry('details', _details.text.trim()));
      for (final p in _photos) {
        form.files.add(MapEntry('photos[]', await MultipartFile.fromFile(p.path, filename: p.name)));
      }
      final res = await ApiClient.instance.dio.post('/help-requests', data: form);
      final id = (res.data['data'] as Map)['id'];
      ref.invalidate(helpRequestsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.tr('تم إرسال طلبك، وسيصلك الرد هنا في التطبيق.', 'Request sent — our answer will come here in the app.')),
          backgroundColor: AppColors.success));
      context.pushReplacement('/help-requests/$id');
    } catch (e) {
      if (mounted) setState(() => _error = _err(context, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(context.tr('طلب مساعدة', 'Help request'), style: _font.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(context.tr('كيف يمكننا مساعدتك؟', 'How can we help?'), style: _font.copyWith(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(context.tr('لمشكلة في طلب، افتح الطلب واضغط «تحتاج مساعدة؟» فهو أسرع.', 'For a problem with an order, open it and tap "Need help?" — it is faster.'),
              style: TextStyle(fontSize: 12.5, height: 1.5, color: context.col.ink2)),
          const SizedBox(height: 14),
          TextField(
            controller: _details,
            minLines: 5,
            maxLines: 10,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: context.tr('اكتب سؤالك أو طلبك بالتفصيل', 'Write your question or request in detail'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in _photos)
              InputChip(
                label: Text(p.name.length > 14 ? '${p.name.substring(0, 14)}…' : p.name, style: const TextStyle(fontSize: 12)),
                onDeleted: () => setState(() => _photos = _photos.where((x) => x.path != p.path).toList()),
              ),
            if (_photos.length < 3)
              OutlinedButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(context.tr('أرفق صورة (اختياري)', 'Attach a photo (optional)')),
                style: OutlinedButton.styleFrom(
                    foregroundColor: context.col.ink1, side: BorderSide(color: context.col.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
          ]),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.danger)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _sending ? null : _submit,
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: _sending
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(context.tr('إرسال', 'Send'), style: _font.copyWith(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

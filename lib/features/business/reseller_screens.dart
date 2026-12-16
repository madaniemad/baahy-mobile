// «ابدأ متجرك الإلكتروني» (Track B): her store on shopy.ly, run only from the Baahy app (Emad 16 Dec 2026).
//   Hub card · apply · waiting / refused · S16 dashboard (المنتجات / الطلبات / أرباحي, board 3 piece 5) · add products ·
//   store settings · withdraw. Only S16 has a board; the other screens follow its look.
// Her orders are final once paid (Emad 16 Dec): no returns anywhere. Copy: formal Arabic, عميل (never زبون), whole dinars.
part of 'business_screens.dart';

Color _hex(String h) {
  final v = int.tryParse(h.replaceFirst('#', ''), radix: 16);
  return v == null ? const Color(0xFF6D3FD6) : Color(0xFF000000 | v);
}

const _themeNames = {
  'general': 'عام',
  'fashion': 'أزياء',
  'beauty': 'تجميل وعناية',
  'electronics': 'إلكترونيات',
  'grocery': 'بقالة',
  'home': 'المنزل',
  'jewelry': 'مجوهرات وإكسسوارات',
  'books': 'كتب',
  'sports': 'رياضة',
  'kids': 'أطفال',
};

String _orderStatus(String s) => switch (s) {
      'pending_confirmation' || 'pending' => 'قيد التأكيد',
      'pending_payment' => 'بانتظار الدفع',
      'pending_vendor' || 'confirmed' || 'paid' => 'مؤكد',
      'processing' || 'fulfilled' => 'قيد التجهيز',
      'out_for_delivery' => 'في الطريق إلى العميل',
      'delivered' => 'تم التسليم',
      'partial_return' => 'سُلّم جزئياً',
      'returned' || 'returned_to_vendor' || 'failed' => 'لم يُسلَّم',
      'cancelled' || 'refunded' => 'ملغي',
      _ => 'قيد المعالجة', // never the raw English code
    };

Color _orderStatusColor(String s) => switch (s) {
      'delivered' => AppColors.success,
      'cancelled' || 'refunded' || 'returned' || 'returned_to_vendor' || 'failed' => AppColors.danger,
      'awaiting_you' || 'pending_payment' => const Color(0xFFB7791F),
      _ => _tealDeep,
    };

String _payLabel(String m) => switch (m) {
      'cash_on_delivery' => 'الدفع عند الاستلام',
      'lypay' => 'تحويل مصرفي',
      'mobicash' => 'موبي كاش',
      'moamlat' || 'tadawel' => 'بطاقة مصرفية',
      'paypal' => 'PayPal',
      _ => m,
    };

String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// «منتجان» / «3 منتجات» / «11 منتجاً»: the counted noun agrees with the number (1 is phrased by the caller).
String _products(int n) => n == 2
    ? 'منتجان'
    : (n >= 3 && n <= 10)
        ? '$n منتجات'
        : '$n منتجاً';

/// Back: pop, or (opened from a link, nothing under it) the «بزنس مع باهي» hub.
class _RsBack extends StatelessWidget {
  const _RsBack();
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'رجوع',
        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: context.col.ink0),
        onPressed: () => context.canPop() ? context.pop() : context.go('/business'),
      );
}

String _dmy(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// «02:00», or «02:00 غداً» / «02:00 (17/12)» when the deadline is not today (a 3-hour window crosses midnight).
String _deadline(DateTime d) {
  final now = DateTime.now();
  final day = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  return day == 0 ? _hm(d) : (day == 1 ? '${_hm(d)} غداً' : '${_hm(d)} (${d.day}/${d.month})');
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// Hub card (both hub views): «ابدأ متجرك الإلكتروني» or «متجرك»
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class ResellerHubCard extends ConsumerWidget {
  const ResellerHubCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(rsMeProvider).valueOrNull;
    if (me == null || !me.enabled) return const SizedBox.shrink();
    final s = me.store;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: GestureDetector(
        onTap: () => safePush(context, '/business/store'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.col.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.col.border, width: 1.2),
          ),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: s == null ? _navy : _hex(s.color), borderRadius: BorderRadius.circular(12)),
              child: s == null
                  ? const Icon(Icons.storefront_rounded, color: Colors.white, size: 24)
                  : Text(s.name.characters.isEmpty ? 'م' : _initial(s.name), style: _t(20, FontWeight.w900, Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s == null ? 'ابدأ متجرك الإلكتروني' : s.name, style: _t(16, FontWeight.w800, context.col.ink0)),
                const SizedBox(height: 3),
                Text(
                  s == null
                      ? 'متجر باسمك، تحدد ربحك، وباهي يتولى التوصيل والتحصيل'
                      : s.applied
                          ? 'طلبك قيد المراجعة'
                          : s.refused
                              ? 'لم يُقبل طلبك'
                              : 'أرباحك هذا الشهر: ${me.monthProfit} د.ل',
                  style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.4),
                ),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: context.col.ink3, textDirection: TextDirection.ltr),
          ]),
        ),
      ),
    );
  }
}

/// Compact hub (board S9 v2): «متجري» and one 64-pt row. Hidden unless the store programme is on for her.
class ResellerHubRow extends ConsumerWidget {
  const ResellerHubRow({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(rsMeProvider).valueOrNull;
    if (me == null || !me.enabled) return const SizedBox.shrink();
    final s = me.store;
    final sub = s == null
        ? 'متجر باسمك، تحدد ربحك، وباهي يتولى التوصيل والتحصيل'
        : s.applied
            ? 'طلبك قيد المراجعة'
            : s.refused
                ? 'لم يُقبل طلبك'
                : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('متجري', style: _t(17, FontWeight.w700, context.col.ink0, h: 1.4)),
        const SizedBox(height: 8),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => safePush(context, '/business/store'),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
                color: context.col.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: s == null ? _navy : _hex(s.color), borderRadius: BorderRadius.circular(10)),
                child: s == null
                    ? const Icon(Icons.storefront_rounded, color: Colors.white, size: 22)
                    : Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(_initial(s.name), style: _t(18, FontWeight.w700, Colors.white, h: 1)),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s == null ? 'ابدأ متجرك الإلكتروني' : s.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w700, context.col.ink0, h: 1.35)),
                  const SizedBox(height: 2),
                  sub != null
                      ? Text(sub, style: _t(12.5, FontWeight.w500, context.col.ink3, h: 1.35))
                      : Text.rich(TextSpan(style: _t(12.5, FontWeight.w500, context.col.ink3), children: [
                          const TextSpan(text: 'أرباح هذا الشهر: '),
                          TextSpan(text: '\u2066${me.monthProfit}\u2069', style: _t(12.5, FontWeight.w600, context.col.ink2)),
                          const TextSpan(text: ' د.ل'),
                        ])),
                ]),
              ),
              Icon(Icons.chevron_left_rounded, size: 22, color: context.col.ink3, textDirection: TextDirection.ltr),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The store name's first letter, skipping a leading «متجر».
String _initial(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  final w = words.length > 1 && words.first == 'متجر' ? words[1] : words.first;
  return w.characters.isEmpty ? 'م' : w.characters.first;
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// /business/store: apply → waiting → dashboard
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class ResellerStoreScreen extends ConsumerStatefulWidget {
  const ResellerStoreScreen({super.key});
  @override
  ConsumerState<ResellerStoreScreen> createState() => _ResellerStoreScreenState();
}

class _ResellerStoreScreenState extends ConsumerState<ResellerStoreScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.invalidate(rsMeProvider));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(rsMeProvider);
    final me = async.valueOrNull;
    final Widget body;
    if (async.isLoading && me == null) {
      body = const Center(child: CircularProgressIndicator(color: AppColors.primary));
    } else if (me == null || !me.enabled) {
      body = _RsMessage(icon: Icons.storefront_outlined, title: 'المتجر الإلكتروني غير متاح حالياً');
    } else if (me.store == null) {
      body = _RsApplyView(me: me);
    } else if (me.store!.applied) {
      body = _RsMessage(
        icon: Icons.hourglass_top_rounded,
        title: 'طلبك قيد المراجعة',
        sub: 'نراجع طلب «${me.store!.name}» ونرد عليك خلال 24 ساعة. سيصلك إشعار عند تفعيل متجرك.',
        link: me.store!.url,
      );
    } else if (me.store!.refused) {
      body = _RsMessage(
        icon: Icons.info_outline_rounded,
        title: 'لم يُقبل طلب متجرك',
        // statusReason is the staff record (often English): never shown to her (audit 16 Dec).
        sub: 'للاستفسار تواصل مع فريق باهي.',
      );
    } else {
      body = _RsDashboard(me: me);
    }
    return Scaffold(backgroundColor: context.col.bg, body: body);
  }
}

class _RsMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? sub, link;
  const _RsMessage({required this.icon, required this.title, this.sub, this.link});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(children: [
          Align(alignment: AlignmentDirectional.centerStart, child: const _RsBack()),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 52, color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text(title, textAlign: TextAlign.center, style: _t(20, FontWeight.w800, context.col.ink0)),
                  if (sub != null) ...[
                    const SizedBox(height: 10),
                    Text(sub!, textAlign: TextAlign.center, style: _t(14, FontWeight.w500, context.col.ink2, h: 1.6)),
                  ],
                  if (link != null) ...[
                    const SizedBox(height: 14),
                    Text(link!.replaceFirst('https://', ''), textDirection: TextDirection.ltr, style: _t(14, FontWeight.w700, _tealDeep)),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      );
}

// ── Apply ───────────────────────────────────────────────────────────────────────────────────────────────────

class _RsApplyView extends ConsumerStatefulWidget {
  final RsMe me;
  const _RsApplyView({required this.me});
  @override
  ConsumerState<_RsApplyView> createState() => _RsApplyViewState();
}

class _RsApplyViewState extends ConsumerState<_RsApplyView> {
  final _name = TextEditingController(), _slug = TextEditingController(), _city = TextEditingController(text: 'طرابلس');
  final _fb = TextEditingController(), _ig = TextEditingController();
  String? _slugMsg, _error;
  bool _slugOk = false, _busy = false;
  Timer? _deb;

  @override
  void initState() {
    super.initState();
    if (widget.me.suggestedSlug != null) {
      _slug.text = widget.me.suggestedSlug!;
      _check();
    }
  }

  @override
  void dispose() {
    _deb?.cancel();
    for (final c in [_name, _slug, _city, _fb, _ig]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onSlug(String v) {
    _deb?.cancel();
    setState(() {
      _slugOk = false;
      _slugMsg = null;
    });
    _deb = Timer(const Duration(milliseconds: 500), _check);
  }

  Future<void> _check() async {
    final s = _slug.text.trim().toLowerCase();
    if (s.length < 3) return;
    try {
      final r = await RsApi.slugCheck(s);
      if (mounted && _slug.text.trim().toLowerCase() == s)
        setState(() {
          _slugOk = r.ok;
          _slugMsg = r.ok ? 'الرابط متاح' : r.message;
        });
    } catch (_) {
      // Was silent: she was left at «اختر رابطاً متاحاً» with no reason.
      if (mounted && _slug.text.trim().toLowerCase() == s)
        setState(() => _slugMsg = 'تعذّر التحقق من الرابط، تحقق من الاتصال وأعد المحاولة');
    }
  }

  Future<void> _submit() async {
    if (_name.text.trim().length < 2) return setState(() => _error = 'اكتب اسم متجرك');
    if (!_slugOk) return setState(() => _error = 'اختر رابطاً متاحاً لمتجرك');
    if (_fb.text.trim().isEmpty && _ig.text.trim().isEmpty) return setState(() => _error = 'أضف رابط صفحتك على فيسبوك أو إنستغرام');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await RsApi.apply(
        name: _name.text.trim(),
        slug: _slug.text.trim().toLowerCase(),
        city: _city.text.trim(),
        fb: _fb.text.trim().isEmpty ? null : _fb.text.trim(),
        ig: _ig.text.trim().isEmpty ? null : _ig.text.trim(),
      );
      ref.invalidate(rsMeProvider);
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final domain = widget.me.domain;
    return SafeArea(
      child: Column(children: [
        Align(alignment: AlignmentDirectional.centerStart, child: const _RsBack()),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
            Text('ابدأ متجرك الإلكتروني', style: _t(26, FontWeight.w900, context.col.ink0)),
            const SizedBox(height: 8),
            Text(
                'متجر باسمك، تختار منتجاته من باهي وتحدد ربحك حتى ${pctL(widget.me.maxMarkup)}. '
                'باهي يتولى التوصيل والتحصيل، دون رأس مال ودون مخزون.\n'
                'عليك تأكيد كل طلب دفع عند الاستلام مع عميلك خلال 3 ساعات وإلا يُلغى، وإذا ارتفعت نسبة الطلبات المرفوضة عند التسليم تُخصم رسوم توصيلها من أرباحك.',
                style: _t(14, FontWeight.w500, context.col.ink2, h: 1.6)),
            const SizedBox(height: 22),
            _Field(ctrl: _name, label: 'اسم المتجر'),
            const SizedBox(height: 12),
            // The domain is a prefix (right side in RTL) and the name is typed left-to-right beside it: reads «noor.shopy.ly».
            TextField(
              textAlign: TextAlign.right,
              controller: _slug,
              onChanged: _onSlug,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              style: _t(15, FontWeight.w600, context.col.ink0),
              decoration: InputDecoration(
                labelText: 'رابط المتجر',
                labelStyle: _t(13, FontWeight.w500, context.col.ink3),
                prefix: Text('.$domain', textDirection: TextDirection.ltr, style: _t(14, FontWeight.w600, context.col.ink3)),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
              ),
            ),
            if (_slugMsg != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_slugMsg!, style: _t(12.5, FontWeight.w600, _slugOk ? AppColors.success : AppColors.danger)),
              ),
            const SizedBox(height: 12),
            _Field(ctrl: _city, label: 'المدينة'),
            const SizedBox(height: 12),
            _Field(ctrl: _ig, label: 'رابط صفحتك على إنستغرام', ltr: true),
            const SizedBox(height: 12),
            _Field(ctrl: _fb, label: 'رابط صفحتك على فيسبوك', ltr: true),
            const SizedBox(height: 8),
            Text('نراجع الطلب خلال 24 ساعة ونتأكد من صفحتك.', style: _t(12.5, FontWeight.w500, context.col.ink3)),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: _PrimaryButton(label: 'أرسل الطلب', busy: _busy, onTap: _submit),
        ),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// S16 · Dashboard
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class _RsDashboard extends ConsumerStatefulWidget {
  final RsMe me;
  const _RsDashboard({required this.me});
  @override
  ConsumerState<_RsDashboard> createState() => _RsDashboardState();
}

class _RsDashboardState extends ConsumerState<_RsDashboard> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final s = me.store!;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        // Header: her mark + name, «لوحة التحكم» (board), settings.
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
          child: Row(children: [
            const _RsBack(),
            _StoreMark(store: s, size: 40),
            const SizedBox(width: 10),
            Expanded(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(20, FontWeight.w900, context.col.ink0))),
            Text('لوحة التحكم', style: _t(13, FontWeight.w500, context.col.ink3)),
            IconButton(
              tooltip: 'إعدادات المتجر',
              icon: Icon(Icons.tune_rounded, color: context.col.ink0),
              onPressed: () => safePush(context, '/business/store/settings'),
            ),
          ]),
        ),
        _StoreLinkRow(store: s),
        if (s.paused || s.shop.suspended || s.shop.problem != null || s.test)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _Notice(
              text: s.paused
                  ? 'متجرك موقوف مؤقتاً، تواصل مع فريق باهي'
                  : s.shop.suspended
                      ? 'متجرك موقوف مؤقتاً، سيتواصل معك فريق باهي'
                      : s.shop.problem ?? 'متجر تجريبي: طلباته لا تُنفَّذ ولا يُخصم أي مبلغ',
              warn: !s.test || s.paused || s.shop.suspended,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(children: [
            for (final (i, label) in const [(0, 'المنتجات'), (1, 'الطلبات'), (2, 'أرباحي')]) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tab = i),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _tab == i ? _navy2 : (context.isDark ? context.col.surfaceSoft : const Color(0xFFF2F4F5)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(label, style: _t(15, FontWeight.w800, _tab == i ? Colors.white : context.col.ink0)),
                  ),
                ),
              ),
            ],
          ]),
        ),
        // IndexedStack: a tab keeps its list and scroll when she switches away and back, instead of reloading every
        // pick page on each switch (audit 2026-12-16: request volume against the 60/min limit).
        Expanded(
          child: IndexedStack(index: _tab, children: [
            _RsProductsTab(me: me),
            const _RsOrdersTab(),
            _RsEarningsTab(me: me),
          ]),
        ),
        // «أرباحك هذا الشهر» (board).
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: _navy2, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(child: Text('أرباحك هذا الشهر', style: _t(15, FontWeight.w600, Colors.white))),
                _money(context, me.monthProfit, 26, const Color(0xFF6FE3EA)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _StoreMark extends StatelessWidget {
  final RsStore store;
  final double size;
  const _StoreMark({required this.store, this.size = 40});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: store.logo != null
            ? CachedNetworkImage(imageUrl: store.logo!, width: size, height: size, fit: BoxFit.cover, memCacheWidth: (size * 3).toInt())
            : Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                color: _hex(store.color),
                child: Text(_initial(store.name), style: _t(size * 0.45, FontWeight.w900, Colors.white)),
              ),
      );
}

class _StoreLinkRow extends StatelessWidget {
  final RsStore store;
  const _StoreLinkRow({required this.store});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: Row(children: [
          Icon(Icons.link_rounded, size: 18, color: context.col.ink3),
          const SizedBox(width: 6),
          Expanded(
            child: Text(store.url.replaceFirst('https://', ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.end,
                style: _t(13.5, FontWeight.w700, _tealDeep)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'نسخ الرابط',
            icon: Icon(Icons.copy_rounded, size: 19, color: context.col.ink2),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: store.url));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ رابط متجرك')));
            },
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'مشاركة',
            icon: Icon(Icons.ios_share_rounded, size: 19, color: context.col.ink2),
            onPressed: () => SharePlus.instance.share(ShareParams(text: 'تسوّق من ${store.name}: ${store.url}')),
          ),
          // Share kit (board kit-7): white-label posts of her picks, with her name, colour and link.
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'منشورات متجرك',
            icon: Icon(Icons.auto_awesome_mosaic_outlined, size: 19, color: context.col.ink2),
            onPressed: () => _openShopPosts(context, store),
          ),
        ]),
      );
}

class _Notice extends StatelessWidget {
  final String text;
  final bool warn;
  const _Notice({required this.text, this.warn = true});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          // Dark mode: a faint tint with the same outline, not a bright cream / tiffany box on black.
          color: (warn ? const Color(0xFFFFF6E5) : _tealSoft).withValues(alpha: context.isDark ? 0.1 : 1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: warn ? const Color(0xFFF2D49B) : const Color(0xFFB8EEF1)),
        ),
        child: Text(text,
            style: _t(13, FontWeight.w600,
                context.isDark ? (warn ? const Color(0xFFF2D49B) : const Color(0xFFB8EEF1)) : (warn ? const Color(0xFF8A5A00) : _tealDeep),
                h: 1.5)),
      );
}

// ── المنتجات ───────────────────────────────────────────────────────────────────────────────────────────────

class _RsProductsTab extends ConsumerStatefulWidget {
  final RsMe me;
  const _RsProductsTab({required this.me});
  @override
  ConsumerState<_RsProductsTab> createState() => _RsProductsTabState();
}

class _RsProductsTabState extends ConsumerState<_RsProductsTab> {
  List<RsProduct>? _items;
  int _unavailable = 0;
  String? _error;
  int? _markup;
  bool _savingMarkup = false;

  @override
  void initState() {
    super.initState();
    _markup = widget.me.store!.defaultMarkup;
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await RsApi.allPicks();
      if (mounted)
        setState(() {
          _items = r.items;
          _unavailable = r.unavailable;
          _error = null;
        });
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    }
  }

  Future<void> _setStoreMarkup(int v) async {
    if (_savingMarkup || v == _markup) return;
    final old = _markup;
    setState(() {
      _markup = v;
      _savingMarkup = true;
    });
    try {
      await RsApi.update({'default_markup': v});
      ref.invalidate(rsMeProvider);
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _markup = old);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
      }
    } finally {
      if (mounted) setState(() => _savingMarkup = false);
    }
  }

  Future<void> _reorder(int from, int to) async {
    final list = [...?_items];
    if (to > from) to -= 1;
    list.insert(to, list.removeAt(from));
    setState(() => _items = list);
    try {
      await RsApi.arrange(order: list.map((p) => p.id).toList());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
      _load();
    }
  }

  Future<void> _open(RsProduct p) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _PickSheet(
        p: p,
        me: widget.me,
        storeMarkup: _markup ?? widget.me.store!.defaultMarkup,
        featured: (_items ?? const []).where((x) => x.featured).map((x) => x.id).toList(),
        first: _items?.isNotEmpty == true && _items!.first.id == p.id,
        order: (_items ?? const []).map((x) => x.id).toList(),
      ),
    );
    if (changed == true) {
      ref.invalidate(rsMeProvider);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final items = _items;
    final header = <Widget>[
      // «هامش الربح العام» (board).
      Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.col.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.col.border, width: 1.2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Text('هامش الربح العام', style: _t(17, FontWeight.w900, context.col.ink0)),
            ),
            for (final v in [for (var x = 5; x <= me.maxMarkup; x += 5) x]) ...[
              GestureDetector(
                onTap: () => _setStoreMarkup(v),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _markup == v ? AppColors.primary : (context.isDark ? context.col.surfaceSoft : const Color(0xFFF2F4F5)),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text('+$v%',
                      textDirection: TextDirection.ltr, style: _t(13.5, FontWeight.w800, _markup == v ? Colors.white : context.col.ink0)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          Text('أو حدّد الربح لكل منتج على حدة. يُحسب ربحك بالدينار الكامل مقرّباً إلى الأدنى، والحد الأقصى ${pctL(me.maxMarkup)}+',
              style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.5)),
        ]),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 4, 4),
        child: Row(children: [
          Expanded(child: Text('منتجات متجرك', style: _t(18, FontWeight.w900, context.col.ink0))),
          TextButton(
            onPressed: () async {
              final added = await safePush<bool>(context, '/business/store/add');
              if (added == true) {
                ref.invalidate(rsMeProvider);
                _load();
              }
            },
            child: Text('+ إضافة منتجات', style: _t(14, FontWeight.w800, AppColors.teal700)),
          ),
        ]),
      ),
      if (items != null && items.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            'اضغط على المنتج لتحديد ربحه أو إظهاره في واجهة المتجر (حتى ${me.store!.featuredMax})، واضغط مطولاً واسحبه لترتيب متجرك.'
            '${_unavailable == 1 ? ' منتج واحد غير متوفر حالياً ومخفي، ويظهر تلقائياً إذا توفر من جديد.' : _unavailable == 2 ? ' منتجان غير متوفرين حالياً ومخفيان، ويظهران تلقائياً إذا توفرا من جديد.' : _unavailable > 10 ? ' $_unavailable منتجاً غير متوفرة حالياً ومخفية، وتظهر تلقائياً إذا توفرت من جديد.' : _unavailable > 2 ? ' $_unavailable منتجات غير متوفرة حالياً ومخفية، وتظهر تلقائياً إذا توفرت من جديد.' : ''}',
            style: _t(12, FontWeight.w500, context.col.ink3, h: 1.5),
          ),
        ),
    ];
    if (items == null) {
      return ListView(children: [
        ...header,
        Padding(
          padding: const EdgeInsets.all(30),
          child: Center(
            child: _error != null
                ? TextButton(onPressed: _load, child: Text('$_error\nإعادة المحاولة', textAlign: TextAlign.center))
                : const CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
      ]);
    }
    if (items.isEmpty) {
      return ListView(children: [
        ...header,
        _RsEmpty(
          icon: Icons.add_shopping_cart_rounded,
          text: 'لم تضف منتجات بعد. اختر من الأكثر مبيعاً في باهي لتبدأ.',
          action: 'إضافة منتجات',
          onTap: () async {
            final added = await safePush<bool>(context, '/business/store/add');
            if (added == true) _load();
          },
        ),
      ]);
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ReorderableListView.builder(
        header: Column(children: header),
        padding: const EdgeInsets.only(bottom: 8),
        buildDefaultDragHandles: false,
        itemCount: items.length,
        onReorder: _reorder,
        itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
          key: ValueKey(items[i].id),
          index: i,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _PickCard(p: items[i], onTap: () => _open(items[i])),
          ),
        ),
      ),
    );
  }
}

class _RsEmpty extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onTap;
  const _RsEmpty({required this.icon, required this.text, this.action, this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 30, 32, 30),
        child: Column(children: [
          Icon(icon, size: 44, color: context.col.ink4),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: _t(14, FontWeight.w500, context.col.ink2, h: 1.6)),
          if (action != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(shape: const StadiumBorder(), side: const BorderSide(color: AppColors.primary)),
              child: Text(action!, style: _t(14, FontWeight.w800, AppColors.teal700)),
            ),
          ],
        ]),
      );
}

/// One product row (board): photo · name · سعر البيع / ربحك · her % chip.
class _PickCard extends StatelessWidget {
  final RsProduct p;
  final VoidCallback? onTap;
  final Widget? trailing;
  const _PickCard({required this.p, this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.col.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.col.border, width: 1.2),
          ),
          child: Row(children: [
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 74,
                  height: 74,
                  color: const Color(0xFFF2F4F5),
                  child: p.image == null ? null : CachedNetworkImage(imageUrl: p.image!, fit: BoxFit.contain, memCacheWidth: 220),
                ),
              ),
              if (p.featured)
                const PositionedDirectional(top: 4, start: 4, child: Icon(Icons.star_rounded, size: 20, color: AppColors.gold)),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(14.5, FontWeight.w800, context.col.ink0, h: 1.35)),
                const SizedBox(height: 6),
                // Wraps on a narrow phone (iPhone SE) instead of overflowing past the % pill.
                Wrap(spacing: 18, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.end, children: [
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.hasSizes ? 'سعر البيع يبدأ من' : 'سعر البيع', style: _t(11.5, FontWeight.w500, context.col.ink3)),
                    _money(context, p.price, 19, context.col.ink0),
                  ]),
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ربحك', style: _t(11.5, FontWeight.w500, context.col.ink3)),
                    _money(context, p.profit, 19, AppColors.success),
                  ]),
                  if (!p.inStock) Text('غير متوفر', style: _t(11.5, FontWeight.w700, AppColors.danger)),
                ]),
              ]),
            ),
            trailing ??
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: _tealSoft, borderRadius: BorderRadius.circular(9999)),
                  child: Text('+${p.markup}%', textDirection: TextDirection.ltr, style: _t(13, FontWeight.w800, _tealDeep)),
                ),
          ]),
        ),
      );
}

/// One product: her % for it, show it on the store's front, move it to the top, take it off her store.
class _PickSheet extends StatefulWidget {
  final RsProduct p;
  final RsMe me;
  final int storeMarkup;
  final List<int> featured, order;
  final bool first;
  const _PickSheet(
      {required this.p, required this.me, required this.storeMarkup, required this.featured, required this.order, required this.first});
  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  late int? _own = widget.p.ownMarkup ? widget.p.markup : null;
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final base = p.basePrice ?? (p.price - p.profit);
    final pctNow = _own ?? widget.storeMarkup;
    // Same as the server (Reseller::unitMarkup): rounded DOWN. round() showed 1 د.ل more on many prices (audit 16 Dec).
    final profit = (base * pctNow / 100 + 1e-9).floor();
    final isFeatured = widget.featured.contains(p.id);
    final max = widget.me.store!.featuredMax;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
          const SizedBox(height: 16),
          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(17, FontWeight.w900, context.col.ink0, h: 1.4)),
          const SizedBox(height: 14),
          Text('ربحك من هذا المنتج', style: _t(14, FontWeight.w700, context.col.ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _chip(context, 'الهامش العام (${pctL(widget.storeMarkup)}+)', _own == null, () => setState(() => _own = null)),
            for (var v = 0; v <= widget.me.maxMarkup; v += 5) _chip(context, '+$v%', _own == v, () => setState(() => _own = v), ltr: true),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Text(p.hasSizes ? 'يبدأ من  ' : 'سعر البيع  ', style: _t(13, FontWeight.w500, context.col.ink3)),
            _money(context, base + profit, 18, context.col.ink0),
            const SizedBox(width: 18),
            Text('ربحك  ', style: _t(13, FontWeight.w500, context.col.ink3)),
            _money(context, profit, 18, AppColors.success),
          ]),
          if (p.hasSizes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('للمنتج عدة مقاسات، يُحسب الربح لكل مقاس بالنسبة نفسها.', style: _t(11.5, FontWeight.w500, context.col.ink3)),
            ),
          const SizedBox(height: 14),
          _PrimaryButton(
            label: 'حفظ',
            busy: _busy,
            onTap: () => _run(() => RsApi.setMarkup(p.id, _own)),
          ),
          const SizedBox(height: 6),
          Divider(color: context.col.border),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(isFeatured ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.gold),
            title: Text(isFeatured ? 'إزالة من واجهة المتجر' : 'إظهار في واجهة المتجر', style: _t(15, FontWeight.w700, context.col.ink0)),
            subtitle: Text('${widget.featured.length} من $max', style: _t(12, FontWeight.w500, context.col.ink3)),
            onTap: _busy
                ? null
                : () {
                    if (!isFeatured && widget.featured.length >= max) {
                      setState(() => _error = 'يمكنك إظهار $max منتجات فقط في الواجهة، أزل منتجاً أولاً');
                      return;
                    }
                    _run(() => RsApi.arrange(
                        featured: isFeatured ? (widget.featured.where((x) => x != p.id).toList()) : [...widget.featured, p.id]));
                  },
          ),
          if (!widget.first)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.vertical_align_top_rounded, color: context.col.ink0),
              title: Text('نقل إلى أول المتجر', style: _t(15, FontWeight.w700, context.col.ink0)),
              onTap: _busy ? null : () => _run(() => RsApi.arrange(order: [p.id, ...widget.order.where((x) => x != p.id)])),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            title: Text('إزالة من متجري', style: _t(15, FontWeight.w700, AppColors.danger)),
            onTap: _busy ? null : () => _run(() => RsApi.remove(p.id)),
          ),
          if (_error != null) Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
        ]),
      ),
    );
  }
}

Widget _chip(BuildContext context, String label, bool on, VoidCallback onTap, {bool ltr = false}) => GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? AppColors.chipSelectedBg(context) : context.col.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: on ? AppColors.chipSelectedBorder(context) : context.col.border),
        ),
        child: Text(label,
            textDirection: ltr ? TextDirection.ltr : null, style: _t(13.5, FontWeight.w700, on ? Colors.white : context.col.ink0)),
      ),
    );

// ── الطلبات ────────────────────────────────────────────────────────────────────────────────────────────────

class _RsOrdersTab extends ConsumerStatefulWidget {
  const _RsOrdersTab();
  @override
  ConsumerState<_RsOrdersTab> createState() => _RsOrdersTabState();
}

class _RsOrdersTabState extends ConsumerState<_RsOrdersTab> {
  final _items = <RsOrder>[];
  final _busy = <int>{}; // orders with a confirm/cancel on its way: their buttons wait (no double post)
  int _page = 0, _last = 1, _gen = 0;
  bool _loading = false;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _more();
    // The 3-hour confirm window: the card's actions close by themselves at the deadline, without a manual refresh.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _items.any((o) => o.needsConfirm)) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    _gen++; // a page still on its way from before the reload is dropped, not appended to the fresh list
    _items.clear();
    _page = 0;
    _last = 1;
    _loading = false;
    _error = null;
    await _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _last) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final r = await RsApi.orders(page: _page + 1);
      if (mounted && gen == _gen)
        setState(() {
          _items.addAll(r.items);
          _page = r.page;
          _last = r.lastPage;
          _error = null;
        });
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  Future<void> _act(RsOrder o, bool confirm) async {
    if (!confirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('إلغاء الطلب ${o.number}؟', style: _t(17, FontWeight.w800, c.col.ink0)),
          content: Text('يُلغى الطلب ولا يُرسل إلى العميل.', style: _t(14, FontWeight.w500, c.col.ink2)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
            TextButton(
                onPressed: () => Navigator.pop(c, true), child: const Text('إلغاء الطلب', style: TextStyle(color: AppColors.danger))),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (_busy.contains(o.id)) return;
    setState(() => _busy.add(o.id));
    try {
      confirm ? await RsApi.confirm(o.id) : await RsApi.decline(o.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(confirm ? 'تم تأكيد الطلب' : 'تم إلغاء الطلب')));
      ref.invalidate(rsMeProvider);
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
    } finally {
      if (mounted) setState(() => _busy.remove(o.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _reload,
        child: ListView(children: [
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
          else if (_error != null)
            Padding(
                padding: const EdgeInsets.all(30),
                child: Center(child: TextButton(onPressed: _reload, child: Text('$_error\nإعادة المحاولة', textAlign: TextAlign.center))))
          else
            const _RsEmpty(icon: Icons.receipt_long_outlined, text: 'لا توجد طلبات بعد. شارك رابط متجرك ليبدأ عملاؤك بالطلب.'),
        ]),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          // After a failed page, wait for her tap on «إعادة المحاولة»: no request on every scroll event.
          if (_error == null && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
          return false;
        },
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          itemCount: _items.length + (_page < _last ? 1 : 0),
          itemBuilder: (_, i) => i >= _items.length
              ? (_error != null && !_loading
                  ? Center(
                      child: TextButton(
                          onPressed: () {
                            setState(() => _error = null);
                            _more();
                          },
                          child: Text('$_error\nإعادة المحاولة', textAlign: TextAlign.center)))
                  : const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: AppColors.primary))))
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child:
                      _OrderCard(o: _items[i], busy: _busy.contains(_items[i].id), onAct: (c) => _act(_items[i], c), onChanged: _reload)),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final RsOrder o;
  final bool busy;
  final void Function(bool confirm) onAct;
  final VoidCallback onChanged;
  const _OrderCard({required this.o, this.busy = false, required this.onAct, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    // Past the deadline the server cancels it (sweep): the actions close here at once, not at the next refresh.
    final expired = o.needsConfirm && o.confirmBy != null && DateTime.now().isAfter(o.confirmBy!);
    // An approved/completed exchange sets the order to returned / partial_return: it WAS delivered (audit 16 Dec).
    final exchanged = const ['approved', 'completed'].contains(o.issue.status);
    final sc = exchanged ? AppColors.success : _orderStatusColor(o.needsConfirm ? 'awaiting_you' : o.status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.col.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: o.needsConfirm ? const Color(0xFFF2D49B) : context.col.border, width: o.needsConfirm ? 1.6 : 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('طلب ${o.shopOrderNumber != null ? '#${o.shopOrderNumber}' : o.number}',
                style: _t(15.5, FontWeight.w900, context.col.ink0)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: sc.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(9999)),
            child: Text(
                o.needsConfirm
                    ? 'بانتظار تأكيدك'
                    : exchanged
                        ? 'تم التسليم · استُبدل منتج'
                        : _orderStatus(o.status),
                style: _t(12, FontWeight.w800, sc)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          [if (o.date != null) '${_dmy(o.date!)} · ${_hm(o.date!)}', _payLabel(o.paymentMethod)].join(' · '),
          style: _t(12, FontWeight.w500, context.col.ink3),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.person_outline_rounded, size: 18, color: context.col.ink2),
          const SizedBox(width: 6),
          Expanded(
            child: Text([o.customer ?? '', if (o.city != null) o.city!].where((x) => x.isNotEmpty).join(' · '),
                style: _t(14, FontWeight.w700, context.col.ink0)),
          ),
          if (o.phone != null) Text(o.phone!, textDirection: TextDirection.ltr, style: _t(13, FontWeight.w600, context.col.ink2)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: o.items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final it = o.items[i];
              return Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 48,
                    height: 48,
                    color: const Color(0xFFF2F4F5),
                    child: it.image == null ? null : CachedNetworkImage(imageUrl: it.image!, fit: BoxFit.contain, memCacheWidth: 150),
                  ),
                ),
                if (it.qty > 1)
                  PositionedDirectional(
                    bottom: 2,
                    end: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: _navy2, borderRadius: BorderRadius.circular(9999)),
                      child: Text('×${it.qty}', style: _t(10, FontWeight.w800, Colors.white)),
                    ),
                  ),
              ]);
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Text('الإجمالي  ', style: _t(12.5, FontWeight.w500, context.col.ink3)),
          _money(context, o.total, 17, context.col.ink0),
          const Spacer(),
          // A cancelled / failed / undelivered order earns nothing: no «ربحك المتوقع» on it (audit 16 Dec).
          if (o.profit < 0)
            Text('خُصم ${_lyd(context, -o.profit)} (رسوم توصيل طلب مرفوض)', style: _t(12.5, FontWeight.w700, AppColors.danger))
          else if (o.profitStatus != 'none' &&
              !(o.profitStatus == 'expected' &&
                  const ['cancelled', 'refunded', 'failed', 'returned', 'returned_to_vendor'].contains(o.status))) ...[
            Text(o.profitStatus == 'expected' ? 'ربحك المتوقع  ' : 'ربحك  ', style: _t(12.5, FontWeight.w500, context.col.ink3)),
            _money(context, o.profit, 17, AppColors.success),
          ],
        ]),
        if (expired) ...[
          const SizedBox(height: 12),
          const _Notice(text: 'انتهت مهلة التأكيد، ويُلغى الطلب تلقائياً.'),
        ],
        if (o.needsConfirm && !expired) ...[
          const SizedBox(height: 12),
          _Notice(
            text: 'اتصل بالعميل وأكّد الطلب${o.confirmBy != null ? ' قبل ${_deadline(o.confirmBy!)}' : ''}، وإلا يُلغى تلقائياً.',
          ),
          const SizedBox(height: 10),
          Row(children: [
            if (o.phone != null) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('tel:${o.phone}')),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: Text('اتصال', style: _t(14, FontWeight.w800, context.col.ink0)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.col.ink0,
                    minimumSize: const Size(0, 44),
                    side: BorderSide(color: context.col.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: ElevatedButton(
                onPressed: busy ? null : () => onAct(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('تأكيد الطلب', style: _t(14, FontWeight.w800, Colors.white)),
              ),
            ),
            const SizedBox(width: 4),
            TextButton(onPressed: busy ? null : () => onAct(false), child: Text('إلغاء', style: _t(14, FontWeight.w700, AppColors.danger))),
          ]),
        ],
        if (o.issue.status != null) ...[
          const SizedBox(height: 12),
          _IssueStatus(issue: o.issue),
        ],
        if (o.issue.canReport) ...[
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () async {
                final sent = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: context.col.surface,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
                  builder: (_) => _IssueSheet(o: o),
                );
                if (sent == true && context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('أرسلنا طلب الاستبدال، وسنراجعه ونبلغك بالنتيجة')));
                  onChanged();
                }
              },
              icon: Icon(Icons.report_gmailerrorred_rounded, size: 19, color: context.col.ink2),
              label: Text('منتج خاطئ أو تالف؟', style: _t(13.5, FontWeight.w700, context.col.ink2)),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Where her exchange request stands.
class _IssueStatus extends StatelessWidget {
  final RsIssue issue;
  const _IssueStatus({required this.issue});
  @override
  Widget build(BuildContext context) {
    final st = issue.status!;
    final (String text, bool warn) = switch (st) {
      'pending' => ('طلب الاستبدال قيد المراجعة', true),
      'approved' || 'collection_assigned' || 'collected' || 'dropped' => (
          'تمت الموافقة على الاستبدال: سيستلم المندوب المنتج من عميلك ويسلّمه البديل دون أي مبلغ'
              '${issue.replacementNumber != null ? '. رقم طلب البديل \u2066${issue.replacementNumber}\u2069' : ''}',
          false
        ),
      'completed' => ('تم استبدال المنتج', false),
      'rejected' => ('لم تتم الموافقة على طلب الاستبدال${issue.note != null ? ': ${issue.note}' : ''}', true),
      _ => ('أُلغي طلب الاستبدال', true),
    };
    return _Notice(text: text, warn: warn);
  }
}

/// «منتج خاطئ أو تالف؟»: the one case an order of hers is not final (Emad 16 Dec). Same item, staff approve, never a refund.
class _IssueSheet extends StatefulWidget {
  final RsOrder o;
  const _IssueSheet({required this.o});
  @override
  State<_IssueSheet> createState() => _IssueSheetState();
}

class _IssueSheetState extends State<_IssueSheet> {
  static const _reasons = [
    ('wrong_item', 'وصل منتج خاطئ'),
    ('damaged', 'وصل تالفاً أو به عيب'),
    ('not_as_described', 'لا يطابق الوصف'),
    ('expired', 'منتهي الصلاحية'),
  ];
  String? _reason, _error;
  final _qty = <int, int>{};
  final _photos = <String>[];
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final lines = widget.o.items.where((i) => i.returnable > 0).toList();
    if (lines.length == 1) _qty[lines.first.id] = 1;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    final left = 5 - _photos.length;
    if (left <= 0) return;
    // image_picker refuses a multi-pick limit under 2, so the last free slot takes one photo.
    final picked = left == 1
        ? [if (await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85) case final f?) f]
        : await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 85, limit: left);
    if (picked.isEmpty || !mounted) return;
    setState(() => _photos.addAll(picked.take(5 - _photos.length).map((f) => f.path)));
  }

  Future<void> _send() async {
    if (_reason == null) return setState(() => _error = 'اختر المشكلة');
    if (_qty.isEmpty) return setState(() => _error = 'اختر المنتج');
    if (_note.text.trim().length < 5) return setState(() => _error = 'اكتب ما المشكلة في المنتج');
    if (_photos.isEmpty) return setState(() => _error = 'أضف صورة واحدة على الأقل توضح المشكلة');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await RsApi.reportIssue(widget.o.id, reason: _reason!, note: _note.text.trim(), lines: _qty, photos: _photos);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.o.items.where((i) => i.returnable > 0).toList();
    final by = widget.o.issue.reportBy;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
            const SizedBox(height: 16),
            Text('منتج خاطئ أو تالف', style: _t(21, FontWeight.w900, context.col.ink0)),
            const SizedBox(height: 6),
            Text(
              'جميع الطلبات نهائية، إلا إذا وصل المنتج خاطئاً أو تالفاً أو به عيب. نراجع طلبك، وعند الموافقة يُستبدل بالمنتج نفسه دون أي مبلغ، '
              'ولا يُسترد ثمنه.${by != null ? ' آخر موعد للطلب: ${_dmy(by)} ${_hm(by)}.' : ''}',
              style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.6),
            ),
            const SizedBox(height: 16),
            Text('ما المشكلة؟', style: _t(15, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (k, label) in _reasons) _chip(context, label, _reason == k, () => setState(() => _reason = k)),
            ]),
            const SizedBox(height: 16),
            Text('المنتج', style: _t(15, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 6),
            for (final it in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Checkbox(
                    value: _qty.containsKey(it.id),
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => v == true ? _qty[it.id] = 1 : _qty.remove(it.id)),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 40,
                      height: 40,
                      color: const Color(0xFFF2F4F5),
                      child: it.image == null ? null : CachedNetworkImage(imageUrl: it.image!, fit: BoxFit.contain, memCacheWidth: 120),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                      child:
                          Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(13.5, FontWeight.w600, context.col.ink0))),
                  if (_qty.containsKey(it.id) && it.returnable > 1) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove_rounded, size: 18),
                      onPressed: _qty[it.id]! > 1 ? () => setState(() => _qty[it.id] = _qty[it.id]! - 1) : null,
                    ),
                    Text('${_qty[it.id]}', style: _t(14, FontWeight.w800, context.col.ink0)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      onPressed: _qty[it.id]! < it.returnable ? () => setState(() => _qty[it.id] = _qty[it.id]! + 1) : null,
                    ),
                  ],
                ]),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 3,
              maxLength: 600,
              style: _t(14.5, FontWeight.w500, context.col.ink0, h: 1.5),
              decoration: InputDecoration(
                labelText: 'صف المشكلة (وإن كان خاطئاً، ما الذي طلبه العميل)',
                alignLabelWithHint: true,
                labelStyle: _t(13, FontWeight.w500, context.col.ink3),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
              ),
            ),
            Text('صور المنتج (حتى 5)', style: _t(15, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (i, p) in _photos.indexed)
                Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(p), width: 64, height: 64, fit: BoxFit.cover)),
                  PositionedDirectional(
                    top: 2,
                    end: 2,
                    child: GestureDetector(
                      onTap: () => setState(() => _photos.removeAt(i)),
                      child: const CircleAvatar(
                          radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 13, color: Colors.white)),
                    ),
                  ),
                ]),
              if (_photos.length < 5)
                GestureDetector(
                  onTap: _addPhotos,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.col.border, width: 1.2),
                    ),
                    child: Icon(Icons.add_a_photo_outlined, color: context.col.ink3),
                  ),
                ),
            ]),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
            ],
            const SizedBox(height: 18),
            _PrimaryButton(label: 'إرسال طلب الاستبدال', busy: _busy, onTap: _send),
          ]),
        ),
      ),
    );
  }
}

// ── أرباحي ─────────────────────────────────────────────────────────────────────────────────────────────────

class _RsEarningsTab extends ConsumerWidget {
  final RsMe me;
  const _RsEarningsTab({required this.me});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warn = me.refusalOrders > 0 && me.refusalRate >= me.refusalWarn;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(rsMeProvider.future),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy, Color(0xFF14405C)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('رصيدك', style: _t(13, FontWeight.w500, Colors.white70)),
                  _money(context, me.balance, 38, Colors.white),
                ]),
              ),
              Column(children: [
                Text('قيد الانتظار', style: _t(13, FontWeight.w500, Colors.white70)),
                _money(context, me.pending, 26, const Color(0xFF6FE3EA), w: FontWeight.w800),
              ]),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: me.balance > 0 ? () => _showRsWithdraw(context, ref, me) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: Colors.white24,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('سحب الأرباح', style: _t(16, FontWeight.w800, Colors.white)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          // One height for the three boxes, whatever each label's line height (they differed by a few px).
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _Stat(label: 'الطلبات', value: '${me.orders}')),
            const SizedBox(width: 10),
            Expanded(child: _Stat(label: 'تم تسليمها', value: '${me.delivered}')),
            const SizedBox(width: 10),
            Expanded(child: _Stat(label: 'تم سحبه (د.ل)', value: '${me.paidOut}')),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.col.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: warn ? const Color(0xFFF2D49B) : context.col.border, width: 1.2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('نسبة الطلبات المرفوضة عند التسليم', style: _t(14, FontWeight.w800, context.col.ink0))),
              Text(pctL(me.refusalRate), style: _t(18, FontWeight.w900, warn ? const Color(0xFFB7791F) : context.col.ink0)),
            ]),
            const SizedBox(height: 6),
            Text(
              '${_rsLastOrders(me.refusalOrders < me.refusalWindow ? me.refusalOrders : me.refusalWindow)}، المرفوضة أو التي لم يُجب فيها العميل. '
              'إذا تجاوزت ${pctL(me.refusalLimit)} بعد ${me.refusalMin} طلبات على الأقل، تُخصم رسوم توصيل الطلبات المرفوضة من أرباحك. '
              'أكّد الطلبات مع عملائك قبل إرسالها لتجنّب الرفض.',
              style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.5),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        // Bullets as rows: a wrapped line starts under its text, not under the dot.
        for (final line in [
          'ربحك هو الفرق بين سعر البيع في متجرك وسعر باهي، بالدينار الكامل.',
          'يُضاف ربح الطلب إلى «قيد الانتظار» عند تسليمه، ثم يصبح متاحاً للسحب.',
          'السحب إلى محفظتك في باهي فوراً مع ${pctL(me.walletBonus)}+، أو إلى حسابك المصرفي يوم السبت (الحد الأدنى ${me.bankMin} د.ل).',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('•  ', style: _t(12.5, FontWeight.w700, context.col.ink2, h: 1.7)),
              Expanded(child: Text(line, style: _t(12.5, FontWeight.w500, context.col.ink2, h: 1.7))),
            ]),
          ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: context.col.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.col.border, width: 1.2),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(value, style: _t(20, FontWeight.w900, context.col.ink0)),
          Text(label, style: _t(12, FontWeight.w500, context.col.ink3)),
        ]),
      );
}

Future<void> _showRsWithdraw(BuildContext context, WidgetRef ref, RsMe me) async {
  final done = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.col.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _RsWithdrawSheet(me: me),
  );
  if (done == null || !context.mounted) return;
  ref.invalidate(rsMeProvider);
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(done == 'wallet' ? 'أُضيفت أرباحك إلى محفظتك' : 'سيصلك التحويل إلى حسابك المصرفي يوم السبت')));
}

class _RsWithdrawSheet extends StatefulWidget {
  final RsMe me;
  const _RsWithdrawSheet({required this.me});
  @override
  State<_RsWithdrawSheet> createState() => _RsWithdrawSheetState();
}

class _RsWithdrawSheetState extends State<_RsWithdrawSheet> {
  String _method = 'wallet';
  bool _busy = false, _askBank = false;
  String? _error;
  final _iban = TextEditingController(), _holder = TextEditingController(), _bank = TextEditingController();

  @override
  void dispose() {
    _iban.dispose();
    _holder.dispose();
    _bank.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final me = widget.me;
    if (_method == 'bank') {
      if (me.balance < me.bankMin) return setState(() => _error = 'الحد الأدنى للسحب إلى الحساب المصرفي ${me.bankMin} د.ل');
      if (!me.hasBank && !_askBank) return setState(() => _askBank = true);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await RsApi.withdraw(
        method: _method,
        iban: _askBank ? _iban.text.replaceAll(' ', '').toUpperCase() : null,
        holder: _askBank ? _holder.text.trim() : null,
        bank: _askBank ? _bank.text.trim() : null,
      );
      if (mounted) Navigator.pop(context, _method);
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final toWallet = (me.balance * (1 + me.walletBonus / 100)).floor();
    final label = _askBank
        ? 'تأكيد وسحب ${me.balance} د.ل'
        : _method == 'wallet'
            ? 'سحب $toWallet د.ل إلى المحفظة'
            : 'سحب ${me.balance} د.ل إلى حسابي المصرفي';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
            const SizedBox(height: 18),
            Text('سحب الأرباح', style: _t(22, FontWeight.w900, context.col.ink0)),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('المتاح للسحب:  ', style: _t(15, FontWeight.w500, context.col.ink2)),
              _money(context, me.balance, 18, context.col.ink0),
            ]),
            const SizedBox(height: 18),
            if (!_askBank) ...[
              _Option(
                selected: _method == 'wallet',
                title: 'إلى محفظتك في باهي',
                sub: 'تُضاف فوراً لتتسوق بها في باهي',
                badge: '+${pctL(me.walletBonus)}',
                trailing: _money(context, toWallet, 24, context.col.ink0),
                onTap: () => setState(() => _method = 'wallet'),
              ),
              const SizedBox(height: 12),
              _Option(
                selected: _method == 'bank',
                title: 'إلى حسابي المصرفي',
                sub: me.hasBank && me.ibanLast4 != null
                    ? 'يوم السبت · الحد الأدنى ${me.bankMin} د.ل · ****${me.ibanLast4}'
                    : 'يوم السبت · الحد الأدنى ${me.bankMin} د.ل',
                icon: Icons.account_balance_outlined,
                trailing: _money(context, me.balance, 24, context.col.ink0),
                onTap: () => setState(() => _method = 'bank'),
              ),
            ] else ...[
              Text('بيانات حسابك المصرفي', style: _t(16, FontWeight.w800, context.col.ink0)),
              const SizedBox(height: 10),
              _Field(ctrl: _holder, label: 'اسم صاحب الحساب'),
              const SizedBox(height: 10),
              _Field(ctrl: _bank, label: 'اسم المصرف'),
              const SizedBox(height: 10),
              _Field(ctrl: _iban, label: 'رقم الحساب الدولي IBAN', ltr: true),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
            ],
            const SizedBox(height: 22),
            _PrimaryButton(label: label, busy: _busy, onTap: _submit),
          ]),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// /business/store/add · choose products
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class ResellerAddProductsScreen extends ConsumerStatefulWidget {
  const ResellerAddProductsScreen({super.key});
  @override
  ConsumerState<ResellerAddProductsScreen> createState() => _ResellerAddProductsScreenState();
}

class _ResellerAddProductsScreenState extends ConsumerState<ResellerAddProductsScreen> {
  final _q = TextEditingController();
  final _items = <RsProduct>[];
  final _chosen = <int>{};
  String _collection = 'best';
  int _page = 0, _last = 1, _gen = 0;
  bool _loading = false, _saving = false, _failed = false;
  Timer? _deb;

  @override
  void initState() {
    super.initState();
    _more();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _restart() {
    _gen++;
    setState(() {
      _items.clear();
      _page = 0;
      _last = 1;
      _loading = false;
      _failed = false;
    });
    _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _last) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final r = await RsApi.catalog(page: _page + 1, search: _q.text, collection: _collection);
      if (!mounted || gen != _gen) return;
      setState(() {
        _items.addAll(r.items);
        _page = r.page;
        _last = r.lastPage;
      });
    } catch (e) {
      // One message, then wait for her retry: no request (and snackbar) on every scroll event.
      if (mounted && gen == _gen) {
        setState(() => _failed = true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
      }
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_chosen.isEmpty) return;
    setState(() => _saving = true);
    try {
      final n = await RsApi.addPicks(_chosen.toList());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(n == 1 ? 'أُضيف منتج واحد إلى متجرك' : 'أُضيف ${_products(n)} إلى متجرك')));
      context.pop(true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('إضافة منتجات', style: _t(18, FontWeight.w800, context.col.ink0)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: TextField(
            controller: _q,
            onChanged: (_) {
              _deb?.cancel();
              _deb = Timer(const Duration(milliseconds: 450), _restart);
            },
            style: _t(15, FontWeight.w600, context.col.ink0),
            decoration: InputDecoration(
              hintText: 'ابحث عن منتج أو ماركة',
              hintStyle: _t(14, FontWeight.w500, context.col.ink3),
              prefixIcon: Icon(Icons.search_rounded, color: context.col.ink3),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            _chip(context, 'الأكثر مبيعاً', _collection == 'best', () {
              _collection = 'best';
              _restart();
            }),
            const SizedBox(width: 8),
            _chip(context, 'الأحدث', _collection == 'new', () {
              _collection = 'new';
              _restart();
            }),
          ]),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (!_failed && n.metrics.pixels > n.metrics.maxScrollExtent - 400) _more();
              return false;
            },
            child: _items.isEmpty && !_loading
                ? _failed
                    ? _RsEmpty(icon: Icons.wifi_off_rounded, text: 'تعذّر تحميل المنتجات', action: 'إعادة المحاولة', onTap: _restart)
                    : const _RsEmpty(icon: Icons.search_off_rounded, text: 'لا توجد نتائج')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    itemCount: _items.length + (_page < _last ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i >= _items.length) {
                        if (_failed && !_loading) {
                          return Center(
                              child: TextButton(
                                  onPressed: () {
                                    setState(() => _failed = false);
                                    _more();
                                  },
                                  child: const Text('إعادة المحاولة')));
                        }
                        return const Padding(
                            padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: AppColors.primary)));
                      }
                      final p = _items[i];
                      final on = _chosen.contains(p.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _PickCard(
                          p: p,
                          onTap: p.picked ? null : () => setState(() => on ? _chosen.remove(p.id) : _chosen.add(p.id)),
                          trailing: p.picked
                              ? Text('في متجرك', style: _t(12, FontWeight.w700, context.col.ink3))
                              : Icon(on ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                                  size: 28, color: on ? AppColors.primary : context.col.ink4),
                        ),
                      );
                    },
                  ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: _PrimaryButton(
              label: _chosen.isEmpty
                  ? 'اختر منتجات لإضافتها'
                  : 'أضف ${_chosen.length == 1 ? 'منتجاً واحداً' : _chosen.length == 2 ? 'منتجين' : _products(_chosen.length)} إلى متجري',
              busy: _saving,
              onTap: _chosen.isEmpty ? null : _save,
            ),
          ),
        ),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// /business/store/settings · store design
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

class ResellerSettingsScreen extends ConsumerStatefulWidget {
  const ResellerSettingsScreen({super.key});
  @override
  ConsumerState<ResellerSettingsScreen> createState() => _ResellerSettingsScreenState();
}

class _ResellerSettingsScreenState extends ConsumerState<ResellerSettingsScreen> {
  RsMe? _me;
  final _c = <String, TextEditingController>{};
  String? _color, _theme, _logoPath, _error, _slugMsg;
  bool _removeLogo = false, _busy = false, _slugOk = true;
  Timer? _deb;

  TextEditingController _ctl(String k) => _c.putIfAbsent(k, TextEditingController.new);

  @override
  void dispose() {
    _deb?.cancel();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(RsMe me) {
    if (_me != null) return;
    _me = me;
    final s = me.store!;
    _ctl('name').text = s.name;
    _ctl('slug').text = s.slug;
    _ctl('tagline').text = s.tagline ?? '';
    _ctl('about').text = s.about ?? '';
    _ctl('whatsapp_phone').text = s.whatsappPhone ?? '';
    _ctl('ig_link').text = s.igLink ?? '';
    _ctl('fb_link').text = s.fbLink ?? '';
    _ctl('tiktok_link').text = s.tiktokLink ?? '';
    _ctl('meta').text = s.pixels['meta'] ?? '';
    _ctl('tiktok').text = s.pixels['tiktok'] ?? '';
    _ctl('ga4').text = s.pixels['ga4'] ?? '';
    _color = s.color;
    _theme = s.theme;
  }

  void _onSlug(String v) {
    _deb?.cancel();
    final s = v.trim().toLowerCase();
    if (s == _me!.store!.slug)
      return setState(() {
        _slugOk = true;
        _slugMsg = null;
      });
    setState(() => _slugOk = false);
    _deb = Timer(const Duration(milliseconds: 500), () async {
      try {
        final r = await RsApi.slugCheck(s);
        if (mounted && _ctl('slug').text.trim().toLowerCase() == s)
          setState(() {
            _slugOk = r.ok;
            _slugMsg = r.ok ? 'الرابط متاح' : r.message;
          });
      } catch (_) {
        if (mounted && _ctl('slug').text.trim().toLowerCase() == s)
          setState(() => _slugMsg = 'تعذّر التحقق من الرابط، تحقق من الاتصال وأعد المحاولة');
      }
    });
  }

  Future<void> _pickLogo() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 88);
    if (f != null && mounted)
      setState(() {
        _logoPath = f.path;
        _removeLogo = false;
      });
  }

  Future<void> _save() async {
    final s = _me!.store!;
    final slug = _ctl('slug').text.trim().toLowerCase();
    final slugChanged = slug != s.slug;
    if (slugChanged && !_slugOk) return setState(() => _error = 'اختر رابطاً متاحاً');
    if (slugChanged) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('تغيير رابط المتجر', style: _t(17, FontWeight.w800, c.col.ink0)),
          content: Text('يمكنك تغيير الرابط مرة واحدة فقط، ويتوقف الرابط القديم عن العمل. هل تريد المتابعة؟',
              style: _t(14, FontWeight.w500, c.col.ink2, h: 1.6)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تغيير الرابط')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? opt(String k) => _ctl(k).text.trim().isEmpty ? null : _ctl(k).text.trim();
    try {
      await RsApi.update(
          {
            'name': _ctl('name').text.trim(),
            if (slugChanged) 'slug': slug,
            'color': _color,
            'theme': _theme,
            'tagline': opt('tagline'),
            'about': opt('about'),
            'whatsapp_phone': opt('whatsapp_phone')?.replaceAll(' ', ''),
            'ig_link': opt('ig_link'),
            'fb_link': opt('fb_link'),
            'tiktok_link': opt('tiktok_link'),
            if (_logoPath == null)
              'pixels': {'meta': opt('meta'), 'tiktok': opt('tiktok')?.toUpperCase(), 'ga4': opt('ga4')?.toUpperCase()},
            if (_logoPath != null) ...{
              'pixels[meta]': opt('meta') ?? '',
              'pixels[tiktok]': opt('tiktok')?.toUpperCase() ?? '',
              'pixels[ga4]': opt('ga4')?.toUpperCase() ?? '',
            },
            if (_removeLogo) 'remove_logo': true,
          }..removeWhere(
              (k, v) => v == null && !const ['tagline', 'about', 'whatsapp_phone', 'ig_link', 'fb_link', 'tiktok_link'].contains(k)),
          logoPath: _logoPath);
      ref.invalidate(rsMeProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ متجرك')));
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
        child: Text(title, style: _t(16, FontWeight.w900, context.col.ink0)),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(rsMeProvider).valueOrNull;
    if (me?.store != null) _fill(me!);
    final s = _me?.store;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('إعدادات المتجر', style: _t(18, FontWeight.w800, context.col.ink0)),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
                  Row(children: [
                    GestureDetector(
                      onTap: _pickLogo,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: _logoPath != null
                              ? Image.file(File(_logoPath!), fit: BoxFit.cover)
                              : (s.logo != null && !_removeLogo)
                                  ? CachedNetworkImage(imageUrl: s.logo!, fit: BoxFit.cover, memCacheWidth: 240)
                                  : Container(
                                      color: _hex(_color ?? s.color),
                                      alignment: Alignment.center,
                                      child: Text(_initial(_ctl('name').text.isEmpty ? s.name : _ctl('name').text),
                                          style: _t(30, FontWeight.w900, Colors.white)),
                                    ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        TextButton(onPressed: _pickLogo, child: Text('تغيير الشعار', style: _t(14, FontWeight.w800, AppColors.teal700))),
                        if (s.logo != null || _logoPath != null)
                          TextButton(
                            onPressed: () => setState(() {
                              _logoPath = null;
                              _removeLogo = true;
                            }),
                            child: Text('استخدام الحرف الأول', style: _t(13, FontWeight.w600, context.col.ink2)),
                          ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  _Field(ctrl: _ctl('name'), label: 'اسم المتجر'),
                  const SizedBox(height: 12),
                  // The domain is a prefix (right side in RTL) and the name is typed left-to-right beside it: reads «noor.shopy.ly».
                  TextField(
                    textAlign: TextAlign.right,
                    controller: _ctl('slug'),
                    enabled: s.slugChangesLeft > 0,
                    onChanged: _onSlug,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    style: _t(15, FontWeight.w600, context.col.ink0),
                    decoration: InputDecoration(
                      labelText: 'رابط المتجر',
                      labelStyle: _t(13, FontWeight.w500, context.col.ink3),
                      prefix: Text('.${_me!.domain}', textDirection: TextDirection.ltr, style: _t(14, FontWeight.w600, context.col.ink3)),
                      helperText: s.slugChangesLeft > 0 ? 'يمكن تغييره مرة واحدة فقط' : 'غيّرت الرابط من قبل',
                      helperStyle: _t(12, FontWeight.w500, context.col.ink3),
                      enabledBorder:
                          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
                      disabledBorder:
                          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                    ),
                  ),
                  if (_slugMsg != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_slugMsg!, style: _t(12.5, FontWeight.w600, _slugOk ? AppColors.success : AppColors.danger)),
                    ),
                  const SizedBox(height: 12),
                  _Field(ctrl: _ctl('tagline'), label: 'وصف قصير يظهر تحت الاسم'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ctl('about'),
                    maxLines: 4,
                    maxLength: 600,
                    style: _t(14.5, FontWeight.w500, context.col.ink0, h: 1.5),
                    decoration: InputDecoration(
                      labelText: 'عن المتجر',
                      alignLabelWithHint: true,
                      labelStyle: _t(13, FontWeight.w500, context.col.ink3),
                      enabledBorder:
                          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.col.border)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                    ),
                  ),
                  _section('لون المتجر'),
                  // One row of swatches on any phone (8 at 40px wrapped 7 + 1 on a 402-pt iPhone).
                  LayoutBuilder(builder: (context, box) {
                    final n = _me!.colors.length;
                    final d = n == 0 ? 40.0 : ((box.maxWidth - 8 * (n - 1)) / n).clamp(28.0, 40.0);
                    return Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final h in _me!.colors)
                        GestureDetector(
                          onTap: () => setState(() => _color = h),
                          child: Container(
                            width: d,
                            height: d,
                            decoration: BoxDecoration(
                              color: _hex(h),
                              shape: BoxShape.circle,
                              border: Border.all(color: _color == h ? context.col.ink0 : Colors.transparent, width: 3),
                            ),
                            child: _color == h ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
                          ),
                        ),
                    ]);
                  }),
                  _section('نوع المتجر'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in (s.themes.isEmpty ? _themeNames.keys.toList() : s.themes))
                      _chip(context, _themeNames[t] ?? t, _theme == t, () => setState(() => _theme = t)),
                  ]),
                  _section('التواصل'),
                  _Field(ctrl: _ctl('whatsapp_phone'), label: 'رقم واتساب للعملاء (اتركه فارغاً لاستخدام رقمك)', ltr: true),
                  const SizedBox(height: 12),
                  _Field(ctrl: _ctl('ig_link'), label: 'رابط إنستغرام', ltr: true),
                  const SizedBox(height: 12),
                  _Field(ctrl: _ctl('fb_link'), label: 'رابط فيسبوك', ltr: true),
                  const SizedBox(height: 12),
                  _Field(ctrl: _ctl('tiktok_link'), label: 'رابط تيك توك', ltr: true),
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text('قياس الإعلانات (اختياري)', style: _t(16, FontWeight.w900, context.col.ink0)),
                      subtitle: Text('معرّفات Pixel لإعلاناتك على ميتا وتيك توك وجوجل', style: _t(12, FontWeight.w500, context.col.ink3)),
                      children: [
                        _Field(ctrl: _ctl('meta'), label: 'Meta Pixel ID', ltr: true),
                        const SizedBox(height: 12),
                        _Field(ctrl: _ctl('tiktok'), label: 'TikTok Pixel ID', ltr: true),
                        const SizedBox(height: 12),
                        _Field(ctrl: _ctl('ga4'), label: 'Google Analytics (G-XXXX)', ltr: true),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger)),
                  ],
                ]),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: _PrimaryButton(label: 'حفظ', busy: _busy, onTap: _save),
                ),
              ),
            ]),
    );
  }
}

/// Her store's posts (share kit, white-label): up to 10 of her in-stock picks with a photo, featured first, at her prices.
Future<void> _openShopPosts(BuildContext context, RsStore store) async {
  try {
    final r = await RsApi.allPicks();
    final ps = [...r.items.where((p) => p.inStock && p.image != null)]..sort((a, b) => (b.featured ? 1 : 0) - (a.featured ? 1 : 0));
    if (!context.mounted) return;
    if (ps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أضف منتجات إلى متجرك أولاً')));
      return;
    }
    final items = [
      for (final p in ps.take(10))
        KitProduct(
            id: p.id,
            price: p.price,
            oldPrice: p.compareAt != null && p.compareAt! > p.price ? p.compareAt : null,
            name: p.name,
            image: p.image,
            images: [if (p.image != null) p.image!]),
    ];
    await openKitShare(context, null,
        shop: KitShop(name: store.name, url: store.url, color: _hex(store.color), logo: store.logo), shopItems: items);
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bizError(e, true))));
  }
}

/// «من آخر 12 طلباً» with the counted noun agreeing (1 / 2 / 3–10 / 11+).
String _rsLastOrders(int n) => n == 0
    ? 'لا توجد طلبات مُسلَّمة بعد'
    : n == 1
        ? 'من آخر طلب'
        : n == 2
            ? 'من آخر طلبين'
            : n % 100 >= 3 && n % 100 <= 10
                ? 'من آخر $n طلبات'
                : 'من آخر $n طلباً';

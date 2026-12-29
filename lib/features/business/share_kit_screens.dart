part of 'business_screens.dart';

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// Share kit screens (boards kit-1, kit-2, kit-7, approved 16 Dec 2026):
//   save button + sheet («احفظ في مختاراتي») · saved-page chip · «مختاراتي» · a list · the share flow
//   (ماذا → الشكل → التصميم → النص والمشاركة) · the Instagram paste step · the photo pack · the shared set (customer)
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

/// «6 منتجات» / «منتج واحد» / «منتجان» / «11 منتجاً».
String kitCount(int n) {
  if (n == 1) return 'منتج واحد';
  if (n == 2) return 'منتجان';
  final t = n % 100;
  if (t >= 3 && t <= 10) return '$n منتجات';
  if (t >= 11) return '$n منتجاً';
  return '$n منتج';
}

/// «صفحة واحدة» / «صفحتان» / «5 صفحات» / «11 صفحة»: saved categories, brands and stores.
String _kitPagesCount(int n) => switch (n) {
      1 => 'صفحة واحدة',
      2 => 'صفحتان',
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n صفحات',
      _ => '$n صفحة',
    };

/// «صورة واحدة» / «صورتان» / «5 صور» / «11 صورة».
String kitImages(int n) => switch (n) {
      1 => 'صورة واحدة',
      2 => 'صورتان',
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n صور',
      _ => '$n صورة',
    };

void _kitToast(BuildContext context, String text, {bool view = false}) {
  // Inside a bottom sheet or dialog a SnackBar opens BEHIND it (the page's Scaffold), so «تم نسخ النص» in the
  // caption sheet was never seen (22 Dec). There, show the same pill over everything instead.
  if (!view && ModalRoute.of(context) is PopupRoute) {
    _kitOverlayToast(context, text);
    return;
  }
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  _kitSnack(m, text,
      action: view ? SnackBarAction(label: 'عرض', textColor: AppColors.primary, onPressed: () => safePush(context, '/business/picks')) : null);
}

/// The toast on a messenger taken before an await (the widget that asked may be gone by then, e.g. a removed row).
void _kitSnack(ScaffoldMessengerState m, String text, {SnackBarAction? action}) {
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: _navy2,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    content: Row(children: [
      const Icon(Icons.bookmark_rounded, size: 18, color: AppColors.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: _t(13.5, FontWeight.w600, Colors.white))),
    ]),
    action: action,
    persist: false, // with a button it would otherwise stay until closed
  ));
}

OverlayEntry? _kitOverlayEntry;

/// The toast pill for use inside sheets/dialogs: drawn on the root overlay, near the top, gone after 2 s.
void _kitOverlayToast(BuildContext context, String text) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _kitOverlayEntry?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(ctx).top + 12,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 180),
          builder: (_, v, child) => Opacity(opacity: v, child: child),
          child: Material(
            color: _navy2,
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: _t(13.5, FontWeight.w600, Colors.white))),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
  _kitOverlayEntry = entry;
  overlay.insert(entry);
  Future.delayed(const Duration(seconds: 2), () {
    if (_kitOverlayEntry == entry) _kitOverlayEntry = null;
    if (entry.mounted) entry.remove();
  });
}

KitProduct kitProductOf(Product p, {bool ar = true}) {
  final sale = p.salePrice != null && p.salePrice! > 0 && p.salePrice! < p.price ? p.salePrice : null;
  return KitProduct(
      id: p.id,
      price: (sale ?? p.price).round(),
      oldPrice: sale != null ? p.price.round() : null,
      name: bizCleanName(ar ? p.nameAr : p.name),
      image: p.images.isNotEmpty ? p.images.first : null,
      images: p.images.take(4).toList(),
      hasSizes: p.variations.map((v) => (v.salePrice ?? v.price).round()).toSet().length > 1);
}

/// «120 د.ل», or «من 120 د.ل» when its sizes cost different amounts.
String _kitLyd(BuildContext c, KitProduct p) => p.hasSizes ? 'من ${_lyd(c, p.price)}' : _lyd(c, p.price);

// ── Save a product («احفظ في مختاراتي», kit-1 #1) ───────────────────────────────────────────────────────────

Future<void> showKitSaveSheet(BuildContext context, KitProduct p) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _KitSaveSheet(p: p),
    );

class _KitSaveSheet extends ConsumerStatefulWidget {
  final KitProduct p;
  const _KitSaveSheet({required this.p});
  @override
  ConsumerState<_KitSaveSheet> createState() => _KitSaveSheetState();
}

class _KitSaveSheetState extends ConsumerState<_KitSaveSheet> {
  Set<int>? _ticked;
  bool _busy = false;
  String? _error;

  Future<void> _newList() async {
    final name = await _askName(context,
        title: 'قائمة جديدة', taken: (v) => ref.read(kitMineProvider).valueOrNull?.nameTaken(v) ?? false);
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final id = await ref.read(kitMineProvider.notifier).create(name);
      setState(() => _ticked = {...?_ticked, id});
    } catch (e) {
      setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(KitMine mine) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final was = mine.lists.where((l) => l.has(widget.p.id)).map((l) => l.id).toSet();
    final now = _ticked ?? was;
    final ctx = Navigator.of(context).context; // the page under the sheet shows the toast
    try {
      await ref.read(kitMineProvider.notifier).setProductLists(widget.p.id, now.toList(), product: widget.p);
      if (!mounted) return;
      Navigator.pop(context);
      if (!ctx.mounted) return;
      if (now.isEmpty && was.isNotEmpty) {
        _kitToast(ctx, 'أُزيل المنتج من مختاراتي');
      } else if (now.isNotEmpty) {
        _kitToast(ctx, 'حُفظ المنتج في مختاراتي', view: true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(kitMineProvider);
    final m = mine.valueOrNull;
    if (m != null) _ticked ??= m.lists.where((l) => l.has(widget.p.id)).map((l) => l.id).toSet();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
            const SizedBox(height: 16),
            Text('احفظ في مختاراتي', style: _t(22, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 4),
            Text('احفظ المنتج في قائمة لتشاركه لاحقاً', style: _t(14, FontWeight.w500, context.col.ink2)),
            const SizedBox(height: 14),
            if (m == null)
              mine.hasError
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child:
                          Text(bizError(mine.error!, true), textAlign: TextAlign.center, style: _t(14, FontWeight.w600, AppColors.danger)))
                  : const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: AppColors.primary)))
            else
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final l in m.lists)
                    _ListPickRow(
                      l: l,
                      ticked: _ticked!.contains(l.id),
                      full: !l.has(widget.p.id) && l.items.length >= m.maxItems,
                      onTap: () => setState(() => _ticked!.contains(l.id) ? _ticked!.remove(l.id) : _ticked!.add(l.id)),
                    ),
                  InkWell(
                    onTap: _busy ? null : _newList,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.primary.withValues(alpha: 0.6))),
                          child: const Icon(Icons.add_rounded, color: AppColors.teal700),
                        ),
                        const SizedBox(width: 12),
                        Text('قائمة جديدة', style: _t(15, FontWeight.w800, AppColors.teal700)),
                      ]),
                    ),
                  ),
                ]),
              ),
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: _t(13, FontWeight.w600, AppColors.danger))),
            const SizedBox(height: 10),
            _PrimaryButton(label: 'حفظ', busy: _busy, onTap: m == null ? null : () => _save(m)),
          ]),
        ),
      ),
    );
  }
}

class _ListPickRow extends StatelessWidget {
  final KitList l;
  final bool ticked, full;
  final VoidCallback onTap;
  const _ListPickRow({required this.l, required this.ticked, required this.full, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: full && !ticked ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border))),
          child: Row(children: [
            _Thumbs(items: l.items, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15.5, FontWeight.w800, context.col.ink0)),
                Text(full && !ticked ? 'ممتلئة (${kitCount(l.items.length)})' : (l.items.isEmpty ? 'فارغة' : kitCount(l.items.length)),
                    style: _t(12.5, FontWeight.w500, full && !ticked ? AppColors.danger : context.col.ink3)),
              ]),
            ),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ticked ? AppColors.primary : Colors.transparent,
                border: Border.all(color: ticked ? AppColors.primary : context.col.borderStrong, width: 1.6),
              ),
              child: ticked ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
            ),
          ]),
        ),
      );
}

/// Up to four photos of a list in a small square (board kit-1).
class _Thumbs extends StatelessWidget {
  final List<KitProduct> items;
  final double size;
  const _Thumbs({required this.items, required this.size});
  @override
  Widget build(BuildContext context) {
    final ps = items.take(4).toList();
    Widget cell(KitProduct? p, double s) => Container(
          width: s,
          height: s,
          decoration:
              BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: context.col.border)),
          padding: const EdgeInsets.all(2),
          child: p?.image == null
              ? null
              : CachedNetworkImage(
                  imageUrl: Product.resolveImageUrl(p!.image) ?? '',
                  fit: BoxFit.contain,
                  memCacheWidth: 200,
                  errorWidget: (_, __, ___) => const SizedBox.shrink()),
        );
    if (ps.length <= 1) return cell(ps.isEmpty ? null : ps.first, size);
    final s = (size - 3) / 2;
    return SizedBox(
      width: size,
      height: size,
      child: Wrap(spacing: 3, runSpacing: 3, children: [for (var i = 0; i < 4; i++) cell(i < ps.length ? ps[i] : null, s)]),
    );
  }
}

/// A list's name, emoji removed (they draw as «?» boxes on the posts). [taken] refuses a name another list has.
Future<String?> _askName(BuildContext context, {required String title, String initial = '', bool Function(String name)? taken}) {
  final c = TextEditingController(text: initial);
  String? error;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
      void done() {
        final v = bizCleanName(c.text);
        if (v.isEmpty) return setD(() => error = 'اكتب اسم القائمة');
        if (taken?.call(v) ?? false) return setD(() => error = 'لديك قائمة بهذا الاسم');
        Navigator.pop(ctx, v);
      }

      return AlertDialog(
        backgroundColor: ctx.col.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: _t(18, FontWeight.w800, ctx.col.ink0)),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          textInputAction: TextInputAction.done,
          onChanged: (_) => error == null ? null : setD(() => error = null),
          onSubmitted: (_) => done(),
          decoration: InputDecoration(hintText: 'مثل: هدايا مميزة', counterText: '', errorText: error),
          style: _t(15, FontWeight.w600, ctx.col.ink0),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('إلغاء', style: _t(14, FontWeight.w700, ctx.col.ink2))),
          TextButton(onPressed: done, child: Text('حفظ', style: _t(14, FontWeight.w800, AppColors.teal700))),
        ],
      );
    }),
  );
}

/// «احفظ في مختاراتي» on the product page: a 44 pt round white button in the bottom-left corner of the photo
/// (approved board A, studio 17 Dec). Members only; other customers see nothing.
class BizSaveProductIcon extends ConsumerWidget {
  final Product product;
  const BizSaveProductIcon({super.key, required this.product});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(kitOnProvider)) return const SizedBox.shrink();
    final saved = ref.watch(kitMineProvider).valueOrNull?.lists.any((l) => l.has(product.id)) ?? false;
    return Semantics(
      button: true,
      label: saved ? 'محفوظ في مختاراتي' : 'احفظ في مختاراتي',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showKitSaveSheet(context, kitProductOf(product, ar: context.isAr)),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: context.col.surface.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            boxShadow: const [BoxShadow(color: Color(0x1408122B), blurRadius: 8, offset: Offset(0, 2))],
          ),
          child: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: 21, color: saved ? AppColors.teal700 : context.col.ink0),
        ),
      ),
    );
  }
}

/// «احفظ» / «محفوظة» on a category, brand or store page (kit-1 #2). Members only.
class BizSavePageChip extends ConsumerStatefulWidget {
  final String kind, ref;
  const BizSavePageChip({super.key, required this.kind, required this.ref});
  @override
  ConsumerState<BizSavePageChip> createState() => _BizSavePageChipState();
}

class _BizSavePageChipState extends ConsumerState<BizSavePageChip> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    if (!ref.watch(kitOnProvider) || widget.ref.isEmpty) return const SizedBox.shrink();
    final s = ref.watch(kitMineProvider).valueOrNull?.savedPage(widget.kind, widget.ref);
    final saved = s != null;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Center(
        child: GestureDetector(
          onTap: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  final n = ref.read(kitMineProvider.notifier);
                  try {
                    if (saved) {
                      await n.unsavePage(s.id);
                      if (context.mounted) _kitToast(context, 'أُزيلت من مختاراتي');
                    } else {
                      final row = await n.savePage(widget.kind, widget.ref);
                      if (context.mounted) _kitToast(context, 'حُفظت ${row.label} في مختاراتي', view: true);
                    }
                  } catch (e) {
                    if (context.mounted) _kitToast(context, bizError(e, true));
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: saved ? _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1) : context.col.surface,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: saved ? AppColors.primary.withValues(alpha: 0.5) : context.col.border),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 17, color: saved ? AppColors.teal700 : context.col.ink0),
              const SizedBox(width: 5),
              Text(saved ? 'محفوظة' : 'احفظ', style: _t(13, FontWeight.w800, saved ? AppColors.teal700 : context.col.ink0)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── «مختاراتي» (kit-1 #3; add from the page itself: board picks-add, approved by Emad 17 Dec) ───────────────────

class KitMineScreen extends ConsumerStatefulWidget {
  const KitMineScreen({super.key});
  @override
  ConsumerState<KitMineScreen> createState() => _KitMineScreenState();
}

class _KitMineScreenState extends ConsumerState<KitMineScreen> {
  int _tab = 0;

  void _addPages() => safePush(context, '/business/picks-add');

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(kitMineProvider);
    final m = mine.valueOrNull;
    final empty = m != null && (_tab == 0 ? m.lists.isEmpty : m.saved.isEmpty);
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: _kitBar(context, 'مختاراتي'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _KitTabs(labels: const ['القوائم', 'الأقسام والعلامات'], index: _tab, onTap: (i) => setState(() => _tab = i)),
        Expanded(
          child: m == null
              ? Center(
                  child: mine.hasError
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(bizError(mine.error!, true), style: _t(14, FontWeight.w600, context.col.ink2)),
                          TextButton(onPressed: () => ref.read(kitMineProvider.notifier).load(), child: const Text('إعادة المحاولة')),
                        ])
                      : const CircularProgressIndicator(color: AppColors.primary))
              : empty
                  ? (_tab == 0
                      ? const _KitEmpty(
                          icon: Icons.shopping_bag_outlined,
                          title: 'ابدأ بإضافة منتجات تحب مشاركتها',
                          line: 'أنشئ قائمة، وأضف إليها منتجات من تطبيق باهي، ثم شاركها مع كودك.')
                      : const _KitEmpty(
                          icon: Icons.bookmark_border_rounded,
                          title: 'احفظ أقساماً وعلامات ومتاجر تحب مشاركتها',
                          line: 'مثل عطور نسائية أو Caterpillar أو متجرك المفضل. شارك أياً منها بكودك في أي وقت.'))
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () => ref.read(kitMineProvider.notifier).load(),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
                        children: _tab == 0 ? _lists(context, m) : _pages(context, m),
                      ),
                    ),
        ),
        if (empty)
          _KitBottom(
              child: _PrimaryButton(
                  label: _tab == 0 ? '+ إضافة منتجات' : '+ إضافة قسم أو علامة أو متجر',
                  onTap: _tab == 0 ? () => showKitNewListSheet(context) : _addPages)),
      ]),
    );
  }

  List<Widget> _lists(BuildContext context, KitMine m) => [
        _KitOutlineButton(label: '+ قائمة جديدة', onTap: () => showKitNewListSheet(context)),
        const SizedBox(height: 14),
        for (final l in m.lists) Padding(padding: const EdgeInsets.only(bottom: 12), child: _ListCard(l: l)),
      ];

  List<Widget> _pages(BuildContext context, KitMine m) => [
        _KitOutlineButton(label: '+ إضافة قسم أو علامة أو متجر', onTap: _addPages),
        for (final (kind, head) in const [('category', 'الأقسام'), ('brand', 'العلامات التجارية'), ('store', 'المتاجر')])
          if (m.saved.any((s) => s.kind == kind)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 20, 2, 4),
              child: Text(head, style: _t(13, FontWeight.w700, context.col.ink3)),
            ),
            for (final s in m.saved.where((s) => s.kind == kind)) _SavedRow(s: s),
          ],
      ];
}

/// Board tabs: two equal halves, the chosen one in deep tiffany over a 2.5 pt tiffany line.
class _KitTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  const _KitTabs({required this.labels, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border))),
        child: Row(children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Text(label,
                        style: _t(14.5, i == index ? FontWeight.w800 : FontWeight.w600, i == index ? AppColors.teal700 : context.col.ink2)),
                  ),
                  Container(height: 2.5, color: i == index ? AppColors.primary : Colors.transparent),
                ]),
              ),
            ),
        ]),
      );
}

AppBar _kitBar(BuildContext context, String title, {List<Widget>? actions}) => AppBar(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(20, FontWeight.w800, context.col.ink0)),
      centerTitle: false,
      backgroundColor: context.col.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      actions: actions,
    );

/// «+ قائمة جديدة» / «+ إضافة منتجات» at the top of a filled page: tiffany outline, 48 high.
class _KitOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _KitOutlineButton({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.primary, width: 1.4)),
          child: Text(label, style: _t(15, FontWeight.w800, AppColors.teal700)),
        ),
      );
}

class _KitBottom extends StatelessWidget {
  final Widget child;
  const _KitBottom({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: context.col.bg, boxShadow: const [
          BoxShadow(color: Color(0x0F08122B), offset: Offset(0, -6), blurRadius: 20),
        ]),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 10), child: child)),
      );
}

/// An empty page (A2, A7, B3): a tinted circle with the icon, the title, one line, and an optional button.
class _KitEmpty extends StatelessWidget {
  final IconData icon;
  final String title, line;
  final Widget? action;
  const _KitEmpty({required this.icon, required this.title, required this.line, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), shape: BoxShape.circle),
              child: Icon(icon, size: 36, color: AppColors.teal700),
            ),
            const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center, style: _t(18, FontWeight.w800, context.col.ink0, h: 1.45)),
            const SizedBox(height: 8),
            Text(line, textAlign: TextAlign.center, style: _t(14, FontWeight.w500, context.col.ink2, h: 1.6)),
            if (action != null) ...[const SizedBox(height: 22), action!],
          ]),
        ),
      );
}

/// A3: name the list (or tap a suggestion), then «التالي» goes straight into the picker for that list.
Future<void> showKitNewListSheet(BuildContext context) async {
  final id = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.col.surface,
    barrierColor: const Color(0x6108122B),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => const _NewListSheet(),
  );
  if (id != null && context.mounted) safePush(context, '/business/picks/$id?add=1');
}

class _NewListSheet extends ConsumerStatefulWidget {
  const _NewListSheet();
  @override
  ConsumerState<_NewListSheet> createState() => _NewListSheetState();
}

class _NewListSheetState extends ConsumerState<_NewListSheet> {
  final _c = TextEditingController();
  bool _busy = false;
  String? _error;
  static const _ideas = ['هدايا', 'عطور', 'للأطفال', 'عروض', 'للمنزل'];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final name = bizCleanName(_c.text);
    if (ref.read(kitMineProvider).valueOrNull?.nameTaken(name) ?? false) return setState(() => _error = 'لديك قائمة بهذا الاسم');
    setState(() => _busy = true);
    try {
      final id = await ref.read(kitMineProvider.notifier).create(name);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _kitToast(context, bizError(e, true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = bizCleanName(_c.text).length >= 2;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            Text('قائمة جديدة', style: _t(20, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 16),
            Text('اسم القائمة', style: _t(13, FontWeight.w600, context.col.ink2)),
            const SizedBox(height: 6),
            TextField(
              controller: _c,
              autofocus: true,
              maxLength: 40,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => ok && !_busy ? _next() : null,
              style: _t(15, FontWeight.w600, context.col.ink0),
              decoration: InputDecoration(
                hintText: 'مثل: عطور للهدايا',
                counterText: '',
                errorText: _error,
                suffixIcon: _c.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => setState(_c.clear),
                        icon: Icon(Icons.close_rounded, size: 18, color: context.col.ink3),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Text('اقتراحات', style: _t(13, FontWeight.w600, context.col.ink3)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final w in _ideas)
                GestureDetector(
                  onTap: () => setState(() {
                    _error = null;
                    _c
                      ..text = w
                      ..selection = TextSelection.collapsed(offset: w.length);
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration:
                        BoxDecoration(borderRadius: BorderRadius.circular(9999), border: Border.all(color: context.col.borderStrong)),
                    child: Text(w, style: _t(13.5, FontWeight.w600, context.col.ink0)),
                  ),
                ),
            ]),
            const SizedBox(height: 22),
            _PrimaryButton(label: 'التالي: إضافة منتجات', busy: _busy, onTap: ok ? _next : null),
          ]),
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final KitList l;
  const _ListCard({required this.l});
  @override
  Widget build(BuildContext context) {
    Widget link(String label, IconData icon, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: AppColors.teal700),
              const SizedBox(width: 4),
              Text(label, style: _t(14, FontWeight.w800, AppColors.teal700)),
            ]),
          ),
        );
    return InkWell(
      onTap: () => safePush(context, '/business/picks/${l.id}'),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration:
            BoxDecoration(color: context.col.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.col.border)),
        child: Row(children: [
          _Thumbs(items: l.items, size: 80),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(16.5, FontWeight.w800, context.col.ink0)),
              const SizedBox(height: 2),
              Text(l.items.isEmpty ? 'لا توجد منتجات بعد' : kitCount(l.items.length), style: _t(13, FontWeight.w500, context.col.ink3)),
              const SizedBox(height: 8),
              Row(children: [
                link('إضافة', Icons.add_rounded, () => safePush(context, '/business/picks/${l.id}/add')),
                const SizedBox(width: 18),
                link('مشاركة', Icons.ios_share_rounded, () {
                  if (l.available.isEmpty) {
                    _kitToast(context, 'أضف منتجات إلى القائمة أولاً');
                  } else {
                    openKitShare(context, (kind: 'list', ref: '${l.id}'));
                  }
                }),
              ]),
            ]),
          ),
          Icon(Icons.chevron_left_rounded, color: context.col.ink3),
        ]),
      ),
    );
  }
}

/// A saved category / brand / store's picture: the category photo, the store logo, or its name (brands have no
/// logos yet) / initial in a tile.
class _PageThumb extends StatelessWidget {
  final String kind, label;
  final String? image;
  static const double size = 48;
  const _PageThumb({required this.kind, required this.label, this.image});
  @override
  Widget build(BuildContext context) {
    final url = Product.resolveImageUrl(image);
    final logo = kind != 'category';
    Widget text() => kind == 'store'
        ? Text(label.characters.first, style: _t(size * 0.42, FontWeight.w800, AppColors.teal700))
        : Padding(
            padding: const EdgeInsets.all(5),
            // Never broken inside a word («Caterpil lar»): at most two lines, split between words, then shrunk to fit.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_twoLines(label),
                  textAlign: TextAlign.center, maxLines: 2, style: _t(13, FontWeight.w800, context.col.ink0, h: 1.1)),
            ),
          );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: url == null && kind == 'store' ? _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1) : context.col.surfaceSoft,
        borderRadius: BorderRadius.circular(logo ? size / 2 : 10),
        border: Border.all(color: context.col.border),
      ),
      child: url == null
          ? text()
          : CachedNetworkImage(
              imageUrl: url,
              width: size,
              height: size,
              fit: logo ? BoxFit.contain : BoxFit.cover,
              memCacheWidth: 160,
              errorWidget: (_, __, ___) => text()),
    );
  }
}

/// «Bath & Body Works» → «Bath &\nBody Works»: two lines split between words, as even as they can be.
String _twoLines(String s) {
  final w = s.trim().split(RegExp(r'\s+'));
  if (w.length < 2) return s.trim();
  var best = 1, diff = 1 << 30;
  for (var i = 1; i < w.length; i++) {
    final d = (w.take(i).join(' ').length - w.skip(i).join(' ').length).abs();
    if (d < diff) {
      diff = d;
      best = i;
    }
  }
  return '${w.take(best).join(' ')}\n${w.skip(best).join(' ')}';
}

String _pageSub(KitSaved s) => switch (s.kind) { 'category' => s.sub ?? 'قسم', 'brand' => 'علامة تجارية', _ => 'متجر' };

/// B1 row: picture · name · sub line · «مشاركة». Swipe it, or press and hold, to remove it.
class _SavedRow extends ConsumerWidget {
  final KitSaved s;
  const _SavedRow({required this.s});

  /// True once the server removed it. Refused or offline: the row stays (it is still saved) and she is told why.
  Future<bool> _remove(BuildContext context, WidgetRef ref) async {
    // The row leaves the tree as soon as the list updates, so the toast goes through the page's messenger.
    final m = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(kitMineProvider.notifier).unsavePage(s.id);
      if (m != null) _kitSnack(m, 'أُزيلت ${s.label} من مختاراتي');
      return true;
    } catch (e) {
      if (m != null) _kitSnack(m, bizError(e, true));
      return false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Dismissible(
        key: ValueKey('saved-${s.id}'),
        background: Container(
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          color: AppColors.danger.withValues(alpha: 0.12),
          child: Text('إزالة', style: _t(14, FontWeight.w800, AppColors.danger)),
        ),
        // Removed only when the server says so; otherwise the row slides back (offline it was hidden though still saved).
        confirmDismiss: (_) => _remove(context, ref),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () async {
            final go = await showModalBottomSheet<bool>(
              context: context,
              backgroundColor: context.col.surface,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
              builder: (ctx) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(s.label, style: _t(16, FontWeight.w800, ctx.col.ink0)),
                    const SizedBox(height: 10),
                    ListTile(
                      leading: const Icon(Icons.bookmark_remove_outlined, color: AppColors.danger),
                      title: Text('إزالة من مختاراتي', style: _t(15, FontWeight.w700, AppColors.danger)),
                      onTap: () => Navigator.pop(ctx, true),
                    ),
                  ]),
                ),
              ),
            );
            if (go == true && context.mounted) await _remove(context, ref);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border.withValues(alpha: 0.6)))),
            child: Row(children: [
              _PageThumb(kind: s.kind, label: s.label, image: s.image),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w800, context.col.ink0)),
                  Text(_pageSub(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12.5, FontWeight.w500, context.col.ink3)),
                ]),
              ),
              TextButton.icon(
                onPressed: () => openKitShare(context, (kind: s.kind, ref: s.ref)),
                icon: const Icon(Icons.ios_share_rounded, size: 16, color: AppColors.teal700),
                label: Text('مشاركة', style: _t(14, FontWeight.w800, AppColors.teal700)),
              ),
            ]),
          ),
        ),
      );
}

// ── B2: «إضافة إلى مختاراتي» (categories / brands / stores, saved at once) ─────────────────────────────────────────

class KitPagesPickerScreen extends ConsumerStatefulWidget {
  const KitPagesPickerScreen({super.key});
  @override
  ConsumerState<KitPagesPickerScreen> createState() => _KitPagesPickerScreenState();
}

class _KitPagesPickerScreenState extends ConsumerState<KitPagesPickerScreen> {
  static const _kinds = [
    ('category', 'أقسام', 'ابحث عن قسم'),
    ('brand', 'علامات تجارية', 'ابحث عن علامة تجارية'),
    ('store', 'متاجر', 'ابحث عن متجر'),
  ];
  final _q = TextEditingController();
  int _tab = 0, _gen = 0;
  List<KitPage>? _rows;
  bool _failed = false;
  Timer? _deb;
  final _busy = <String>{};
  final _savedHere = <String>{};

  String get _kind => _kinds[_tab].$1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final g = ++_gen;
    setState(() {
      _rows = null;
      _failed = false;
    });
    try {
      final r = await KitApi.pages(_kind, q: _q.text);
      if (mounted && g == _gen) setState(() => _rows = r);
    } catch (_) {
      if (mounted && g == _gen) setState(() => _failed = true);
    }
  }

  Future<void> _toggle(KitPage p, KitSaved? s) async {
    final key = '$_kind:${p.ref}';
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    final n = ref.read(kitMineProvider.notifier);
    try {
      if (s != null) {
        await n.unsavePage(s.id);
        _savedHere.remove(key);
      } else {
        await n.savePage(_kind, p.ref, page: p);
        _savedHere.add(key);
      }
    } catch (e) {
      if (mounted) _kitToast(context, bizError(e, true));
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(kitMineProvider).valueOrNull;
    final rows = _rows;
    final count = _savedHere.length;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: _kitBar(context, 'إضافة إلى مختاراتي'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 42,
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: context.col.surfaceSoft, borderRadius: BorderRadius.circular(11)),
          child: Row(children: [
            for (final (i, k) in _kinds.indexed)
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (i == _tab) return;
                    setState(() => _tab = i);
                    _q.clear();
                    _load();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == _tab ? context.col.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: i == _tab ? const [BoxShadow(color: Color(0x1408122B), blurRadius: 6, offset: Offset(0, 1))] : null,
                    ),
                    child: Text(k.$2, style: _t(13.5, i == _tab ? FontWeight.w800 : FontWeight.w600, i == _tab ? context.col.ink0 : context.col.ink2)),
                  ),
                ),
              ),
          ]),
        ),
        Container(
          height: 44,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
          child: Row(children: [
            Icon(Icons.search_rounded, size: 20, color: context.col.ink3),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _q,
                onChanged: (_) {
                  _deb?.cancel();
                  _deb = Timer(const Duration(milliseconds: 350), _load);
                  setState(() {});
                },
                textInputAction: TextInputAction.search,
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                cursorColor: AppColors.primary,
                style: _t(15, FontWeight.w500, context.col.ink0),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _kinds[_tab].$3,
                  hintStyle: _t(15, FontWeight.w400, context.col.ink3),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_q.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _q.clear();
                  _load();
                },
                child: Icon(Icons.close_rounded, size: 18, color: context.col.ink3),
              ),
          ]),
        ),
        Expanded(
          child: rows == null
              ? Center(
                  child: _failed
                      ? TextButton(onPressed: _load, child: const Text('إعادة المحاولة'))
                      : const CircularProgressIndicator(color: AppColors.primary))
              : rows.isEmpty
                  ? Center(child: Text('لا توجد نتائج', style: _t(15, FontWeight.w600, context.col.ink2)))
                  : ListView.builder(
                      key: PageStorageKey('kit-pages-$_kind'),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      // The server sends the first 80 (KitPages limit): say how to reach the rest.
                      itemCount: rows.length + (rows.length >= 80 ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i >= rows.length) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text('تظهر أول ${rows.length} نتيجة. ابحث بالاسم لعرض المزيد',
                                textAlign: TextAlign.center, style: _t(13, FontWeight.w500, context.col.ink3)),
                          );
                        }
                        final p = rows[i];
                        final s = m?.savedPage(_kind, p.ref);
                        return _PickPageRow(
                            kind: _kind, p: p, saved: s != null, busy: _busy.contains('$_kind:${p.ref}'), onTap: () => _toggle(p, s));
                      },
                    ),
        ),
        _KitBottom(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (count > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('حُفظت ${_kitPagesCount(count)} في «الأقسام والعلامات»',
                    textAlign: TextAlign.center, style: _t(12.5, FontWeight.w500, context.col.ink2)),
              ),
            _PrimaryButton(label: 'تم', onTap: () => context.canPop() ? context.pop() : context.go('/business/picks')),
          ]),
        ),
      ]),
    );
  }
}

class _PickPageRow extends StatelessWidget {
  final String kind;
  final KitPage p;
  final bool saved, busy;
  final VoidCallback onTap;
  const _PickPageRow({required this.kind, required this.p, required this.saved, required this.busy, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final fg = saved ? Colors.white : AppColors.teal700;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border.withValues(alpha: 0.6)))),
      child: Row(children: [
        _PageThumb(kind: kind, label: p.label, image: p.image),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w800, context.col.ink0)),
            if ((p.parent ?? '').isNotEmpty)
              Text(p.parent!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12.5, FontWeight.w500, context.col.ink3)),
          ]),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 92,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: saved ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: AppColors.primary, width: 1.3),
            ),
            child: busy
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 15, color: fg),
                    const SizedBox(width: 4),
                    Text(saved ? 'محفوظة' : 'حفظ', style: _t(13, FontWeight.w800, fg)),
                  ]),
          ),
        ),
      ]),
    );
  }
}

// ── One list (kit-1 #4; A6–A7): add from here, drag to reorder, × to remove, rename, share ──────────────────────

class KitListScreen extends ConsumerStatefulWidget {
  final int id;

  /// Straight into the picker (a list just made in A3).
  final bool add;
  const KitListScreen({super.key, required this.id, this.add = false});
  @override
  ConsumerState<KitListScreen> createState() => _KitListScreenState();
}

class _KitListScreenState extends ConsumerState<KitListScreen> {
  List<KitProduct>? _items;

  @override
  void initState() {
    super.initState();
    // Not safePush: its double-tap guard would drop this push right after the one that opened the list.
    if (widget.add) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? context.push('/business/picks/${widget.id}/add') : null);
  }

  Future<void> _do(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) _kitToast(context, bizError(e, true));
    }
    // Done or refused: back to the server's list either way, so a later change elsewhere shows (audit 16 Dec).
    _items = null;
    if (mounted) setState(() {});
  }

  void _add() => safePush(context, '/business/picks/${widget.id}/add');

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(kitMineProvider);
    final m = mine.valueOrNull;
    final l = m?.list(widget.id);
    if (m != null && l == null) {
      return Scaffold(
          appBar: AppBar(), body: Center(child: Text('لم تعد هذه القائمة موجودة', style: _t(15, FontWeight.w700, context.col.ink2))));
    }
    if (l == null) {
      // «مختاراتي» did not load (offline): a way back and a retry, not a spinner for ever.
      return Scaffold(
        backgroundColor: context.col.bg,
        appBar: _kitBar(context, 'مختاراتي'),
        body: Center(
          child: mine.hasError
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(bizError(mine.error!, true), textAlign: TextAlign.center, style: _t(14, FontWeight.w600, context.col.ink2)),
                  TextButton(onPressed: () => ref.read(kitMineProvider.notifier).load(), child: const Text('إعادة المحاولة')),
                ])
              : const CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    final items = _items ?? l.items;
    final max = m!.maxItems;
    final n = ref.read(kitMineProvider.notifier);
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: _kitBar(context, l.name, actions: [
        PopupMenuButton<String>(
          icon: Icon(Icons.more_horiz_rounded, color: context.col.ink0),
          onSelected: (v) async {
            if (v == 'rename') {
              final name = await _askName(context, title: 'اسم القائمة', initial: l.name, taken: (v) => ref.read(kitMineProvider).valueOrNull?.nameTaken(v, except: l.id) ?? false);
              if (name != null) await _do(() => n.updateList(l.id, name: name));
            } else if (v == 'delete') {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('حذف القائمة؟', style: _t(18, FontWeight.w800, ctx.col.ink0)),
                  content: Text('ستُحذف «${l.name}» من مختاراتي. المنتجات نفسها لا تتأثر.',
                      style: _t(14, FontWeight.w500, ctx.col.ink2, h: 1.5)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true), child: Text('حذف', style: _t(14, FontWeight.w800, AppColors.danger))),
                  ],
                ),
              );
              if (ok != true) return;
              // The screen closes only once the list is really deleted; refused or offline, she stays on it and is told.
              try {
                await n.deleteList(l.id);
                if (context.mounted) Navigator.of(context).maybePop();
              } catch (e) {
                if (context.mounted) _kitToast(context, bizError(e, true));
              }
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rename', child: Text('تغيير الاسم', style: _t(14, FontWeight.w600, context.col.ink0))),
            PopupMenuItem(value: 'delete', child: Text('حذف القائمة', style: _t(14, FontWeight.w600, AppColors.danger))),
          ],
        ),
      ]),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Text(items.isEmpty ? '0 من $max منتجات' : '${items.length} من $max منتجات · اسحب لتغيير الترتيب',
              style: _t(13, FontWeight.w500, context.col.ink3)),
        ),
        if (items.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: _KitOutlineButton(label: '+ إضافة منتجات', onTap: _add)),
        Expanded(
          child: items.isEmpty
              ? _KitEmpty(
                  icon: Icons.add_box_outlined,
                  title: 'القائمة فارغة',
                  line: 'ابدأ بإضافة منتجات تحب مشاركتها. يمكنك إضافة حتى $max منتجات.',
                  action: SizedBox(width: 230, child: _PrimaryButton(label: '+ إضافة منتجات', onTap: _add)),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: items.length,
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, _, __) =>
                      Material(color: context.col.surface, elevation: 6, borderRadius: BorderRadius.circular(12), child: child),
                  onReorder: (a, b) {
                    final list = [...items];
                    final x = list.removeAt(a);
                    list.insert(b > a ? b - 1 : b, x);
                    setState(() => _items = list);
                    _do(() => n.updateList(l.id, order: list.map((p) => p.id).toList()));
                  },
                  itemBuilder: (_, i) {
                    final p = items[i];
                    return Container(
                      key: ValueKey(p.id),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border.withValues(alpha: 0.6)))),
                      child: Row(children: [
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8, top: 8, bottom: 8),
                              child: Icon(Icons.drag_indicator_rounded, color: context.col.ink3)),
                        ),
                        GestureDetector(
                          onTap: () => safePush(context, '/product/${p.id}'),
                          child: Opacity(opacity: p.available ? 1 : 0.45, child: _Thumbs(items: [p], size: 58)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(13.5, FontWeight.w600, context.col.ink0, h: 1.35)),
                            const SizedBox(height: 3),
                            p.available
                                ? Text(_kitLyd(context, p), style: _t(15, FontWeight.w900, context.col.ink0))
                                : Text('نفدت الكمية، لن يظهر في المنشور', style: _t(12, FontWeight.w600, AppColors.danger)),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'إزالة',
                          onPressed: () {
                            setState(() => _items = [...items]..removeAt(i));
                            _do(() => n.updateList(l.id, remove: [p.id]));
                          },
                          icon: Icon(Icons.close_rounded, color: context.col.ink3, size: 20),
                        ),
                      ]),
                    );
                  },
                ),
        ),
        if (l.available.isNotEmpty)
          _KitBottom(child: _PrimaryButton(label: 'شارك القائمة', onTap: () => openKitShare(context, (kind: 'list', ref: '${l.id}')))),
      ]),
    );
  }

  @override
  void didUpdateWidget(covariant KitListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _items = null;
  }
}

// ── The share flow (kit-2): ماذا → الشكل → التصميم → النص والمشاركة ────────────────────────────────────────────

/// Opens the share flow. [what] given → it starts at «الشكل». [shop] = a reseller's white-label posts of [shopItems].
Future<void> openKitShare(BuildContext context, KitWhat? what, {KitShop? shop, List<KitProduct>? shopItems}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitShareScreen(what: what, shop: shop, shopItems: shopItems)));

/// A single product's photo did not load: no post is made (it would be a blank tile).
class _KitPhotoMissing implements Exception {
  const _KitPhotoMissing();
}

class _Fmt {
  final String id, title, sub;
  final IconData icon;
  const _Fmt(this.id, this.title, this.sub, this.icon);
}

const _fmtPost45 = _Fmt('post45', 'منشور طولي 4:5', 'منتج واحد في كل صورة', Icons.crop_portrait_rounded);
const _fmtPostPage = _Fmt('post45', 'منشور طولي 4:5', 'صورة واحدة', Icons.crop_portrait_rounded);
const _fmtPost11 = _Fmt('post11', 'منشور مربع 1:1', 'منتج واحد في كل صورة', Icons.crop_square_rounded);
const _fmtGrid = _Fmt('grid', 'شبكة منتجات', '2 أو 4 أو 6 منتجات في صورة واحدة', Icons.grid_view_rounded);
const _fmtCarousel = _Fmt('carousel', 'عرض شرائح', 'غلاف، ثم منتج في كل شريحة، ثم الكود', Icons.view_carousel_outlined);
const _fmtStory = _Fmt('story', 'ستوري وحالة واتساب 9:16', 'صورة طولية', Icons.smartphone_rounded);
const _fmtStoryEach = _Fmt('story', 'ستوري وحالة واتساب 9:16', 'قصة طولية لكل منتج', Icons.smartphone_rounded);
const _fmtPhotos = _Fmt('photos', 'صور المنتجات والنص فقط', 'لمن يصمم منشوراته بنفسه', Icons.photo_library_outlined);

class KitShareScreen extends ConsumerStatefulWidget {
  final KitWhat? what;
  final KitShop? shop;
  final List<KitProduct>? shopItems;
  const KitShareScreen({super.key, this.what, this.shop, this.shopItems});
  @override
  ConsumerState<KitShareScreen> createState() => _KitShareScreenState();
}

class _KitShareScreenState extends ConsumerState<KitShareScreen> {
  late int _step = widget.what != null || widget.shop != null ? 1 : 0;
  KitWhat? _what;
  String? _whatLabel;
  String _fmt = '';
  int _gridN = 4;
  KitStyle _style = KitStyle.white;
  bool _showPrice = true, _showName = false;
  late final _title = TextEditingController(text: widget.shop == null ? '' : 'مختاراتنا لك');
  final _pager = PageController();
  int _page = 0;

  // Capture: slides are drawn one at a time under the screen, then saved as 1080-wide PNGs.
  final _capKey = GlobalKey();
  Widget? _capSlide;
  List<String>? _files;
  String _filesKey = '';
  bool _busy = false;

  bool get _reseller => widget.shop != null;

  @override
  void initState() {
    super.initState();
    _what = widget.what;
  }

  @override
  void dispose() {
    _title.dispose();
    _pager.dispose();
    super.dispose();
  }

  KitData? _data() {
    if (_reseller) {
      final items = widget.shopItems ?? const [];
      return KitData(
          kind: items.length == 1 ? 'product' : 'list',
          title: items.length == 1 ? items.first.name : (_title.text.trim().isEmpty ? widget.shop!.name : _title.text.trim()),
          link: widget.shop!.url,
          code: '',
          products: items,
          hashtags: const ['#تسوق_اونلاين', '#ليبيا']);
    }
    if (_what == null) return null;
    return ref.watch(kitDataProvider(_what!)).valueOrNull;
  }

  List<_Fmt> _formats(KitData d) {
    final n = d.products.length;
    if (_reseller) return [_fmtPost45, if (n >= 2) _fmtGrid, if (n >= 2) _fmtCarousel, _fmtPhotos];
    if (d.kind == 'product') return [_fmtPost45, _fmtPost11, _fmtStory, _fmtPhotos];
    if (d.kind == 'list') {
      return [_fmtPost45, _fmtPost11, if (n >= 2) _fmtGrid, if (n >= 2) _fmtCarousel, n >= 2 ? _fmtStoryEach : _fmtStory, _fmtPhotos];
    }
    // The «download Baahy» advert (spec v2): a 4:5 post or a 9:16 story, in the style she picks.
    if (d.kind == 'app') return const [_fmtPostPage, _fmtStory];
    // Category / brand / store / app / offer: the 4:5 post is one picture of the whole thing, not one per product.
    return [_fmtPostPage, if (n >= 2) _fmtGrid, if (n >= 2) _fmtCarousel, _fmtStory, _fmtPhotos];
  }

  List<int> _gridOptions(int n) => [2, 4, 6].where((x) => x <= n).toList();

  bool _styleable(KitData d) =>
      !_reseller &&
      (_fmt == 'grid' || (_fmt == 'story' && d.kind != 'app') || ((_fmt == 'post45' || _fmt == 'post11') && !d.isCollection));

  bool _nameable(KitData d) =>
      !_reseller &&
      !(_fmt == 'story' && (d.kind == 'offer' || d.kind == 'app')) &&
      d.firstName.isNotEmpty &&
      !(d.isCollection && _fmt == 'post45');

  /// The slides of the chosen format, in order.
  List<Widget> _slides(KitData d) {
    final ps = d.products.take(10).toList();
    final name = _showName && _nameable(d);
    final shop = widget.shop;
    if (shop != null) {
      return switch (_fmt) {
        'grid' => [KitShopGrid(shop: shop, items: ps.take(_gridCount(ps.length)).toList(), title: d.title, showPrice: _showPrice)],
        'carousel' => [for (final p in ps) KitShopOne(shop: shop, p: p, showPrice: _showPrice), KitShopClose(shop: shop)],
        _ => [for (final p in ps) KitShopOne(shop: shop, p: p, showPrice: _showPrice)],
      };
    }
    if (d.kind == 'app') return [BizAdvert(style: ref.read(advStyleProvider), story: _fmt == 'story', data: _advData(d))];
    switch (_fmt) {
      case 'post45':
      case 'post11':
        if (d.isCollection) {
          return [d.kind == 'offer' ? KitPostOffer(d: d) : KitPostCollection(d: d)];
        }
        return [for (final p in ps) KitPostOne(d: d, p: p, style: _style, square: _fmt == 'post11', showName: name, showPrice: _showPrice)];
      case 'grid':
        return [
          KitPostGrid(d: d, items: ps.take(_gridCount(ps.length)).toList(), title: d.title, style: _style, showName: name, showPrice: _showPrice)
        ];
      case 'carousel':
        return [
          KitCarCover(d: d, title: d.title, subtitle: d.subtitle, showName: name),
          for (final p in ps) KitCarSlide(p: p, showPrice: _showPrice),
          KitCarClose(d: d),
        ];
      case 'story':
        // Kit stories (board kit-stories-APPROVED-v2, Emad 17 Dec): replace the old beige card.
        if (d.kind == 'offer') return [KitStoryOffer(d: d, style: _style)];
        if (d.isCollection) return [KitStoryCollection(d: d, style: _style, showPrice: _showPrice, showName: name)];
        return [for (final p in ps) KitStoryProduct(d: d, p: p, style: _style, showPrice: _showPrice, showName: name)];
    }
    return const [];
  }

  AdvData _advData(KitData d) => AdvData.of(d, ref.read(appConfigProvider));

  String _key() =>
      '$_fmt|$_gridN|$_style|$_showPrice|$_showName|${_title.text}|${_what?.kind}:${_what?.ref}|${ref.read(advStyleProvider).name}|${ref.read(advPickProvider)}';

  /// The post data the saved pictures were drawn from (products whose photo did not load are left out) and what was
  /// left out, for the caption sheet.
  KitData? _drawn;
  String? _dropNote;

  /// Loads the photos; answers the ones that failed twice (one retry: a blip should not cost a product).
  Future<Set<String>> _precachePhotos(Set<String> urls) async {
    Future<Set<String>> pass(Iterable<String> us) async {
      final bad = <String>{};
      await Future.wait([
        for (final u in us) precacheImage(CachedNetworkImageProvider(u), context, onError: (_, __) => bad.add(u)),
      ]);
      return bad;
    }

    final first = await pass(urls);
    if (first.isEmpty || !mounted) return first;
    return pass(first);
  }

  /// Draws every slide and saves it (1080 px wide). Cached until something on the post changes.
  /// A product whose photo does not load is never exported as a blank tile: it is left out of the post (and the
  /// caption); a single product without its photo throws [_KitPhotoMissing].
  Future<List<String>> _render(KitData d) async {
    final key = _key();
    if (_files != null && _filesKey == key) return _files!;
    // baahy.com draws the pictures when it can (24 Dec 2026: their look changes there, with no app build); null means
    // draw them here as before. Reseller posts are always drawn here for now.
    if (widget.shop == null && _what != null && d.kind == 'app') {
      // The advert: the design she picked among the ones staff uploaded.
      final ads = await (_adsF[_adsKey()] ?? _askAds());
      if (!mounted) return const [];
      if (ads != null) {
        final f = [advPicked(ads, ref.read(advPickProvider)).file];
        _files = f;
        _filesKey = key;
        _drawn = d;
        _dropNote = null;
        return f;
      }
    }
    if (widget.shop == null && _what != null && d.kind != 'app') {
      final dir = await getTemporaryDirectory();
      final server = await kitServerPictures(_what!,
          fmt: _fmt, grid: _gridN, style: _style.name, price: _showPrice, name: _showName && _nameable(d), dir: dir.path);
      if (!mounted) return const [];
      if (server != null) {
        _files = server;
        _filesKey = key;
        _drawn = d;
        _dropNote = null;
        return server;
      }
    }
    // Photos first, so every slide is drawn with its pictures (a slide drawn before its photo arrives is blank).
    final urls = <String>{
      for (final p in d.products.take(10)) Product.resolveImageUrl(p.image) ?? '',
      Product.resolveImageUrl(widget.shop?.logo) ?? '',
    }..remove('');
    final failed = await _precachePhotos(urls);
    if (!mounted) return const [];
    var drawn = d;
    String? note;
    if (d.kind != 'app') {
      bool ok(KitProduct p) {
        final u = Product.resolveImageUrl(p.image);
        return u != null && !failed.contains(u);
      }

      final all = d.products.take(10).toList();
      final kept = all.where(ok).toList();
      final lost = all.length - kept.length;
      if (lost > 0) {
        if (kept.isEmpty || d.kind == 'product') throw const _KitPhotoMissing();
        // A list's subtitle counts all its products: not true of this post any more.
        drawn = d.withProducts(kept, keepSubtitle: d.kind != 'list');
        note = 'تعذّر تحميل بعض الصور، فلم يُضف إلى المنشور: ${kitCount(lost)}';
      }
    }
    final slides = _slides(drawn);
    await Future.wait([
      for (final a in const [
        'assets/images/badge_appstore.png',
        'assets/images/badge_googleplay.png',
        'assets/images/kit_wordmark_white.png',
        'assets/images/logo_wordmark.png'
      ])
        precacheImage(AssetImage(a), context).catchError((_) {}),
      if (d.kind == 'app') advertPrecache(context, _advData(d)),
    ]);
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final out = <String>[];
    for (var i = 0; i < slides.length; i++) {
      if (!mounted) break;
      setState(() => _capSlide = slides[i]);
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(Duration(milliseconds: _fmt == 'story' ? 350 : 60));
      await WidgetsBinding.instance.endOfFrame;
      final b = _capKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) continue;
      final img = await b.toImage(pixelRatio: 1080 / b.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) continue;
      // A neutral name: a reseller's posts are white-label, and the name shows when the file is shared.
      final f = File('${dir.path}/post-$stamp-${i + 1}.png');
      await f.writeAsBytes(data.buffer.asUint8List());
      out.add(f.path);
    }
    if (mounted) setState(() => _capSlide = null);
    _files = out;
    _filesKey = key;
    _drawn = drawn;
    _dropNote = note;
    return out;
  }

  /// What the caption describes: the products the pictures show (a grid shows 2 / 4 / 6 of them).
  KitData _captionData(KitData d) {
    final drawn = _drawn ?? d;
    final n = _gridCount(drawn.products.length);
    if (_fmt != 'grid' || drawn.products.length <= n) return drawn;
    return drawn.withProducts(drawn.products.take(n).toList(), keepSubtitle: drawn.kind != 'list');
  }

  /// How many the grid shows: the chosen 2 / 4 / 6, or fewer (an even number) when products were left out because
  /// their photo did not load, so the grid never has a hole.
  int _gridCount(int available) {
    if (available >= _gridN) return _gridN;
    return available > 1 && available.isOdd ? available - 1 : available;
  }

  void _pickWhat(String kind) async {
    final m = ref.read(kitMineProvider).valueOrNull;
    switch (kind) {
      case 'app':
      case 'offer':
        setState(() {
          _what = (kind: kind, ref: null);
          _whatLabel = null;
        });
      case 'campaign':
        _kitToast(context, 'الحملات قريباً');
      default:
        final picked = await showModalBottomSheet<({KitWhat w, String label})>(
          context: context,
          isScrollControlled: true,
          backgroundColor: context.col.surface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (_) => _WhatPicker(kind: kind, mine: m ?? const KitMine()),
        );
        if (picked != null && mounted) {
          setState(() {
            _what = picked.w;
            _whatLabel = picked.label;
          });
        }
    }
  }

  void _next(KitData? d) {
    if (_step == 0) {
      if (_what == null) return;
      setState(() {
        _step = 1;
        _fmt = '';
      });
    } else if (_step == 1) {
      if (d == null || _fmt.isEmpty) return;
      if (_fmt == 'photos') {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => KitPhotoPackScreen(d: d, shop: widget.shop, what: _what)));
        return;
      }
      setState(() {
        _step = 2;
        _page = 0;
      });
    } else if (d != null) {
      _openCaption(d);
    }
  }

  Future<void> _openCaption(KitData d) async {
    setState(() => _busy = true);
    List<String> files = const [];
    var missing = false;
    try {
      files = await _render(d);
    } on _KitPhotoMissing {
      missing = true;
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (files.isEmpty) {
      _kitToast(context,
          missing ? 'تعذّر تحميل صورة المنتج، تحقق من الاتصال وحاول مرة أخرى' : 'تعذّر تجهيز الصور، حاول مرة أخرى');
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.col.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CaptionSheet(
          d: _captionData(d), files: files, showPrice: _showPrice, shop: widget.shop, format: _fmt, what: _what, note: _dropNote),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = _reseller || _what == null ? null : ref.watch(kitDataProvider(_what!));
    // The advert redraws with her style pick and the live payment methods.
    ref.watch(advStyleProvider);
    ref.watch(advPickProvider);
    ref.watch(appConfigProvider);
    final d = _data();
    final title =
        _step == 0 ? 'مشاركة' : (d?.isCollection ?? false ? d!.title : (d?.kind == 'list' || _reseller ? (d?.title ?? '') : 'منتج'));
    final ui0 = Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(17, FontWeight.w800, context.col.ink0)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            final first = widget.what != null || _reseller ? 1 : 0;
            if (_step > first) {
              setState(() => _step--);
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
      ),
      body: Column(children: [
        _Stepper(step: _step),
        Expanded(
          child: switch (_step) {
            0 => _stepWhat(context),
            _ when async != null && async.hasError && d == null => _errorView(context, async.error!),
            _ when d == null => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
            1 => _stepFormat(context, d),
            _ => _stepDesign(context, d),
          },
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: _PrimaryButton(
              label: _step == 2 ? 'التالي: النص والمشاركة' : 'التالي',
              busy: _busy,
              onTap: (_step == 0 && _what == null) || (_step == 1 && (_fmt.isEmpty || d == null)) ? null : () => _next(d),
            ),
          ),
        ),
      ]),
    );
    return Stack(children: [
      // Drawn under the screen, captured one slide at a time (never seen).
      Positioned(
        left: 0,
        top: 0,
        width: 360,
        // Material: outside the Scaffold, text would otherwise get Flutter's yellow "no Material" underline.
        child: IgnorePointer(
          child: Material(
            type: MaterialType.transparency,
            child: RepaintBoundary(key: _capKey, child: _capSlide ?? const SizedBox(width: 360, height: 1)),
          ),
        ),
      ),
      Positioned.fill(child: ui0),
    ]);
  }

  Widget _errorView(BuildContext context, Object e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(bizError(e, true), textAlign: TextAlign.center, style: _t(15, FontWeight.w700, context.col.ink2, h: 1.5)),
            const SizedBox(height: 10),
            TextButton(onPressed: () => ref.invalidate(kitDataProvider(_what!)), child: const Text('إعادة المحاولة')),
          ]),
        ),
      );

  // Step 1 · ماذا تريد أن تشارك؟
  Widget _stepWhat(BuildContext context) {
    final p = ref.watch(bizHubProvider).valueOrNull?.programme;
    final tiles = <(String, IconData, String, String)>[
      ('product', Icons.sell_outlined, 'منتج واحد', 'من المنتجات المحفوظة'),
      ('list', Icons.collections_bookmark_outlined, 'قائمة من مختاراتي', 'حتى 10 منتجات'),
      ('category', Icons.grid_view_rounded, 'قسم', 'مثل: عطور نسائية'),
      ('brand', Icons.star_border_rounded, 'علامة تجارية', 'مثل: adidas'),
      ('store', Icons.storefront_outlined, 'متجر', 'كل منتجات المتجر'),
      // «حملة من باهي» (greyed «قريباً») removed before launch: it did nothing but say «الحملات قريباً» (22 Dec).
      ('app', Icons.phone_iphone_rounded, 'تطبيق باهي', 'التطبيق كاملاً'),
      (
        'offer',
        Icons.percent_rounded,
        'عرض الطلب الأول',
        'خصم ${pctL(p?.discount ?? 10)} لعميلك الجديد، حتى ${pct(p?.discountCap ?? 39)} د.ل'
      ),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 16), children: [
      Text('ماذا تريد أن تشارك؟', style: _t(21, FontWeight.w900, context.col.ink0)),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
        children: [
          for (final (k, icon, label, sub) in tiles)
            _WhatTile(
              icon: icon,
              label: label,
              sub: _what?.kind == k && _whatLabel != null ? _whatLabel! : sub,
              selected: _what?.kind == k,
              disabled: false,
              onTap: () => _pickWhat(k),
            ),
        ],
      ),
    ]);
  }

  // Step 2 · اختر الشكل
  Widget _stepFormat(BuildContext context, KitData d) {
    final fmts = _formats(d);
    final gridOpts = _gridOptions(d.products.length);
    if (!gridOpts.contains(_gridN) && gridOpts.isNotEmpty) _gridN = gridOpts.contains(4) ? 4 : gridOpts.last;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 16), children: [
      Text('اختر الشكل', style: _t(21, FontWeight.w900, context.col.ink0)),
      const SizedBox(height: 2),
      Text(_reseller ? 'منشورات متجرك' : 'منشورات فيسبوك وإنستغرام', style: _t(13.5, FontWeight.w500, context.col.ink2)),
      const SizedBox(height: 12),
      for (final f in fmts)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => setState(() => _fmt = f.id),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: _fmt == f.id ? _tealSoft.withValues(alpha: context.isDark ? 0.12 : 0.6) : context.col.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _fmt == f.id ? AppColors.primary : context.col.border, width: _fmt == f.id ? 1.6 : 1),
              ),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration:
                      BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), borderRadius: BorderRadius.circular(10)),
                  child: Icon(f.icon, color: AppColors.teal700, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.title, style: _t(15, FontWeight.w800, context.col.ink0)),
                    Text(f.sub, style: _t(12.5, FontWeight.w500, context.col.ink3)),
                  ]),
                ),
                if (f.id == 'grid' && gridOpts.length > 1)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final n in gridOpts)
                      GestureDetector(
                        onTap: () => setState(() {
                          _fmt = 'grid';
                          _gridN = n;
                        }),
                        child: Container(
                          width: 30,
                          height: 30,
                          margin: const EdgeInsetsDirectional.only(start: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _gridN == n && _fmt == 'grid' ? _navy2 : context.col.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _gridN == n && _fmt == 'grid' ? _navy2 : context.col.border),
                          ),
                          child:
                              Text('$n', style: _t(13, FontWeight.w800, _gridN == n && _fmt == 'grid' ? Colors.white : context.col.ink0)),
                        ),
                      ),
                  ]),
              ]),
            ),
          ),
        ),
    ]);
  }

  // The design step previews what will be shared: baahy.com's pictures when it draws them (24 Dec 2026), else the
  // slides drawn here. Asked again whenever a choice changes; the answer is kept for «التالي».
  String? _pvKey;
  List<String>? _pvFiles;
  bool _pvBusy = false;
  /// The advert designs baahy.com drew for her, per format (staff upload them, as many as they like, 24 Dec 2026);
  /// null = the built-in three, drawn here.
  final Map<String, List<KitAdvert>?> _ads = {};
  final Map<String, Future<List<KitAdvert>?>> _adsF = {};

  String _adsKey() => '$_fmt|${_style.name}';

  Future<List<KitAdvert>?> _askAds() {
    final k = _adsKey();
    return _adsF[k] ??= () async {
      final dir = await getTemporaryDirectory();
      final ads = await kitServerAdverts(fmt: _fmt, style: _style.name, dir: dir.path);
      final v = (ads == null || ads.isEmpty) ? null : ads;
      if (mounted) setState(() => _ads[k] = v);
      return v;
    }();
  }

  void _preview(KitData d) {
    final key = _key();
    if (widget.shop != null || _what == null || _pvKey == key || d.kind == 'app') return;
    _pvKey = key;
    _pvBusy = true;
    _pvFiles = null;
    () async {
      final dir = await getTemporaryDirectory();
      final files = await kitServerPictures(_what!,
          fmt: _fmt, grid: _gridN, style: _style.name, price: _showPrice, name: _showName && _nameable(d), dir: dir.path);
      if (!mounted || _pvKey != key) return;
      setState(() {
        _pvBusy = false;
        _pvFiles = files;
        if (files != null) {
          _files = files;
          _filesKey = key;
          _drawn = d;
          _dropNote = null;
        }
      });
    }();
  }

  // Step 3 · التصميم: live preview, styles, toggles
  Widget _stepDesign(BuildContext context, KitData d) {
    _preview(d);
    final app = d.kind == 'app' && widget.shop == null && _what != null;
    if (app) _askAds();
    final ads = app ? _ads[_adsKey()] : null;
    final adsBusy = app && !_ads.containsKey(_adsKey());
    final picked = ads == null ? null : advPicked(ads, ref.watch(advPickProvider));
    final pv = app ? (picked == null ? null : [picked.file]) : _pvFiles;
    final slides = (app ? adsBusy : _pvBusy)
        ? [const Center(child: CircularProgressIndicator(color: AppColors.primary))]
        : pv != null
            ? [for (final f in pv) Image.file(File(f), fit: BoxFit.contain)]
            : _slides(d);
    final styles = _styleable(d);
    final nameable = _nameable(d);
    // The first-order offer's own picture (4:5 / story) carries no price: no switch that changes nothing (24 Dec 2026).
    final priceRow = !(d.kind == 'offer' && (_fmt == 'post45' || _fmt == 'story'));
    final code = ref.watch(bizHubProvider).valueOrNull?.member?.code ?? d.code;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.44,
        child: PageView.builder(
          controller: _pager,
          itemCount: slides.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => Center(
            child: Container(
              decoration: BoxDecoration(boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: context.isDark ? 0.4 : 0.12), blurRadius: 24, offset: const Offset(0, 8))
              ]),
              child: slides[i],
            ),
          ),
        ),
      ),
      if (slides.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < slides.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: i == _page ? 16 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration:
                  BoxDecoration(color: i == _page ? AppColors.primary : context.col.border, borderRadius: BorderRadius.circular(9999)),
            ),
        ]),
        const SizedBox(height: 2),
        Center(child: Text(kitImages(slides.length), style: _t(12, FontWeight.w600, context.col.ink3))),
      ],
      // The grid shows 2 / 4 / 6 of the list: say so (the caption names only those).
      if (_fmt == 'grid' && d.products.take(10).length > _gridN) ...[
        const SizedBox(height: 8),
        Center(
            child: Text('تعرض الشبكة $_gridN من ${kitCount(d.products.take(10).length)}',
                style: _t(12.5, FontWeight.w600, context.col.ink2))),
      ],
      if (d.kind == 'app') ...[
        const SizedBox(height: 16),
        if (adsBusy)
          const SizedBox(height: 120)
        else if (ads != null && picked != null)
          AdvServerPicker(
              ads: ads, value: picked.id, story: _fmt == 'story', onPick: (id) => ref.read(advPickProvider.notifier).set(id))
        else
          AdvStylePicker(
            value: ref.watch(advStyleProvider),
            story: _fmt == 'story',
            data: _advData(d),
            onPick: (s) => ref.read(advStyleProvider.notifier).set(s),
          ),
      ],
      if (styles) ...[
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final s in KitStyle.values)
            GestureDetector(
              onTap: () => setState(() => _style = s),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: switch (s) {
                        KitStyle.white => null,
                        KitStyle.tiffany => _kTiffanyGrad,
                        KitStyle.dark => const LinearGradient(colors: [Color(0xFF22262B), Color(0xFF141619)]),
                        KitStyle.light => const LinearGradient(
                            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDF4F8), Colors.white]),
                      },
                      color: s == KitStyle.white ? Colors.white : null,
                      border: Border.all(color: _style == s ? AppColors.primary : context.col.border, width: _style == s ? 3 : 1),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(s.label, style: _t(12.5, _style == s ? FontWeight.w800 : FontWeight.w500, context.col.ink1)),
                ]),
              ),
            ),
        ]),
      ],
      if (_reseller && (_fmt == 'grid')) ...[
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          maxLength: 30,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'عنوان المنشور', counterText: ''),
          style: _t(15, FontWeight.w700, context.col.ink0),
        ),
      ],
      if (d.kind != 'app' && (priceRow || nameable)) ...[
      const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(
            color: context.col.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.col.border)),
        child: Column(children: [
          if (priceRow) _toggle(context, 'أظهر السعر', null, _showPrice, (v) => setState(() => _showPrice = v)),
          if (nameable) ...[
            if (priceRow) Divider(height: 1, color: context.col.border),
            _toggle(context, 'أظهر اسمي', '«من اختيارات ${d.firstName}» أعلى المنشور', _showName, (v) => setState(() => _showName = v)),
          ],
        ]),
      ),
      ],
      if (!_reseller) ...[
        const SizedBox(height: 10),
        // The carousel prints them on its closing slide only.
        Text(_fmt == 'carousel' ? 'كودك $code ورمز QR في الشريحة الأخيرة' : 'كودك $code ورمز QR يظهران دائماً على المنشور',
            textAlign: TextAlign.center, style: _t(12.5, FontWeight.w500, context.col.ink3)),
      ],
    ]);
  }

  Widget _toggle(BuildContext context, String label, String? sub, bool v, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: _t(15, FontWeight.w800, context.col.ink0)),
              if (sub != null) Text(sub, style: _t(12, FontWeight.w500, context.col.ink3)),
            ]),
          ),
          Switch.adaptive(value: v, activeTrackColor: AppColors.primary, onChanged: on),
        ]),
      );
}

class _Stepper extends StatelessWidget {
  final int step;
  const _Stepper({required this.step});
  @override
  Widget build(BuildContext context) {
    Widget dot(int i, String label) {
      final on = i <= step;
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? AppColors.primary : context.col.border),
          child: Text('${i + 1}', style: _t(11, FontWeight.w800, on ? Colors.white : context.col.ink2)),
        ),
        const SizedBox(width: 5),
        Text(label, style: _t(12.5, i == step ? FontWeight.w800 : FontWeight.w500, i == step ? context.col.ink0 : context.col.ink3)),
      ]);
    }

    Widget line() => Expanded(child: Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 8), color: context.col.border));
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
      child: Row(children: [dot(0, 'ماذا'), line(), dot(1, 'الشكل'), line(), dot(2, 'التصميم')]),
    );
  }
}

class _WhatTile extends StatelessWidget {
  final IconData icon;
  final String label, sub;
  final bool selected, disabled;
  final VoidCallback onTap;
  const _WhatTile(
      {required this.icon, required this.label, required this.sub, required this.selected, required this.disabled, required this.onTap});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: disabled ? 0.5 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? _tealSoft.withValues(alpha: context.isDark ? 0.12 : 0.6) : context.col.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? AppColors.primary : context.col.border, width: selected ? 1.6 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                decoration:
                    BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 19, color: AppColors.teal700),
              ),
              const Spacer(),
              // The title shrinks to fit rather than being cut off («قائمة من مختار…» on a small phone at large text, 22 Dec);
              // the line under it may hold a picked product's name, so it keeps the ellipsis.
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(label, maxLines: 1, style: _t(14.5, FontWeight.w800, context.col.ink0))),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, FontWeight.w500, context.col.ink3)),
            ]),
          ),
        ),
      );
}

/// Picks the product / list / saved page to share.
class _WhatPicker extends StatelessWidget {
  final String kind;
  final KitMine mine;
  const _WhatPicker({required this.kind, required this.mine});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    String hint = '';
    if (kind == 'product') {
      final seen = <int>{};
      for (final l in mine.lists) {
        for (final p in l.available) {
          if (!seen.add(p.id)) continue;
          rows.add(_row(context, _Thumbs(items: [p], size: 48), p.name, _kitLyd(context, p),
              (w: (kind: 'product', ref: '${p.id}'), label: p.name)));
        }
      }
      hint = 'تظهر هنا المنتجات المحفوظة في قوائمك. احفظ أي منتج من صفحته («احفظ»).';
    } else if (kind == 'list') {
      for (final l in mine.lists) {
        final ok = l.available.isNotEmpty;
        rows.add(Opacity(
          opacity: ok ? 1 : 0.45,
          child: _row(context, _Thumbs(items: l.items, size: 48), l.name, ok ? kitCount(l.available.length) : 'لا توجد منتجات متوفرة',
              ok ? (w: (kind: 'list', ref: '${l.id}'), label: l.name) : null),
        ));
      }
      hint = 'احفظ المنتجات في قوائم من صفحة المنتج («احفظ»)';
    } else {
      for (final s in mine.saved.where((s) => s.kind == kind)) {
        // The server sends each saved page's picture (category photo, store / brand logo) and a category's parent:
        // shown here (Emad 29 Dec: «why the categories don't have thumbnail images?»); the bookmark only without one.
        final mark = Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.bookmark_rounded, color: AppColors.teal700),
        );
        rows.add(_row(
            context,
            s.image == null
                ? mark
                : Container(
                    width: 48,
                    height: 48,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: AppColors.cardImageBg, borderRadius: BorderRadius.circular(10)),
                    child: CachedNetworkImage(
                        imageUrl: Product.resolveImageUrl(s.image) ?? s.image!,
                        fit: kind == 'category' ? BoxFit.cover : BoxFit.contain,
                        memCacheWidth: 150,
                        errorWidget: (_, __, ___) => mark),
                  ),
            s.label,
            s.sub,
            (w: (kind: s.kind, ref: s.ref), label: s.label)));
      }
      hint = switch (kind) {
        'category' => 'افتح صفحة أي قسم واضغط «احفظ» ليظهر هنا',
        'brand' => 'افتح صفحة أي علامة تجارية واضغط «احفظ» لتظهر هنا',
        _ => 'افتح صفحة أي متجر واضغط «احفظ» ليظهر هنا',
      };
    }
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 10),
          Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
            child: Text(
                switch (kind) {
                  'product' => 'اختر منتجاً',
                  'list' => 'اختر قائمة',
                  'category' => 'اختر قسماً',
                  'brand' => 'اختر علامة تجارية',
                  _ => 'اختر متجراً'
                },
                style: _t(20, FontWeight.w900, context.col.ink0)),
          ),
          if (rows.isNotEmpty)
            Flexible(child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 18), children: rows)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Text(rows.isEmpty ? 'لا يوجد شيء محفوظ بعد. $hint' : hint,
                textAlign: TextAlign.center, style: _t(13, FontWeight.w500, context.col.ink2, h: 1.5)),
          ),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, Widget lead, String title, String? sub, ({KitWhat w, String label})? value) => InkWell(
        onTap: value == null ? null : () => Navigator.pop(context, value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.col.border))),
          child: Row(children: [
            lead,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(14, FontWeight.w700, context.col.ink0, h: 1.35)),
                if (sub != null) Text(sub, style: _t(12.5, FontWeight.w600, context.col.ink3)),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: context.col.ink3),
          ]),
        ),
      );
}

// ── Captions (kit-2 #4): three tones, copy, share to ──────────────────────────────────────────────────────────

/// A name inside Arabic text, isolated: «Caterpillar» or «adidas» at the start of a line no longer pulls the line
/// left-to-right and jumbles it once pasted into WhatsApp / Facebook (audit 22 Dec).
String _kitIso(String s) => '\u2068$s\u2069';

/// Every line starts right-to-left (RLM), whatever its first word, for plain-text apps that guess per line.
String _kitRtl(String text) => text.split('\n').map((l) => l.isEmpty ? l : '\u200F$l').join('\n');

/// «120 د.ل», or «من 120 د.ل» for a product with sizes at different prices.
String _kitMoney(KitProduct p) => '${p.hasSizes ? 'من ' : ''}${p.price} د.ل';

/// A picture's type for the share sheet: baahy.com's pictures are JPEG, the ones drawn here PNG.
String _kitMime(String f) => RegExp(r'\.jpe?g$', caseSensitive: false).hasMatch(f) ? 'image/jpeg' : 'image/png';

/// «مفصّل» adds the product lines, so it only differs from «قصير» on a post with several products (24 Dec 2026:
/// one product, the first-order offer and the app advert showed the same text twice).
bool kitHasDetailed(KitData d) => !(d.kind == 'product' || d.kind == 'offer' || d.kind == 'app' || d.products.isEmpty);

/// The post text in one of three tones: short · detailed · with hashtags. Her code first, then the link.
String kitCaption(KitData d, String tone, {bool price = true, KitShop? shop}) {
  final link = d.link.replaceFirst(RegExp(r'^https?://'), '');
  final ps = d.products.take(10).toList();
  String line(KitProduct p) => '• ${_kitIso(p.name)}${price ? ': ${_kitMoney(p)}' : ''}';
  String priced(KitProduct p) => price ? ' بسعر ${p.hasSizes ? 'يبدأ ' : ''}${_kitMoney(p)}' : '';
  final String head;
  final String cta;
  if (shop != null) {
    head = d.kind == 'product' ? '${_kitIso(ps.first.name)}${priced(ps.first)}' : _kitIso(d.title);
    cta = 'اطلب الآن من ${_kitIso(shop.name)}: ${shop.host}\nالدفع عند الاستلام';
  } else {
    // «\u200E» keeps «10%» in that order once pasted into Facebook / WhatsApp (plain text, no isolation there).
    final dd = '\u200E${pct(d.discount)}';
    head = switch (d.kind) {
      'product' => '${_kitIso(ps.first.name)}${priced(ps.first)}، من تطبيق باهي.',
      'list' => '${_kitIso(d.title)}: ${d.subtitle ?? 'منتجات مختارة من تطبيق باهي'}.',
      // No counts and no delivery time (Emad, advert v2): the server's subtitle is not used here.
      'app' => 'تطبيق باهي: كل الأقسام من متاجر متعددة في تطبيق واحد.',
      'offer' => 'عرض الطلب الأول من تطبيق باهي.',
      _ => '${_kitIso(d.title)}: ${d.subtitle ?? 'في تطبيق باهي'}.',
    };
    cta = 'حمّل تطبيق باهي واستخدم كود الخصم ${d.code} لتحصل على خصم $dd%* على أول طلب: $link\n*تطبق الشروط';
  }
  final detailedBody = kitHasDetailed(d) ? '\n\n${ps.map(line).join('\n')}' : '';
  final short = '$head\n$cta';
  final tags = shop == null ? d.hashtags : d.hashtags.where((t) => t != '#باهي').toList();
  return _kitRtl(switch (tone) {
    'detailed' => '$head$detailedBody\n\n$cta',
    'tags' => tags.isEmpty ? short : '$short\n\n${tags.join(' ')}',
    _ => short,
  });
}

/// Saves the files to the phone's Photos. False = no permission (or it failed).
Future<bool> _kitToPhotos(List<String> files) async {
  try {
    if (!await Gal.hasPermission() && !await Gal.requestPermission()) return false;
    for (final f in files) {
      await Gal.putImage(f);
    }
    return true;
  } catch (_) {
    return false;
  }
}

class _CaptionSheet extends StatefulWidget {
  final KitData d;
  final List<String> files;
  final bool showPrice;
  final KitShop? shop;
  final String format;
  final KitWhat? what;

  /// What was left out of the pictures (a photo that did not load), shown under the title.
  final String? note;
  const _CaptionSheet(
      {required this.d, required this.files, required this.showPrice, this.shop, required this.format, this.what, this.note});
  @override
  State<_CaptionSheet> createState() => _CaptionSheetState();
}

class _CaptionSheetState extends State<_CaptionSheet> {
  String _tone = 'short';
  bool _busy = false;

  String get _text => kitCaption(widget.d, _tone, price: widget.showPrice, shop: widget.shop);

  void _count(String target) {
    final w = widget.what;
    if (w != null) kitShared(widget.format, w);
  }

  Future<void> _go(String target) async {
    if (_busy) return;
    setState(() => _busy = true);
    final text = _text;
    final files = [for (final f in widget.files) XFile(f, mimeType: _kitMime(f))];
    final origin = _kitOrigin(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      _count(target);
      // Direct sharing (Emad 16 Dec): a story goes into the app's story editor; a post into its post screen.
      // Whatever a phone cannot do directly falls back to the share window (or, for Instagram / TikTok, to
      // «saved to Photos + open the app»).
      final story = widget.format == 'story' && widget.files.isNotEmpty;
      // The story editors take one picture: a list's stories (one per product) go to Photos with the steps instead of
      // silently sharing the first one only (audit 22 Dec).
      final stories = story && widget.files.length > 1;
      final share = ShareParams(files: files, text: text, sharePositionOrigin: origin);
      switch (target) {
        case 'instagram':
          if (stories) return await _storiesToPhotos('instagram');
          if (story && await DirectShare.story('instagram', widget.files.first, text: text)) return;
          if (!story && await DirectShare.send('instagram', widget.files, text)) {
            if (mounted) _kitToast(context, 'تم نسخ النص، الصقه في الوصف');
            return;
          }
          await _saveAndOpen('instagram');
        case 'tiktok':
          await _saveAndOpen('tiktok');
        case 'save':
          final saved = await _kitToPhotos(widget.files);
          if (mounted) {
            _kitToast(
                context,
                saved
                    ? 'حُفظت ${widget.files.length == 1 ? 'الصورة' : 'الصور'} في صورك، ونُسخ النص'
                    : 'اسمح لباهي بحفظ الصور من إعدادات الهاتف');
          }
        case 'facebook':
          if (stories) return await _storiesToPhotos('facebook');
          if (story && await DirectShare.story('facebook', widget.files.first, text: text)) return;
          if (mounted) _kitToast(context, 'تم نسخ النص، الصقه في المنشور');
          if (await DirectShare.facebookPost(widget.files) || await DirectShare.send('facebook', widget.files, text)) return;
          await SharePlus.instance.share(share);
        default: // whatsapp, other
          if (target == 'whatsapp' && await DirectShare.send('whatsapp', widget.files, text)) return;
          // iPhone: WhatsApp keeps the pictures but drops the text, which is on the clipboard (as for Facebook).
          if (target == 'whatsapp' && Platform.isIOS && mounted) _kitToast(context, 'النص منسوخ، الصقه في واتساب');
          await SharePlus.instance.share(share);
      }
    } catch (_) {
      if (mounted) _kitToast(context, 'تعذّرت المشاركة، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Instagram (iPhone posts) and TikTok take no pictures from other apps: save them to Photos, the text is
  /// already copied, then show the steps and open the app.
  Future<void> _saveAndOpen(String app) async {
    // iPhone, one picture (Emad 17 Dec): no manual picking: «افتح إنستغرام» opens its new-post screen with the
    // picture chosen. Several pictures cannot be handed over, so a carousel keeps the Photos steps.
    if (app == 'instagram' && Platform.isIOS && widget.files.length == 1) {
      final file = widget.files.first;
      await showDialog(
          context: context,
          builder: (_) => _AppStep(
              app: app,
              count: 1,
              direct: () async {
                if (await DirectShare.instagramPost(file)) return true;
                // In Photos: Instagram opens and she picks it there.
                if (await _kitToPhotos([file])) return false;
                // Nothing saved (Photos not allowed): never open Instagram empty; the share window instead.
                if (mounted) {
                  _kitToast(context, 'اسمح لباهي بحفظ الصور من إعدادات الهاتف، أو استخدم «مشاركة» بدلاً من ذلك');
                  await SharePlus.instance.share(ShareParams(
                      files: [XFile(file, mimeType: _kitMime(file))], text: _text, sharePositionOrigin: _kitOrigin(context)));
                }
                return true;
              }));
      return;
    }
    final saved = await _kitToPhotos(widget.files);
    if (!mounted) return;
    if (!saved) {
      _kitToast(context, 'اسمح لباهي بحفظ الصور من إعدادات الهاتف، أو استخدم «مشاركة» بدلاً من ذلك');
      await SharePlus.instance.share(ShareParams(
          files: [for (final f in widget.files) XFile(f, mimeType: _kitMime(f))], text: _text, sharePositionOrigin: _kitOrigin(context)));
      return;
    }
    await showDialog(context: context, builder: (_) => _AppStep(app: app, count: widget.files.length));
  }

  /// A list's stories (one picture each) for Instagram / Facebook: all saved to Photos, then the steps.
  Future<void> _storiesToPhotos(String app) async {
    final saved = await _kitToPhotos(widget.files);
    if (!mounted) return;
    if (!saved) {
      _kitToast(context, 'اسمح لباهي بحفظ الصور من إعدادات الهاتف، أو استخدم «مشاركة» بدلاً من ذلك');
      await SharePlus.instance.share(ShareParams(
          files: [for (final f in widget.files) XFile(f, mimeType: _kitMime(f))], text: _text, sharePositionOrigin: _kitOrigin(context)));
      return;
    }
    await showDialog(context: context, builder: (_) => _AppStep(app: app, count: widget.files.length, stories: true));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
                child: Container(
                    width: 44, height: 5, decoration: BoxDecoration(color: context.col.border, borderRadius: BorderRadius.circular(9999)))),
            const SizedBox(height: 14),
            Text('نص المنشور', style: _t(21, FontWeight.w900, context.col.ink0)),
            if (widget.note != null) ...[
              const SizedBox(height: 6),
              Text(widget.note!, style: _t(13, FontWeight.w600, AppColors.danger, h: 1.5)),
            ],
            const SizedBox(height: 12),
            Row(children: [
              for (final (k, label) in [
                const ('short', 'قصير'),
                if (kitHasDetailed(widget.d)) const ('detailed', 'مفصّل'),
                const ('tags', 'مع وسوم')
              ])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tone = k),
                    child: Container(
                      height: 38,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _tone == k ? _navy2 : context.col.surfaceSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(label, style: _t(13.5, FontWeight.w800, _tone == k ? Colors.white : context.col.ink1)),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.28),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: context.col.border)),
              child: SingleChildScrollView(child: SelectableText(_text, style: _t(13.5, FontWeight.w500, context.col.ink0, h: 1.6))),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _text));
                  if (context.mounted) _kitToast(context, 'تم نسخ النص');
                },
                icon: const Icon(Icons.copy_rounded, size: 16, color: AppColors.teal700),
                label: Text('نسخ النص', style: _t(14, FontWeight.w800, AppColors.teal700)),
              ),
            ),
            Text('شارك على', style: _t(15, FontWeight.w800, context.col.ink0)),
            const SizedBox(height: 10),
            Row(children: [
              _Target(
                  label: 'فيسبوك',
                  icon: Icons.facebook_rounded,
                  fg: const Color(0xFF1877F2),
                  bg: const Color(0xFFE7F0FE),
                  onTap: () => _go('facebook')),
              _Target(
                  label: 'إنستغرام',
                  icon: Icons.camera_alt_outlined,
                  fg: const Color(0xFFD1309A),
                  bg: const Color(0xFFFBE4F2),
                  onTap: () => _go('instagram')),
              _Target(
                  label: 'تيك توك',
                  icon: Icons.music_note_rounded,
                  fg: const Color(0xFF111111),
                  bg: const Color(0xFFEDEFF1),
                  onTap: () => _go('tiktok')),
              _Target(
                  label: 'واتساب',
                  icon: Icons.chat_bubble_outline_rounded,
                  fg: const Color(0xFF25A35A),
                  bg: const Color(0xFFE6F8EC),
                  onTap: () => _go('whatsapp')),
              _Target(
                  label: 'حفظ الصور',
                  icon: Icons.download_rounded,
                  fg: context.col.ink0,
                  bg: context.col.surfaceSoft,
                  onTap: () => _go('save')),
            ]),
            if (_busy)
              const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: AppColors.primary, minHeight: 2)),
          ]),
        ),
      );
}

class _Target extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color fg, bg;
  final VoidCallback onTap;
  const _Target({required this.label, required this.icon, required this.fg, required this.bg, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: context.isDark ? fg.withValues(alpha: 0.15) : bg, borderRadius: BorderRadius.circular(14)),
              // A near-black icon (TikTok) on the dark tile is read in white there.
              child: Icon(icon, color: context.isDark && fg.computeLuminance() < 0.05 ? Colors.white : fg, size: 24),
            ),
            const SizedBox(height: 6),
            Text(label, style: _t(12.5, FontWeight.w700, context.col.ink0)),
          ]),
        ),
      );
}

/// Instagram (iPhone posts) and TikTok take no text from other apps: the caption is copied, the pictures are in
/// Photos (kit-2 #5; TikTok 16 Dec).
class _AppStep extends StatelessWidget {
  final String app; // instagram | tiktok | facebook (stories only)
  final int count;
  /// Saves the picture and opens Instagram's post screen with it; true when done (iPhone, one picture).
  final Future<bool> Function()? direct;

  /// A list's stories, saved to Photos: one story per picture, posted from the app's story screen.
  final bool stories;

  /// Board share 2C (29 Dec 2026): «حُفظت الصورة في صورك، ونُسخ النص» on top, the steps without «(حُفظت في صورك)».
  final bool savedTitle;
  const _AppStep({required this.app, required this.count, this.direct, this.stories = false, this.savedTitle = false});
  @override
  Widget build(BuildContext context) {
    final tiktok = app == 'tiktok';
    final facebook = app == 'facebook';
    final name = tiktok ? 'تيك توك' : (facebook ? 'فيسبوك' : 'إنستغرام');
    Widget step(int n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1), shape: BoxShape.circle),
              child: Text('$n', style: _t(12, FontWeight.w800, AppColors.teal700)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: _t(14, FontWeight.w600, context.col.ink0, h: 1.45))),
          ]),
        );
    return Dialog(
      backgroundColor: context.col.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(height: 14),
          Text(
              stories
                  ? 'حُفظت ${kitImages(count)} في صورك'
                  : savedTitle
                      ? 'حُفظت الصورة في صورك، ونُسخ النص'
                      : 'تم نسخ النص، الصقه في $name',
              textAlign: TextAlign.center, style: _t(19, FontWeight.w900, context.col.ink0, h: 1.35)),
          const SizedBox(height: 6),
          Text(stories ? '$name يستقبل قصة واحدة من التطبيقات الأخرى، فانشر القصص من صورك' : '$name لا يستقبل النص من التطبيقات الأخرى',
              textAlign: TextAlign.center, style: _t(13, FontWeight.w500, context.col.ink2, h: 1.5)),
          const SizedBox(height: 16),
          if (stories) ...[
            step(1, 'افتح $name وابدأ قصة جديدة'),
            step(2, 'اختر الصور من صورك بالترتيب، صورة لكل قصة'),
            step(3, 'النص منسوخ: الصقه في القصة إن أردت'),
          ] else if (direct != null) ...[
            step(1, 'اضغط «افتح إنستغرام»، وستظهر الصورة جاهزة للنشر'),
            step(2, 'اضغط «التالي»، ثم اضغط مطولاً في خانة الوصف'),
            step(3, 'اختر «لصق»'),
          ] else ...[
          step(1, savedTitle && tiktok
              ? 'اضغط «+» ثم «تحميل»، واختر الصورة'
              : tiktok
              ? (count == 1 ? 'اضغط «+» ثم «تحميل»، واختر الصورة (حُفظت في صورك)' : 'اضغط «+» ثم «تحميل»، واختر الصور (حُفظت في صورك)')
              : (count == 1 ? 'اختر الصورة في إنستغرام (حُفظت في صورك)' : 'اختر الصور في إنستغرام (حُفظت في صورك)')),
          step(2, 'اضغط مطولاً في خانة الوصف'),
          step(3, 'اختر «لصق»'),
          ],
          const SizedBox(height: 8),
          _PrimaryButton(
            label: 'افتح $name',
            onTap: () async {
              Navigator.pop(context);
              if (direct != null && await direct!()) return;
              final tries = tiktok
                  ? ['tiktok://', 'snssdk1233://', 'https://www.tiktok.com/']
                  : facebook
                      ? ['fb://', 'https://www.facebook.com/']
                      : ['instagram://app', 'https://www.instagram.com/'];
              for (final u in tries) {
                try {
                  if (await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)) return;
                } catch (_) {}
              }
            },
          ),
        ]),
      ),
    );
  }
}

// ── Photo pack (kit-2 #6): the clean photos + the text, for those who design their own ─────────────────────

class KitPhotoPackScreen extends StatefulWidget {
  final KitData d;
  final KitShop? shop;
  final KitWhat? what;
  const KitPhotoPackScreen({super.key, required this.d, this.shop, this.what});
  @override
  State<KitPhotoPackScreen> createState() => _KitPhotoPackScreenState();
}

class _KitPhotoPackScreenState extends State<KitPhotoPackScreen> {
  late final List<String> _all = [
    for (final p in widget.d.products.take(10))
      if (widget.d.kind == 'product') ...p.images.isEmpty ? [if (p.image != null) p.image!] : p.images else if (p.image != null) p.image!,
  ];
  late final Set<String> _on = _all.toSet();
  bool _busy = false;

  String get _text {
    final d = widget.d;
    // A collection: one photo per product, so an unticked photo takes its product out of the text too (24 Dec 2026).
    final ps = d.kind == 'product' ? d.products.take(10) : d.products.take(10).where((p) => p.image == null || _on.contains(p.image));
    final lines = ps.map((p) => '${_kitIso(p.name)}: ${_kitMoney(p)}').join('\n');
    if (widget.shop != null) return _kitRtl('$lines\n\nاطلب الآن من ${_kitIso(widget.shop!.name)}: ${widget.shop!.host}');
    return _kitRtl(
        '$lines\n\nكود الخصم: ${d.code} (خصم \u200E${pct(d.discount)}%* على أول طلب في تطبيق باهي، تطبق الشروط)\n${d.link.replaceFirst(RegExp(r'^https?://'), '')}');
  }

  Future<void> _save() async {
    if (_on.isEmpty || _busy) return;
    setState(() => _busy = true);
    final paths = <String>[];
    var failed = 0;
    try {
      final dir = await getTemporaryDirectory();
      final dio = Dio();
      var i = 0;
      for (final img in _all.where(_on.contains)) {
        // One photo that does not download is skipped and counted: it no longer stops the others.
        try {
          final url = Product.resolveImageUrl(img);
          if (url == null) throw const FormatException();
          final res = await dio.get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
          final bytes = res.data;
          if (bytes == null) throw const FormatException();
          // Photos does not take every format (WebP on older phones): saved as JPEG.
          final jpg = await compute(_toJpeg, Uint8List.fromList(bytes));
          if (jpg == null) throw const FormatException();
          // A neutral name (a reseller's photos are white-label).
          final f = File('${dir.path}/photo-${DateTime.now().millisecondsSinceEpoch}-${++i}.jpg');
          await f.writeAsBytes(jpg);
          paths.add(f.path);
        } catch (_) {
          failed++;
        }
      }
      await Clipboard.setData(ClipboardData(text: _text));
      if (paths.isEmpty) {
        if (mounted) _kitToast(context, 'تعذّر تنزيل الصور، تحقق من الاتصال وحاول مرة أخرى');
        return;
      }
      final ok = await _kitToPhotos(paths);
      if (widget.what != null) kitShared('photos', widget.what!);
      if (mounted) {
        _kitToast(
            context,
            !ok
                ? 'تعذّر حفظ الصور. اسمح لباهي بحفظ الصور من إعدادات الهاتف'
                : failed == 0
                    ? 'حُفظت ${kitImages(paths.length)} في صورك، ونُسخ النص'
                    : 'حُفظت ${kitImages(paths.length)} في صورك، ولم تُنزَّل ${kitImages(failed)} لتعذّر الاتصال. نُسخ النص');
      }
    } catch (_) {
      if (mounted) _kitToast(context, 'تعذّر تنزيل الصور، تحقق من الاتصال وحاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.col.bg,
        appBar: AppBar(
          title: Text('صور المنتجات والنص', style: _t(17, FontWeight.w800, context.col.ink0)),
          centerTitle: true,
          backgroundColor: context.col.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          Text('صور المنتجات كما في التطبيق، بدون أي إضافات. صمّم منشورك بنفسك.',
              style: _t(13.5, FontWeight.w500, context.col.ink2, h: 1.5)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final img in _all)
                GestureDetector(
                  onTap: () => setState(() => _on.contains(img) ? _on.remove(img) : _on.add(img)),
                  child: Stack(children: [
                    Positioned.fill(
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: _on.contains(img) ? AppColors.primary : context.col.border, width: _on.contains(img) ? 1.6 : 1),
                        ),
                        child: CachedNetworkImage(
                            imageUrl: Product.resolveImageUrl(img) ?? '',
                            fit: BoxFit.contain,
                            memCacheWidth: 300,
                            errorWidget: (_, __, ___) => const SizedBox.shrink()),
                      ),
                    ),
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _on.contains(img) ? AppColors.primary : Colors.white,
                          border: Border.all(color: _on.contains(img) ? AppColors.primary : context.col.borderStrong),
                        ),
                        child: _on.contains(img) ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                      ),
                    ),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: context.col.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.col.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('النص والأسعار', style: _t(15, FontWeight.w800, context.col.ink0))),
                GestureDetector(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: _text));
                    if (context.mounted) _kitToast(context, 'تم نسخ النص');
                  },
                  child: Row(children: [
                    const Icon(Icons.copy_rounded, size: 15, color: AppColors.teal700),
                    const SizedBox(width: 4),
                    Text('نسخ', style: _t(13.5, FontWeight.w800, AppColors.teal700)),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              SelectableText(_text, style: _t(13, FontWeight.w500, context.col.ink1, h: 1.6)),
            ]),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _PrimaryButton(label: 'حفظ ${kitImages(_on.length)}', busy: _busy, onTap: _save),
              const SizedBox(height: 4),
              Text('تُحفظ في صور هاتفك', style: _t(12, FontWeight.w500, context.col.ink3)),
            ]),
          ),
        ),
      );
}

/// Any picture → JPEG (runs off the screen thread). null = not a picture.
Uint8List? _toJpeg(Uint8List bytes) {
  final im = img.decodeImage(bytes);
  if (im == null) return null;
  final flat = im.hasAlpha ? (img.Image(width: im.width, height: im.height)..clear(img.ColorRgb8(255, 255, 255))) : null;
  if (flat != null) img.compositeImage(flat, im);
  return Uint8List.fromList(img.encodeJpg(flat ?? im, quality: 92));
}

// ── The shared list, as the customer sees it (kit-7 #1, in the app) ─────────────────────────────────────────

class KitSetScreen extends ConsumerWidget {
  final String code;
  final int id;
  const KitSetScreen({super.key, required this.code, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(kitPublicSetProvider((code: code, id: id)));
    final s = a.valueOrNull;
    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(backgroundColor: context.col.bg, surfaceTintColor: Colors.transparent, elevation: 0),
      body: a.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : s == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(a.hasError ? 'تعذّر فتح القائمة، تحقق من الاتصال' : 'هذه القائمة لم تعد متاحة',
                          textAlign: TextAlign.center, style: _t(15, FontWeight.w700, context.col.ink2)),
                      const SizedBox(height: 12),
                      TextButton(onPressed: () => context.go('/home'), child: const Text('تسوّق من باهي')),
                    ]),
                  ),
                )
              : ListView(padding: EdgeInsets.zero, children: [
                  if (s.bar.isNotEmpty && _offerStillHers(ref))
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      color: _tealSoft.withValues(alpha: context.isDark ? 0.14 : 1),
                      child: Row(children: [
                        const Icon(Icons.card_giftcard_rounded, size: 17, color: AppColors.teal700),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_isoPct(s.bar), style: _t(13, FontWeight.w700, AppColors.teal700))),
                      ]),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(s.name, style: _t(24, FontWeight.w900, context.col.ink0)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(s.subtitle, style: _t(13.5, FontWeight.w500, context.col.ink3)),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.68),
                    itemCount: s.products.length,
                    itemBuilder: (_, i) {
                      final p = s.products[i];
                      return GestureDetector(
                        onTap: () => safePush(context, '/product/${p.id}'),
                        child: Container(
                          decoration: BoxDecoration(
                              color: context.col.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.col.border)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.all(6),
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(color: AppColors.cardImageBg, borderRadius: BorderRadius.circular(10)),
                                child: CachedNetworkImage(
                                    imageUrl: Product.resolveImageUrl(p.image) ?? '',
                                    fit: BoxFit.contain,
                                    memCacheWidth: 400,
                                    errorWidget: (_, __, ___) => const SizedBox.shrink()),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: _t(13, FontWeight.w700, context.col.ink0, h: 1.35)),
                                const SizedBox(height: 4),
                                Row(children: [
                                  Text(_kitLyd(context, p), style: _t(15, FontWeight.w900, context.col.ink0)),
                                  if (p.oldPrice != null) ...[
                                    const SizedBox(width: 6),
                                    Text('${p.oldPrice}',
                                        style: _t(12, FontWeight.w500, context.col.ink3).copyWith(decoration: TextDecoration.lineThrough)),
                                  ],
                                ]),
                              ]),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
                ]),
    );
  }
}

/// iPad shows the share sheet as a popover and needs where it comes from (share_plus refuses without it).
Rect? _kitOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

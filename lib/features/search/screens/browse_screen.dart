import 'dart:math' show min;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/product.dart';
import '../../../core/providers/home_provider.dart';
import '../../../core/providers/zone_provider.dart';
import '../../../core/utils/l10n.dart';
import '../../../core/utils/navigation.dart';
import '../../../shared/theme/app_theme.dart';
import '../../vendor/widgets/stores_tab.dart';
import '../../campaign/widgets/campaign_widgets.dart';
import '../../cards/cards_screens.dart' show CardsCategoryTile, cardsEnabledProvider;

const _kCols = 3;
const _kGap = 10.0;
/// Both tabs' search bars use this exact height so the page below does not jump when switching tabs.
const _kSearchBarH = 44.0;

// Errors propagate (no `catch → []`): an empty list with nothing loading used to
// spin forever. The screen shows an error + Retry and invalidates this.
final _browseCategoriesProvider = FutureProvider<List<Category>>((ref) async {
  ref.watch(zoneProvider); // her area decides which categories have products (catalogue radius)
  final res = await ApiClient.instance.dio.get('/categories');
  final list = (res.data?['data'] as List?)
          ?.map((c) => Category.fromJson(c as Map<String, dynamic>))
          .toList() ??
      [];
  return list;
});

class BrowseScreen extends ConsumerStatefulWidget {
  final int? deepCategoryId;
  /// 'stores' opens the Stores tab (used by the home "Shop by store" See all link).
  final String? initialTab;
  const BrowseScreen({super.key, this.deepCategoryId, this.initialTab});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  int? _activeCategoryId;
  bool _deepLinked = false;
  final _scrollCtrl = ScrollController();
  final _subcatKey = GlobalKey();
  final _storeSearchCtrl = TextEditingController();
  late int _tab = widget.initialTab == 'stores' ? 1 : 0; // 0 = categories, 1 = stores

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _storeSearchCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(BrowseScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialTab != old.initialTab && widget.initialTab == 'stores') {
      setState(() => _tab = 1);
    }
    if (widget.deepCategoryId != old.deepCategoryId &&
        widget.deepCategoryId != null) {
      _deepLinked = false;
      _activeCategoryId = null;
    }
  }

  void _selectCategory(int id, bool wasActive) {
    setState(() => _activeCategoryId = wasActive ? null : id);
    // The selected row stays in place and the subcategory panel opens below it. When the panel opens
    // below the bottom of the screen (the last rows), scroll just enough to show it, never moving the
    // tapped row off the top (Emad 21 Dec 2026: the last category opened its list out of sight).
    if (!wasActive) WidgetsBinding.instance.addPostFrameCallback((_) => _revealSubcats());
  }

  void _revealSubcats() {
    final box = _subcatKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !_scrollCtrl.hasClients) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final pos = _scrollCtrl.position;
    final top = viewport.getOffsetToReveal(box, 0.0).offset;      // offset that puts the panel at the top
    final bottom = viewport.getOffsetToReveal(box, 1.0).offset;   // offset that puts the panel at the bottom
    if (pos.pixels >= bottom - 1) return;                          // already fully in view
    // The tapped row sits just above the panel: never scroll the panel's top higher than 45% down the screen,
    // so a long list scrolls into view only as far as the row can stay visible.
    final cap = top - pos.viewportDimension * 0.45;
    final target = min(bottom, cap < pos.pixels ? pos.pixels : cap).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if (target <= pos.pixels + 1) return;
    _scrollCtrl.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeProvider);
    final categoriesAsync = ref.watch(_browseCategoriesProvider);
    final categories = categoriesAsync.valueOrNull?.isNotEmpty == true
        ? categoriesAsync.valueOrNull!
        : home.categories;

    if (categories.isNotEmpty &&
        !_deepLinked &&
        widget.deepCategoryId != null) {
      _deepLinked = true;
      final targetId = widget.deepCategoryId!;
      final isRoot = categories.any((c) => c.id == targetId);
      if (isRoot) {
        _activeCategoryId = targetId;
      } else {
        for (final root in categories) {
          if (root.children.any((child) => child.id == targetId)) {
            _activeCategoryId = root.id;
            break;
          }
        }
        _activeCategoryId ??= categories.first.id;
      }
    }

    final activeIdx = _activeCategoryId == null
        ? -1
        : categories.indexWhere((c) => c.id == _activeCategoryId);
    // «الكروت» is the LAST cell while the cards department is on for her (Emad 21 Dec 2026; it was first).
    final trail = ref.watch(cardsEnabledProvider) ? 1 : 0;
    final activeRow = activeIdx == -1 ? -1 : activeIdx ~/ _kCols;
    final rowCount = ((categories.length + trail) / _kCols).ceil();

    final activeCategory = activeIdx == -1 ? null : categories[activeIdx];

    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.col.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Search bar ─────────────────────────────────────────────────
            // Categories tab: tap-through to the full search. Stores tab: filters the list.
            if (_tab == 0)
              GestureDetector(
                onTap: () => safePush(context, '/search'),
                child: Container(
                  height: _kSearchBarH,
                  alignment: Alignment.center,
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color:
                        isDark ? context.col.surfaceSoft : context.col.surface,
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: context.col.borderStrong, width: 1.0),
                  ),
                  child: Row(children: [
                    Icon(Icons.search, size: 17, color: context.col.ink1),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(context.s.searchHint,
                          style:
                              TextStyle(color: context.col.ink1, fontSize: 13)),
                    ),
                    GestureDetector(
                      onTap: () => safePush(context, '/search/camera'),
                      behavior: HitTestBehavior.opaque,
                      // 40x40 hit area; the icon keeps its original spot at the end edge
                      child: Container(
                        width: 40, height: 40,
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Icon(Icons.camera_alt_outlined,
                            size: 17, color: context.col.ink1),
                      ),
                    ),
                  ]),
                ),
              )
            else
              Container(
                height: _kSearchBarH,
                alignment: Alignment.center,
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? context.col.surfaceSoft : context.col.surface,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: context.col.borderStrong, width: 1.0),
                ),
                child: Row(children: [
                  Icon(Icons.search, size: 17, color: context.col.ink1),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _storeSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      style: TextStyle(color: context.col.ink0, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        hintText: context.s.searchStoreHint,
                        hintStyle:
                            TextStyle(color: context.col.ink1, fontSize: 13),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_storeSearchCtrl.text.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(_storeSearchCtrl.clear),
                      behavior: HitTestBehavior.opaque,
                      // 40x40 hit area; the icon keeps its original spot at the end edge
                      child: Container(
                        width: 40, height: 40,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Icon(Icons.close, size: 17, color: context.col.ink1),
                      ),
                    ),
                ]),
              ),

            // ── Tabs: التصنيفات | المتاجر ───────────────────────────────────
            _BrowseTabs(
              index: _tab,
              labels: [context.s.categoriesTab, context.s.storesTab],
              onChanged: (i) {
                FocusScope.of(context).unfocus();
                setState(() => _tab = i);
              },
            ),

            Expanded(
              child: _tab == 1
                  ? StoresTab(
                      categories: categories,
                      query: _storeSearchCtrl.text,
                    )
                  : CustomScrollView(
                      controller: _scrollCtrl,
                      slivers: [
                        // The tab bar already says «التصنيفات»; no second heading (Emad, 2026-11-17).
                        const SliverToBoxAdapter(child: SizedBox(height: 12)),

                        // ── First row: the running campaign (nothing when none) ──
                        const SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          sliver: SliverToBoxAdapter(child: CampaignBrowseTile()),
                        ),

                        if (categories.isEmpty && categoriesAsync.isLoading)
                          const SliverFillRemaining(
                            child: Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.teal),
                            ),
                          )
                        else if (categories.isEmpty)
                          // Failed (or came back empty) and home has none cached either.
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.wifi_off_rounded,
                                      size: 48, color: context.col.ink4),
                                  const SizedBox(height: 10),
                                  Text(context.s.loadError,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: context.col.ink1,
                                        fontFamily: 'Manrope',
                                        fontFamilyFallback: const ['Tajawal'],
                                      )),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () => ref
                                        .invalidate(_browseCategoriesProvider),
                                    icon: const Icon(Icons.refresh_rounded,
                                        size: 18),
                                    label: Text(context.s.retry),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          // ── Category rows with inline subcategory panel ─────────────
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (ctx, rowIdx) {
                                  final start = rowIdx * _kCols;
                                  final end = min(start + _kCols,
                                      categories.length + trail);
                                  // null = the cards tile.
                                  final rowCats = [
                                    for (var k = start; k < end; k++)
                                      k < categories.length ? categories[k] : null,
                                  ];
                                  final isActiveRow = rowIdx == activeRow;

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // ── Row of category cards ──────────────────────
                                      // Selected card gets flex:2 (2× wider → 2× taller via AspectRatio)
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          for (int j = 0; j < _kCols; j++) ...[
                                            if (j > 0)
                                              const SizedBox(width: _kGap),
                                            Expanded(
                                              flex: (j < rowCats.length &&
                                                      rowCats[j] != null &&
                                                      rowCats[j]!.id ==
                                                          _activeCategoryId)
                                                  ? 4
                                                  : 3,
                                              child: j >= rowCats.length
                                                  ? const SizedBox()
                                                  : rowCats[j] == null
                                                      ? CardsCategoryTile(
                                                          isDark: isDark)
                                                      : _CategoryCard(
                                                          category: rowCats[j]!,
                                                          label: isAr
                                                              ? rowCats[j]!.nameAr
                                                              : rowCats[j]!.name,
                                                          isDark: isDark,
                                                          onTap: () =>
                                                              _selectCategory(
                                                            rowCats[j]!.id,
                                                            rowCats[j]!.id ==
                                                                _activeCategoryId,
                                                          ),
                                                        ),
                                            ),
                                          ],
                                        ],
                                      ),

                                      // ── Subcategory panel (injected after active row) ──
                                      if (isActiveRow &&
                                          activeCategory != null &&
                                          activeCategory
                                              .children.isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        _SubcategoryList(
                                          key: _subcatKey,
                                          category: activeCategory,
                                          isAr: isAr,
                                          isDark: isDark,
                                        ),
                                      ],

                                      // Row gap (space before next row)
                                      const SizedBox(height: 10),
                                    ],
                                  );
                                },
                                childCount: rowCount,
                              ),
                            ),
                          ),

                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tabs (categories | stores) ────────────────────────────────────────────────

class _BrowseTabs extends StatelessWidget {
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;
  const _BrowseTabs({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.col.border, width: 1)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color:
                            i == index ? AppColors.primary : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: i == index ? AppColors.primary : context.col.ink3,
                      fontFamily: 'Manrope',
                      fontFamilyFallback: const ['Tajawal'],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Category card ─────────────────────────────────────────────────────────────

class _CategoryCard extends StatelessWidget {
  final Category category;
  final String label;
  final bool isDark;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.category,
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Square image — AspectRatio ensures 1:1; flex in parent row drives the size
          AspectRatio(
            aspectRatio: 1.0,
            child: Container(
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
                borderRadius: radius,
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: category.image != null
                    ? CachedNetworkImage(
                        imageUrl: category.image!,
                        fit: BoxFit.cover,
                        memCacheWidth: 320,
                        errorWidget: (_, __, ___) => Icon(
                          Icons.category_outlined,
                          size: 32,
                          color: context.col.ink3,
                        ),
                      )
                    : Icon(
                        Icons.category_outlined,
                        size: 32,
                        color: context.col.ink3,
                      ),
              ),
            ),
          ),
          // Label — same style regardless of selection state
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: context.col.ink0,
                fontFamily: 'Manrope',
                fontFamilyFallback: ['Tajawal'],
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Subcategory list ──────────────────────────────────────────────────────────

class _SubcategoryList extends StatelessWidget {
  final Category category;
  final bool isAr;
  final bool isDark;

  const _SubcategoryList({
    super.key,
    required this.category,
    required this.isAr,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final subcats = category.children;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? context.col.surfaceSoft : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: List.generate(subcats.length, (i) {
            final sub = subcats[i];
            final name = isAr ? sub.nameAr : sub.name;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => safePush(
                      context,
                      '/search/results?q=&category=${sub.id}',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: Row(
                        // RTL: first child → right, last child → left.
                        // text (right) then image (left) matches design.
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              textAlign:
                                  isAr ? TextAlign.right : TextAlign.left,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.col.ink0,
                                fontFamily: 'Manrope',
                                fontFamilyFallback: ['Tajawal'],
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: sub.image != null
                                ? CachedNetworkImage(
                                    imageUrl: sub.image!,
                                    fit: BoxFit.contain,
                                    memCacheWidth: 124,
                                    errorWidget: (_, __, ___) => Icon(
                                      Icons.category_outlined,
                                      size: 28,
                                      color: context.col.ink3,
                                    ),
                                  )
                                : Icon(
                                    Icons.category_outlined,
                                    size: 28,
                                    color: context.col.ink3,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (i < subcats.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: context.col.border,
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

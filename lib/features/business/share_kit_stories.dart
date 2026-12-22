part of 'business_screens.dart';

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// Share kit STORIES 9:16 (board kit-stories-APPROVED-v2, Emad 17 Dec 2026). Source: baahy-ad src/earn/KitStory.tsx.
// They replace the old beige BizShareCard. Same family as the kit posts: styles white / tiffany / dark / سماوي (key winter),
// real product tiles (fitted, never cropped), and one code ticket on every story. Wording: «كود الخصم», «10%*» and
// «للعملاء الجدد · *تطبق الشروط»; the cap is never shown (checkout shows it). Text stays out of the top 250 px and
// the bottom 250 px (Instagram / WhatsApp draw their own controls there).
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

const double _kStoryH = 1920;

/// Tiles on a story are always white, with the style's shadow.
List<BoxShadow> _storyTileShadow(_Sk sk, double Function(double) u) => sk.dark
    ? [BoxShadow(color: const Color(0x66000000), blurRadius: u(60), offset: Offset(0, u(24)))]
    : [BoxShadow(color: const Color(0x1A08122B), blurRadius: u(44), offset: Offset(0, u(18)))];

/// The style's ground.
List<Widget> _storyGround(KitStyle st, _Sk sk, double Function(double) u, {Gradient? whiteGrad}) => [
      Positioned.fill(
          child: DecoratedBox(decoration: BoxDecoration(color: sk.bg, gradient: st == KitStyle.white ? whiteGrad : sk.grad))),
    ];

/// The code ticket on every story: «حمّل تطبيق باهي واستخدم كود الخصم», her code, «خصم 10%* على طلبك الأول»,
/// «للعملاء الجدد · *تطبق الشروط», and the QR (her link) with the store badges.
Widget _storyCta(KitData d, _Sk sk, double Function(double) u) {
  final ink = sk.dark ? Colors.white : _kInk;
  final mute = sk.dark ? const Color(0xADFFFFFF) : _kMute;
  final accent = sk.dark ? _kTiffany : _kTealDark;
  return Container(
    width: u(960),
    height: u(300),
    padding: EdgeInsets.symmetric(horizontal: u(40)),
    decoration: BoxDecoration(
      color: sk.dark ? const Color(0x14FFFFFF) : Colors.white,
      borderRadius: BorderRadius.circular(u(40)),
      border: sk.dark ? Border.all(color: const Color(0x1FFFFFFF), width: u(2)) : null,
      boxShadow: sk.dark ? null : [BoxShadow(color: const Color(0x1F08122B), blurRadius: u(60), offset: Offset(0, u(24)))],
    ),
    child: Row(children: [
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text('حمّل تطبيق باهي واستخدم كود الخصم', maxLines: 1, style: _t(u(32), FontWeight.w500, ink))),
          SizedBox(height: u(12)),
          CustomPaint(
            foregroundPainter: _AdvDash(color: accent, width: u(3), radius: u(18), dash: u(10), gap: u(7)),
            child: Container(
              padding: EdgeInsets.fromLTRB(u(30), u(6), u(30), u(2)),
              decoration: BoxDecoration(
                  color: sk.dark ? const Color(0x141FD7E2) : const Color(0xFFEFFCFD), borderRadius: BorderRadius.circular(u(18))),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(d.code,
                    textDirection: TextDirection.ltr,
                    style: _t(u(64), FontWeight.w800, accent, h: 1.2).copyWith(letterSpacing: u(3))),
              ),
            ),
          ),
          SizedBox(height: u(12)),
          Text.rich(TextSpan(children: [
            TextSpan(text: 'خصم ', style: _t(u(28), FontWeight.w500, mute)),
            TextSpan(text: pctS(d.discount), style: _t(u(28), FontWeight.w700, ink)),
            TextSpan(text: ' على طلبك الأول', style: _t(u(28), FontWeight.w500, mute)),
          ])),
          SizedBox(height: u(4)),
          Text('للعملاء الجدد · *تطبق الشروط', style: _t(u(22), FontWeight.w500, mute)),
        ]),
      ),
      SizedBox(width: u(34)),
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _kitQr(d.link, u(150)),
        SizedBox(height: u(14)),
        Image.asset('assets/images/badge_appstore.png', height: u(34)),
        SizedBox(height: u(6)),
        Image.asset('assets/images/badge_googleplay.png', height: u(34)),
      ]),
    ]),
  );
}

/// The heading of a collection story: name chip, «• علامة تجارية», the big title and the line under it.
Widget _storyHead(KitData d, _Sk sk, double Function(double) u, {bool name = false}) {
  final latin = RegExp(r'^[\x00-\x7F]+$').hasMatch(d.title);
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if (name && d.firstName.isNotEmpty) ...[_kitNameChip(d.firstName, u(30), sk), SizedBox(height: u(18))],
    if (d.label != null)
      Row(children: [
        Container(
            width: u(16), height: u(16), decoration: BoxDecoration(color: sk.dark ? _kTiffany : _kTealDark, shape: BoxShape.circle)),
        SizedBox(width: u(12)),
        Text(d.label!, style: _t(u(34), FontWeight.w700, sk.dark ? _kTiffany : _kTealDark)),
      ]),
    SizedBox(height: u(4)),
    FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(d.title,
          maxLines: 1,
          style: _t(u(latin ? 112 : 108), latin ? FontWeight.w800 : FontWeight.w700, sk.ink, h: 1.15)
              .copyWith(letterSpacing: latin ? -u(1) : 0)),
    ),
    if (d.subtitle != null) ...[
      SizedBox(height: u(10)),
      Text(d.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(u(40), FontWeight.w500, sk.mute, h: 1.3)),
    ],
  ]);
}

// ── 1. collection: brand / store / category with its products (up to 4) ─────────────────────────────────────

class KitStoryCollection extends StatelessWidget {
  final KitData d;
  final KitStyle style;
  final bool showPrice, showName;
  const KitStoryCollection({super.key, required this.d, this.style = KitStyle.white, this.showPrice = true, this.showName = false});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: _kStoryH,
        builder: (context, u) {
          final sk = _skOf(style, u);
          final tint =
              switch (d.kind) { 'category' => const Color(0xFFFBF3F1), 'brand' => const Color(0xFFF6F3EC), _ => const Color(0xFFF3F1FA) };
          final ps = d.products.take(4).toList();
          final lead = _sharedLead(ps);
          // One product: one large tile in the middle, not a half-width tile on one side (audit 22 Dec).
          final one = ps.length == 1;
          final tileW = one ? 640.0 : 466.0;
          final tileH = one ? (showPrice ? 560.0 : 660.0) : (showPrice ? 266.0 : 340.0);
          return Stack(children: [
            ..._storyGround(style, sk, u,
                whiteGrad: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint, Colors.white], stops: const [0, 0.6])),
            Positioned(right: u(70), top: u(260), width: u(940), child: _storyHead(d, sk, u, name: showName)),
            Positioned(
              left: u(60),
              top: u(showName ? 660 : 600),
              width: u(960),
              // Centred rows: three products put the third in the middle, not under one side.
              child: Wrap(alignment: WrapAlignment.center, spacing: u(28), runSpacing: u(28), children: [
                for (final p in ps)
                  SizedBox(
                    width: u(tileW),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _KitTile(image: p.image, w: u(tileW), h: u(tileH), r: u(30), pad: 0.05, u: u, shadow: _storyTileShadow(sk, u)),
                      if (showPrice) ...[
                        SizedBox(height: u(10)),
                        Text(_storyCaption(p.name, lead),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(u(one ? 32 : 26), FontWeight.w500, sk.mute)),
                        _kitPrice(p, u(one ? 48 : 38), sk.ink, sk.mute),
                      ],
                    ]),
                  ),
              ]),
            ),
            Positioned(left: u(60), top: u(1400), child: _storyCta(d, sk, u)),
          ]);
        },
      );
}

// ── 2. first-order offer ──────────────────────────────────────────────────────────────────────────────────────

class KitStoryOffer extends StatelessWidget {
  final KitData d;
  final KitStyle style;
  const KitStoryOffer({super.key, required this.d, this.style = KitStyle.tiffany});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: _kStoryH,
        builder: (context, u) {
          final sk = _skOf(style, u);
          final tiffany = style == KitStyle.tiffany;
          final big = tiffany ? Colors.white : (sk.dark ? _kTiffany : _kTealDark);
          const turns = [-5.0, 3.0, -3.0, 5.0], lift = [10.0, -6.0, 4.0, -10.0];
          return Stack(children: [
            ..._storyGround(style, sk, u),
            Positioned(
                left: 0,
                right: 0,
                top: u(270),
                child: Center(
                    child: Image.asset(tiffany || sk.dark ? 'assets/images/kit_wordmark_white.png' : 'assets/images/logo_wordmark.png',
                        height: u(70)))),
            Positioned(
              left: 0,
              right: 0,
              top: u(400),
              child: Column(children: [
                Text('خصم على طلبك الأول', textAlign: TextAlign.center, style: _t(u(70), FontWeight.w700, sk.ink)),
                Transform.translate(
                  offset: Offset(0, -u(30)),
                  child: Text(pctS(d.discount),
                      textAlign: TextAlign.center,
                      style: _t(u(360), FontWeight.w800, big, h: 1.05).copyWith(
                          letterSpacing: -u(14),
                          shadows: tiffany ? [Shadow(color: const Color(0x2E08122B), blurRadius: u(60), offset: Offset(0, u(24)))] : null)),
                ),
                Transform.translate(
                  offset: Offset(0, -u(66)),
                  child: Text('للعملاء الجدد · *تطبق الشروط', textAlign: TextAlign.center, style: _t(u(44), FontWeight.w500, sk.ink)),
                ),
              ]),
            ),
            Positioned(
              left: u(60),
              top: u(1000),
              width: u(960),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final (i, p) in d.products.take(4).indexed) ...[
                  if (i > 0) SizedBox(width: u(20)),
                  Transform.translate(
                    offset: Offset(0, u(lift[i])),
                    child: Transform.rotate(
                      angle: turns[i] * pi / 180,
                      child: _KitTile(image: p.image, w: u(222), h: u(260), r: u(26), u: u, shadow: _storyTileShadow(sk, u)),
                    ),
                  ),
                ],
              ]),
            ),
            Positioned(left: u(60), top: u(1330), child: _storyCta(d, tiffany ? _skOf(KitStyle.white, u) : sk, u)),
          ]);
        },
      );
}

// ── 3. one product (price and name toggles) ───────────────────────────────────────────────────────────────────

class KitStoryProduct extends StatelessWidget {
  final KitData d;
  final KitProduct p;
  final KitStyle style;
  final bool showPrice, showName;
  const KitStoryProduct(
      {super.key, required this.d, required this.p, this.style = KitStyle.white, this.showPrice = true, this.showName = false});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: _kStoryH,
        builder: (context, u) {
          final sk = _skOf(style, u);
          final name = showName && d.firstName.isNotEmpty;
          final top = name ? 340.0 : 280.0;
          final tileH = showPrice ? 700.0 : 800.0;
          return Stack(children: [
            ..._storyGround(style, sk, u),
            if (name) Positioned(right: u(70), top: u(260), child: _kitNameChip(d.firstName, u(30), sk)),
            Positioned(
                left: u(90),
                top: u(top),
                child: _KitTile(image: p.image, w: u(900), h: u(tileH), r: u(44), pad: 0.06, u: u, shadow: _storyTileShadow(sk, u))),
            Positioned(
              right: u(90),
              top: u(top + tileH + 36),
              width: u(900),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_glueUnits(p.name), maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(u(44), FontWeight.w500, sk.ink, h: 1.3)),
                if (showPrice) ...[SizedBox(height: u(10)), _kitPrice(p, u(72), sk.ink, sk.mute)],
              ]),
            ),
            Positioned(
                left: u(60), top: u(1330), child: _storyCta(d, style == KitStyle.tiffany ? _skOf(KitStyle.white, u) : sk, u)),
          ]);
        },
      );
}

// ── 4. general «شارك كودك» story (no single subject) ─────────────────────────────────────────────────────────

class KitStoryCode extends StatelessWidget {
  final KitData d;
  final KitStyle style;
  final bool showName;

  /// «أكثر من 8,900 منتج من متاجر مختلفة»: only when the live count is known.
  final int? productCount;
  const KitStoryCode({super.key, required this.d, this.style = KitStyle.tiffany, this.showName = false, this.productCount});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: _kStoryH,
        builder: (context, u) {
          final sk = _skOf(style, u);
          final light = style == KitStyle.tiffany || sk.dark;
          final n = productCount;
          return Stack(children: [
            ..._storyGround(style, sk, u),
            Positioned(
              right: u(70),
              top: u(260),
              width: u(940),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (showName && d.firstName.isNotEmpty) ...[_kitNameChip(d.firstName, u(30), sk), SizedBox(height: u(18))],
                Image.asset(light ? 'assets/images/kit_wordmark_white.png' : 'assets/images/logo_wordmark.png', height: u(70)),
                SizedBox(height: u(24)),
                Text('تسوّق كل ما تحتاجه\nمن تطبيق واحد', style: _t(u(96), FontWeight.w700, sk.ink, h: 1.15)),
                if (n != null && n > 0) ...[
                  SizedBox(height: u(10)),
                  Text('أكثر من ${_thousands(n)} منتج من متاجر مختلفة', style: _t(u(40), FontWeight.w500, sk.mute)),
                ],
              ]),
            ),
            if (d.products.isNotEmpty)
              Positioned(
                left: u(60),
                top: u(showName ? 820 : 760),
                width: u(960),
                child: Wrap(spacing: u(24), runSpacing: u(24), children: [
                  for (final p in d.products.take(6))
                    _KitTile(image: p.image, w: u(304), h: u(250), r: u(26), pad: 0.08, u: u, shadow: _storyTileShadow(sk, u)),
                ]),
              )
            else
              // No products (the advert's offline fallback): the offer fills the middle instead of an empty band.
              Positioned(
                left: 0,
                right: 0,
                top: u(showName ? 820 : 760),
                child: Column(children: [
                  Text('خصم على طلبك الأول', textAlign: TextAlign.center, style: _t(u(64), FontWeight.w700, sk.ink)),
                  Text(pctS(d.discount),
                      textAlign: TextAlign.center,
                      style: _t(u(240), FontWeight.w800, light ? (sk.dark ? _kTiffany : Colors.white) : _kTealDark, h: 1.1)
                          .copyWith(letterSpacing: -u(8))),
                  Text('للعملاء الجدد · *تطبق الشروط', textAlign: TextAlign.center, style: _t(u(40), FontWeight.w500, sk.ink)),
                ]),
              ),
            Positioned(
                left: u(60), top: u(1330), child: _storyCta(d, style == KitStyle.tiffany ? _skOf(KitStyle.white, u) : sk, u)),
          ]);
        },
      );
}

/// 8900 → «8,900» (Latin digits, as on the board).
String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// A number keeps its unit on the same line («90 مل», «10000 مللي أمبير»): non-breaking spaces (studio 17 Dec).
String _glueUnits(String s) => s
    .replaceAll('مللي أمبير', 'مللي أمبير')
    .replaceAll('ملي أمبير', 'ملي أمبير')
    .replaceAllMapped(
        RegExp(r'(\d)\s+(مل|ملل|مللي|ملي|لتر|غ|غم|غرام|جرام|كغ|كجم|كيلو|سم|مم|متر|واط|وات|انش|إنش|بوصة|قطعة|قطع|حبة)(?=$|[\s،,)\-])'),
        (m) => '${m[1]} ${m[2]}');

/// The first word most tiles share («عطر» in a perfume store, «حذاء» in a shoe category): it repeats the collection.
String? _sharedLead(List<KitProduct> ps) {
  if (ps.length < 2) return null;
  final firsts = <String, int>{};
  for (final p in ps) {
    final w = p.name.trim().split(RegExp(r'\s+'));
    if (w.length > 1) firsts[w.first] = (firsts[w.first] ?? 0) + 1;
  }
  final top = firsts.entries.fold<MapEntry<String, int>?>(null, (a, e) => a == null || e.value > a.value ? e : a);
  return top != null && top.value >= 2 ? top.key : null;
}

/// A collection tile's caption: without the shared first word, so the brand or model shows.
String _storyCaption(String name, String? lead) {
  var n = name.trim();
  if (lead != null && n.startsWith('$lead ')) n = n.substring(lead.length).trim();
  return _glueUnits(n);
}

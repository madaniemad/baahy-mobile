part of 'business_screens.dart';

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// Share kit posts (boards kit-3 … kit-7, approved 16 Dec 2026). Sources: baahy-ad src/earn/Kit.tsx.
//
// Every post is drawn on a 1080-wide board: each measure is u(px) of the widget's width, so the PNG made at
// 1080 px is the board. Photos sit on a tile and are fitted inside it, never cropped. Every Baahy post prints her
// code with the store badges; the QR (her link) is the extra way in. Posts never show her reward.
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

const _kInk = Color(0xFF08122B);
const _kMute = Color(0x8C08122B); // rgba(8,18,43,0.55)
const _kTiffany = AppColors.primary; // #1FD7E2
const _kTealDark = Color(0xFF0E98A1);

const _kTiffanyGrad = LinearGradient(
    begin: Alignment(-0.3, -1),
    end: Alignment(0.3, 1),
    colors: [Color(0xFF5BE6EE), Color(0xFF1FD7E2), Color(0xFF12BFCB)],
    stops: [0, 0.45, 1]);

enum KitStyle { white, tiffany, dark, winter }

extension KitStyleName on KitStyle {
  String get label =>
      switch (this) { KitStyle.white => 'أبيض', KitStyle.tiffany => 'تيفاني', KitStyle.dark => 'داكن', KitStyle.winter => 'شتوي' };
}

/// A style's colours (Kit.tsx SK).
class _Sk {
  final Gradient? grad;
  final Color bg, ink, mute, band, bandInk, code;
  final List<BoxShadow> tileShadow;
  final Color? tileBorder;
  final bool dark;
  const _Sk(
      {this.grad,
      required this.bg,
      required this.ink,
      required this.mute,
      required this.band,
      required this.bandInk,
      required this.code,
      this.tileShadow = const [],
      this.tileBorder,
      this.dark = false});
}

_Sk _skOf(KitStyle s, double Function(double) u) => switch (s) {
      KitStyle.white => const _Sk(
          bg: Colors.white,
          ink: _kInk,
          mute: _kMute,
          band: Color(0xFFEFFCFD),
          bandInk: _kInk,
          code: _kTealDark,
          tileBorder: Color(0xFFE8ECEF)),
      KitStyle.tiffany => _Sk(
          grad: _kTiffanyGrad,
          bg: _kTiffany,
          ink: _kInk,
          mute: const Color(0xB308122B),
          band: Colors.white,
          bandInk: _kInk,
          code: _kTealDark,
          tileShadow: [BoxShadow(color: const Color(0x2908122B), blurRadius: u(60), offset: Offset(0, u(24)))]),
      KitStyle.dark => _Sk(
          grad: const LinearGradient(begin: Alignment(-0.17, -1), end: Alignment(0.17, 1), colors: [Color(0xFF22262B), Color(0xFF141619)]),
          bg: const Color(0xFF1B1E22),
          ink: Colors.white,
          mute: const Color(0x9EFFFFFF),
          band: const Color(0x12FFFFFF),
          bandInk: Colors.white,
          code: _kTiffany,
          dark: true,
          tileShadow: [BoxShadow(color: const Color(0x73000000), blurRadius: u(70), offset: Offset(0, u(30)))]),
      KitStyle.winter => _Sk(
          grad: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDDF4F8), Color(0xFFF4FBFD), Colors.white],
              stops: [0, 0.55, 1]),
          bg: const Color(0xFFEEF9FB),
          ink: _kInk,
          mute: _kMute,
          band: Colors.white,
          bandInk: _kInk,
          code: _kTealDark,
          tileShadow: [BoxShadow(color: const Color(0x240E98A1), blurRadius: u(50), offset: Offset(0, u(20)))]),
    };

/// The post's canvas: [h] board pixels tall for a 1080-wide board; children are placed in board pixels.
class _KitBoard extends StatelessWidget {
  final double h;
  final Widget Function(BuildContext context, double Function(double) u) builder;
  const _KitBoard({required this.h, required this.builder});
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1080 / h,
        child: LayoutBuilder(builder: (context, c) {
          final k = c.maxWidth / 1080;
          double u(double px) => px * k;
          // The post is a picture: her phone's text size must not reflow it.
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
            child: Directionality(textDirection: TextDirection.rtl, child: ClipRect(child: builder(context, u))),
          );
        }),
      );
}

/// A product photo fitted inside a tile, never cropped.
class _KitTile extends StatelessWidget {
  final String? image;
  final double w, h, r, pad;
  final Color bg;
  final List<BoxShadow> shadow;
  final Color? border;
  final double Function(double) u;
  const _KitTile(
      {required this.image,
      required this.w,
      required this.h,
      required this.u,
      this.r = 36,
      this.pad = 0.07,
      this.bg = Colors.white,
      this.shadow = const [],
      this.border});
  @override
  Widget build(BuildContext context) {
    final url = Product.resolveImageUrl(image);
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(r),
          boxShadow: shadow,
          border: border == null ? null : Border.all(color: border!, width: u(2))),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: w * pad, vertical: h * pad),
      child: url == null
          ? const SizedBox.shrink()
          : ClipRRect(
              borderRadius: BorderRadius.circular(r * 0.45),
              child:
                  Image(image: CachedNetworkImageProvider(url), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
    );
  }
}

/// «1217 د.ل» with the old price struck beside it (only when there is a live sale price).
Widget _kitPrice(KitProduct p, double s, Color ink, Color mute, {Color? color}) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('${p.price}', style: _t(s, FontWeight.w800, color ?? ink, h: 1.1)),
        Text(' د.ل', style: _t(s * 0.5, FontWeight.w600, color ?? ink)),
        if (p.oldPrice != null && p.oldPrice! > p.price) ...[
          SizedBox(width: s * 0.3),
          Text('${p.oldPrice}',
              style: _t(s * 0.5, FontWeight.w500, mute)
                  .copyWith(decoration: TextDecoration.lineThrough, decorationColor: mute, decorationThickness: 2)),
        ],
      ],
    );

/// «★ من اختيارات نور» (OFF by default; she turns it on).
Widget _kitNameChip(String who, double s, _Sk sk, {Color? bg}) => Container(
      padding: EdgeInsets.fromLTRB(s * 0.7, s * 0.28, s * 0.7, s * 0.24),
      decoration: BoxDecoration(
          color: bg ?? (sk.dark ? const Color(0x1AFFFFFF) : const Color(0xFFEFFCFD)), borderRadius: BorderRadius.circular(9999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_border_rounded, size: s * 0.9, color: sk.dark ? _kTiffany : _kTealDark),
        SizedBox(width: s * 0.3),
        Text('من اختيارات $who', style: _t(s, FontWeight.w500, sk.ink)),
      ]),
    );

Widget _kitQr(String link, double s) => Container(
      width: s,
      height: s,
      padding: EdgeInsets.all(s * 0.07),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(s * 0.1)),
      child: QrImageView(data: link, padding: EdgeInsets.zero, backgroundColor: Colors.white),
    );

Widget _kitBadges(double h) => Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/images/badge_appstore.png', height: h),
        SizedBox(width: h * 0.22),
        Image.asset('assets/images/badge_googleplay.png', height: h),
      ]),
    );

/// The call to action on every Baahy post: her code (always printed), the store badges and the QR (her link).
Widget _kitCta(KitData d, _Sk sk, double Function(double) u, {double w = 960, double h = 186}) => Container(
      width: u(w),
      height: u(h),
      padding: EdgeInsets.symmetric(horizontal: u(28)),
      decoration: BoxDecoration(color: sk.band, borderRadius: BorderRadius.circular(u(30))),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(TextSpan(children: [
                TextSpan(text: 'حمّل تطبيق باهي واستخدم رمز ', style: _t(u(30), FontWeight.w500, sk.bandInk)),
                TextSpan(text: d.code, style: _t(u(33), FontWeight.w800, sk.code).copyWith(letterSpacing: u(1.5))),
              ])),
            ),
            SizedBox(height: u(2)),
            Text.rich(TextSpan(children: [
              TextSpan(text: 'خصم ', style: _t(u(26), FontWeight.w500, sk.dark ? const Color(0xB3FFFFFF) : _kMute)),
              TextSpan(text: pctL(d.discount), style: _t(u(26), FontWeight.w700, sk.dark ? const Color(0xD9FFFFFF) : _kInk)),
              TextSpan(
                  text: ' على أول طلب، حتى ${pct(d.discountCap)} د.ل',
                  style: _t(u(26), FontWeight.w500, sk.dark ? const Color(0xB3FFFFFF) : _kMute)),
            ])),
            SizedBox(height: u(10)),
            _kitBadges(h * 0.24 * u(1)),
          ]),
        ),
        SizedBox(width: u(24)),
        _kitQr(d.link, u(h - 40)),
      ]),
    );

/// Snowflakes of the winter style.
List<Widget> _kitFlakes(double Function(double) u, double hBoard) => [
      for (final f in const [
        [0.08, 0.05, 90.0],
        [0.86, 0.09, 64.0],
        [0.7, 0.02, 40.0],
        [0.2, 0.15, 36.0],
        [0.93, 0.33, 46.0],
        [0.03, 0.42, 56.0]
      ])
        Positioned(
          left: u(1080 * f[0]),
          top: u(hBoard * f[1]),
          child: Icon(Icons.ac_unit_rounded, size: u(f[2]), color: _kTealDark.withValues(alpha: 0.35)),
        ),
    ];

Widget _kitBg(_Sk sk) => Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: sk.bg, gradient: sk.grad)));

// ── 1. one product, 4:5 or 1:1 (kit-3, kit-4) ────────────────────────────────────────────────────────────────

class KitPostOne extends StatelessWidget {
  final KitData d;
  final KitProduct p;
  final KitStyle style;
  final bool square, showName, showPrice;
  const KitPostOne(
      {super.key,
      required this.d,
      required this.p,
      this.style = KitStyle.white,
      this.square = false,
      this.showName = false,
      this.showPrice = true});

  @override
  Widget build(BuildContext context) {
    final hB = square ? 1080.0 : 1350.0;
    return _KitBoard(
      h: hB,
      builder: (context, u) {
        final sk = _skOf(style, u);
        final tileTop = square ? 64.0 : 80.0, tileH = square ? 520.0 : 740.0;
        return Stack(children: [
          _kitBg(sk),
          if (style == KitStyle.winter) ..._kitFlakes(u, hB),
          Positioned(
            left: u(60),
            top: u(tileTop),
            child: _KitTile(image: p.image, w: u(960), h: u(tileH), u: u, shadow: sk.tileShadow, border: sk.tileBorder),
          ),
          if (style == KitStyle.winter)
            Positioned(
              left: u(78),
              top: u(tileTop + 26),
              child: Container(
                padding: EdgeInsets.fromLTRB(u(22), u(8), u(22), u(6)),
                decoration: BoxDecoration(color: _kTealDark, borderRadius: BorderRadius.circular(9999)),
                child: Text('مختارات الشتاء', style: _t(u(26), FontWeight.w700, Colors.white)),
              ),
            ),
          if (showName && d.firstName.isNotEmpty)
            Positioned(right: u(78), top: u(tileTop + 26), child: _kitNameChip(d.firstName, u(32), sk, bg: Colors.white)),
          Positioned(
            right: u(70),
            top: u(tileTop + tileH + (square ? 24 : 36)),
            width: u(940),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(u(square ? 40 : 46), FontWeight.w500, sk.ink, h: 1.3)),
              if (showPrice) ...[
                SizedBox(height: u(square ? 6 : 12)),
                _kitPrice(p, u(square ? 64 : 76), sk.ink, sk.mute),
              ],
            ]),
          ),
          Positioned(left: u(60), top: u(hB - (square ? 196 : 226)), child: _kitCta(d, sk, u, h: square ? 166 : 186)),
        ]);
      },
    );
  }
}

// ── 2. grid of 2 / 4 / 6 in one image (kit-5) ───────────────────────────────────────────────────────────────

class KitPostGrid extends StatelessWidget {
  final KitData d;
  final List<KitProduct> items;
  final String title;
  final KitStyle style;
  final bool showName, showPrice;
  const KitPostGrid(
      {super.key,
      required this.d,
      required this.items,
      required this.title,
      this.style = KitStyle.white,
      this.showName = false,
      this.showPrice = true});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(style, u);
          final n = items.length;
          final cols = n >= 5 ? 3 : (n == 1 ? 1 : 2);
          final rows = (n / cols).ceil();
          const gx = 24.0, gy = 22.0, w = 960.0, areaH = 830.0;
          final cw = (w - gx * (cols - 1)) / cols;
          final capH = !showPrice ? 56.0 : (n >= 5 ? 96.0 : 104.0);
          final ch = (areaH - (rows - 1) * gy) / rows - capH;
          return Stack(children: [
            _kitBg(sk),
            if (style == KitStyle.winter) ..._kitFlakes(u, 1350),
            Positioned(
              right: u(60),
              top: u(66),
              width: u(960),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(title, maxLines: 1, style: _t(u(64), FontWeight.w700, sk.ink)),
                    ),
                  ),
                  if (showName && d.firstName.isNotEmpty) ...[SizedBox(width: u(20)), _kitNameChip(d.firstName, u(30), sk)],
                ]),
                SizedBox(height: u(10)),
                Container(
                    width: u(90),
                    height: u(8),
                    decoration:
                        BoxDecoration(color: style == KitStyle.tiffany ? _kInk : _kTiffany, borderRadius: BorderRadius.circular(u(4)))),
              ]),
            ),
            Positioned(
              left: u(60),
              top: u(200),
              width: u(w),
              child: Wrap(spacing: u(gx), runSpacing: u(gy), children: [
                for (final p in items)
                  SizedBox(
                    width: u(cw),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _KitTile(image: p.image, w: u(cw), h: u(ch), r: u(28), pad: 0.06, u: u, shadow: sk.tileShadow, border: sk.tileBorder),
                      SizedBox(
                        height: u(capH),
                        child: Padding(
                          padding: EdgeInsets.only(top: u(10)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(u(n >= 5 ? 24 : 28), FontWeight.w500, sk.mute)),
                            if (showPrice) _kitPrice(p, u(n >= 5 ? 36 : 42), sk.ink, sk.mute),
                          ]),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            Positioned(left: u(60), top: u(1124), child: _kitCta(d, sk, u)),
          ]);
        },
      );
}

// ── 3. carousel: cover, one slide per product, closing (kit-5) ──────────────────────────────────────────────

class KitCarCover extends StatelessWidget {
  final KitData d;
  final String title;
  final String? subtitle;
  final bool showName;
  const KitCarCover({super.key, required this.d, required this.title, this.subtitle, this.showName = false});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(KitStyle.white, u);
          final ps = d.products.take(4).toList();
          // Board positions (x, y, w, h) for up to four products.
          const pos = [
            [560.0, 430.0, 430.0, 420.0],
            [90.0, 390.0, 430.0, 470.0],
            [640.0, 885.0, 350.0, 300.0],
            [130.0, 895.0, 350.0, 320.0],
          ];
          final shadow = [BoxShadow(color: const Color(0x1F08122B), blurRadius: u(50), offset: Offset(0, u(20)))];
          return Stack(children: [
            const Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFEFFCFD), Colors.white],
                          stops: [0, 0.6]))),
            ),
            for (var i = 0; i < ps.length; i++)
              Positioned(
                left: u(pos[i][0]),
                top: u(pos[i][1]),
                child: _KitTile(image: ps[i].image, w: u(pos[i][2]), h: u(pos[i][3]), r: u(30), u: u, shadow: shadow),
              ),
            Positioned(
              right: u(70),
              top: u(80),
              width: u(940),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (showName && d.firstName.isNotEmpty) ...[_kitNameChip(d.firstName, u(34), sk), SizedBox(height: u(18))],
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(title, maxLines: 1, style: _t(u(110), FontWeight.w700, _kInk, h: 1.2)),
                ),
                if (subtitle != null) Text(subtitle!, maxLines: 2, style: _t(u(40), FontWeight.w400, _kMute, h: 1.3)),
              ]),
            ),
            Positioned(
              left: u(70),
              top: u(1236),
              child: Row(children: [
                Text('اسحب لمشاهدة المنتجات', style: _t(u(34), FontWeight.w500, _kMute)),
                SizedBox(width: u(14)),
                Icon(Icons.arrow_back_rounded, size: u(40), color: _kInk),
              ]),
            ),
          ]);
        },
      );
}

class KitCarSlide extends StatelessWidget {
  final KitProduct p;
  final bool showPrice;
  const KitCarSlide({super.key, required this.p, this.showPrice = true});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(KitStyle.white, u);
          return Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            Positioned(left: u(60), top: u(70), child: _KitTile(image: p.image, w: u(960), h: u(900), u: u, border: sk.tileBorder)),
            Positioned(
              right: u(70),
              top: u(1010),
              width: u(940),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(u(48), FontWeight.w500, _kInk, h: 1.3)),
                if (showPrice) ...[SizedBox(height: u(14)), _kitPrice(p, u(84), _kInk, _kMute)],
              ]),
            ),
          ]);
        },
      );
}

class KitCarClose extends StatelessWidget {
  final KitData d;
  const KitCarClose({super.key, required this.d});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) => Stack(children: [
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: _kTiffanyGrad))),
          Positioned(
            left: 0,
            right: 0,
            top: u(130),
            child: Column(children: [
              Text('اطلبها الآن من تطبيق باهي', textAlign: TextAlign.center, style: _t(u(74), FontWeight.w700, _kInk)),
              SizedBox(height: u(14)),
              Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'خصم ', style: _t(u(44), FontWeight.w500, _kInk)),
                    TextSpan(text: pctL(d.discount), style: _t(u(46), FontWeight.w800, _kInk)),
                    TextSpan(text: ' على أول طلب (حتى ${pct(d.discountCap)} د.ل) برمز', style: _t(u(44), FontWeight.w500, _kInk)),
                  ]),
                  textAlign: TextAlign.center),
            ]),
          ),
          Positioned(
            left: u(190),
            top: u(400),
            child: Container(
              width: u(700),
              height: u(210),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(u(40)),
                  boxShadow: [BoxShadow(color: const Color(0x2E08122B), blurRadius: u(70), offset: Offset(0, u(30)))]),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: u(30)),
                  child: Text(d.code,
                      textDirection: TextDirection.ltr, style: _t(u(124), FontWeight.w800, _kInk).copyWith(letterSpacing: u(8))),
                ),
              ),
            ),
          ),
          Positioned(
              left: 0,
              right: 0,
              top: u(650),
              child: Text('اكتب الرمز عند إتمام طلبك في التطبيق',
                  textAlign: TextAlign.center, style: _t(u(32), FontWeight.w500, const Color(0xB808122B)))),
          Positioned(left: 0, right: 0, top: u(740), child: Center(child: _kitBadges(u(76)))),
          Positioned(
            left: 0,
            right: 0,
            top: u(870),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _kitQr(d.link, u(210)),
              SizedBox(width: u(26)),
              SizedBox(
                  width: u(300),
                  child: Text(d.kind == 'app' || d.kind == 'offer' ? 'أو امسح الرمز لفتح تطبيق باهي' : 'أو امسح الرمز لفتح المنتجات مباشرة',
                      style: _t(u(30), FontWeight.w500, const Color(0xB808122B), h: 1.35))),
            ]),
          ),
          Positioned(
              left: 0, right: 0, top: u(1200), child: Center(child: Image.asset('assets/images/kit_wordmark_white.png', height: u(60)))),
        ]),
      );
}

// ── 4. category / brand / store, the app, the first-order offer (kit-6) ─────────────────────────────────────

class KitPostCollection extends StatelessWidget {
  final KitData d;
  const KitPostCollection({super.key, required this.d});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(KitStyle.white, u);
          final tint =
              switch (d.kind) { 'category' => const Color(0xFFFBF3F1), 'brand' => const Color(0xFFF6F3EC), _ => const Color(0xFFF3F1FA) };
          final ps = d.products;
          final side = [BoxShadow(color: const Color(0x1A08122B), blurRadius: u(50), offset: Offset(0, u(20)))];
          final mid = [BoxShadow(color: const Color(0x2908122B), blurRadius: u(70), offset: Offset(0, u(30)))];
          final latin = RegExp(r'^[\x00-\x7F]+$').hasMatch(d.title);
          return Stack(children: [
            Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint, Colors.white], stops: const [0, 0.7]))),
            ),
            Positioned(
              right: u(70),
              top: u(80),
              width: u(940),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (d.label != null)
                  Row(children: [
                    Container(width: u(14), height: u(14), decoration: const BoxDecoration(color: _kTiffany, shape: BoxShape.circle)),
                    SizedBox(width: u(10)),
                    Text(d.label!, style: _t(u(32), FontWeight.w700, _kTealDark)),
                  ]),
                SizedBox(height: u(6)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(d.title,
                      maxLines: 1,
                      style:
                          _t(u(104), latin ? FontWeight.w800 : FontWeight.w700, _kInk, h: 1.25).copyWith(letterSpacing: latin ? -u(1) : 0)),
                ),
                if (d.subtitle != null) Text(d.subtitle!, maxLines: 2, style: _t(u(40), FontWeight.w400, _kMute, h: 1.3)),
              ]),
            ),
            if (ps.isNotEmpty)
              Positioned(
                left: u(60),
                top: u(430),
                width: u(960),
                height: u(620),
                child: Stack(children: [
                  if (ps.length > 1)
                    Positioned(
                        left: 0, top: u(70), child: _KitTile(image: ps[1].image, w: u(330), h: u(480), r: u(30), u: u, shadow: side)),
                  if (ps.length > 2)
                    Positioned(
                        left: u(630), top: u(70), child: _KitTile(image: ps[2].image, w: u(330), h: u(480), r: u(30), u: u, shadow: side)),
                  Positioned(left: u(270), top: 0, child: _KitTile(image: ps[0].image, w: u(420), h: u(600), r: u(34), u: u, shadow: mid)),
                ]),
              ),
            Positioned(left: u(60), top: u(1124), child: _kitCta(d, sk, u)),
          ]);
        },
      );
}

class KitPostApp extends StatelessWidget {
  final KitData d;
  const KitPostApp({super.key, required this.d});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(KitStyle.white, u);
          final shadow = [BoxShadow(color: const Color(0x1A08122B), blurRadius: u(40), offset: Offset(0, u(16)))];
          return Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            Positioned(
                left: 0,
                top: 0,
                width: u(1080),
                height: u(660),
                child: const DecoratedBox(decoration: BoxDecoration(gradient: _kTiffanyGrad))),
            Positioned(
              right: u(70),
              top: u(86),
              width: u(940),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Image.asset('assets/images/kit_wordmark_white.png', height: u(74)),
                SizedBox(height: u(26)),
                Text('كل ما تحتاجه\nفي تطبيق واحد', style: _t(u(78), FontWeight.w700, _kInk, h: 1.2)),
                if (d.subtitle != null) ...[
                  SizedBox(height: u(14)),
                  Text(d.subtitle!, maxLines: 1, style: _t(u(40), FontWeight.w400, const Color(0xB808122B))),
                ],
              ]),
            ),
            Positioned(
              left: u(60),
              top: u(520),
              width: u(960),
              child: Wrap(spacing: u(24), runSpacing: u(24), children: [
                for (final p in d.products.take(6))
                  _KitTile(image: p.image, w: u(304), h: u(270), r: u(26), pad: 0.08, u: u, shadow: shadow),
              ]),
            ),
            Positioned(left: u(60), top: u(1124), child: _kitCta(d, sk, u)),
          ]);
        },
      );
}

class KitPostOffer extends StatelessWidget {
  final KitData d;
  const KitPostOffer({super.key, required this.d});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final sk = _skOf(KitStyle.white, u);
          final shadow = [BoxShadow(color: const Color(0x2408122B), blurRadius: u(40), offset: Offset(0, u(16)))];
          return Stack(children: [
            const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: _kTiffanyGrad))),
            Positioned(
                left: 0, right: 0, top: u(90), child: Center(child: Image.asset('assets/images/kit_wordmark_white.png', height: u(66)))),
            Positioned(
              left: 0,
              right: 0,
              top: u(210),
              child: Column(children: [
                Text('خصم على طلبك الأول', textAlign: TextAlign.center, style: _t(u(64), FontWeight.w700, _kInk)),
                Text(pctL(d.discount),
                    textAlign: TextAlign.center,
                    style: _t(u(330), FontWeight.w800, Colors.white, h: 1.05).copyWith(
                        letterSpacing: -u(12),
                        shadows: [Shadow(color: const Color(0x2E08122B), blurRadius: u(60), offset: Offset(0, u(24)))])),
                Text('من تطبيق باهي', textAlign: TextAlign.center, style: _t(u(42), FontWeight.w500, _kInk)),
                Text('بحد أقصى ${pct(d.discountCap)} د.ل للعملاء الجدد',
                    textAlign: TextAlign.center, style: _t(u(32), FontWeight.w500, _kInk)),
              ]),
            ),
            Positioned(
              left: u(60),
              top: u(790),
              width: u(960),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final (i, p) in d.products.take(4).indexed) ...[
                  if (i > 0) SizedBox(width: u(20)),
                  _KitTile(image: p.image, w: u(222), h: u(250), r: u(24), u: u, shadow: shadow),
                ],
              ]),
            ),
            Positioned(left: u(60), top: u(1124), child: _kitCta(d, sk, u)),
          ]);
        },
      );
}

// ── 5. reseller, white-label (kit-7): her name, colour and link; no Baahy anywhere ──────────────────────────

/// Her store as her posts show it.
class KitShop {
  final String name, url;
  final Color color;
  final String? logo;
  const KitShop({required this.name, required this.url, required this.color, this.logo});

  /// «noor.shopy.ly»
  String get host => url.replaceFirst(RegExp(r'^https?://'), '').replaceAll(RegExp(r'/+$'), '');

  /// «ن» for «متجر نور»: the first letter of the name after «متجر».
  String get letter {
    final n = name.trim().replaceFirst(RegExp(r'^متجر\s+'), '');
    return n.isEmpty ? '' : String.fromCharCode(n.runes.first);
  }

  Color get tint => Color.alphaBlend(color.withValues(alpha: 0.07), Colors.white);
  Color get dark => Color.lerp(color, Colors.black, 0.25)!;
  Color get light => Color.lerp(color, Colors.white, 0.18)!;
}

Widget _shopMark(KitShop s, double size, {bool onColor = false}) {
  final logo = Product.resolveImageUrl(s.logo);
  return Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: onColor ? Colors.white : s.color, borderRadius: BorderRadius.circular(size * 0.28)),
    child: logo != null
        ? Image(
            image: CachedNetworkImageProvider(logo),
            fit: BoxFit.cover,
            width: size,
            height: size,
            errorBuilder: (_, __, ___) => const SizedBox.shrink())
        : Text(s.letter, style: _t(size * 0.55, FontWeight.w700, onColor ? s.color : Colors.white, h: 1.2)),
  );
}

Widget _shopLogo(KitShop s, double size) => Row(mainAxisSize: MainAxisSize.min, children: [
      _shopMark(s, size),
      SizedBox(width: size * 0.3),
      Text(s.name, style: _t(size * 0.62, FontWeight.w700, _kInk)),
    ]);

Widget _shopCta(KitShop s, double Function(double) u) => Container(
      width: u(960),
      height: u(186),
      padding: EdgeInsets.symmetric(horizontal: u(30)),
      decoration: BoxDecoration(color: s.tint, borderRadius: BorderRadius.circular(u(30))),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('اطلب الآن من ${s.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(u(32), FontWeight.w500, _kInk)),
            SizedBox(height: u(6)),
            Text(s.host, textDirection: TextDirection.ltr, style: _t(u(30), FontWeight.w700, s.color)),
            SizedBox(height: u(6)),
            Text('الدفع عند الاستلام', style: _t(u(24), FontWeight.w400, _kMute)),
          ]),
        ),
        SizedBox(width: u(26)),
        _kitQr(s.url, u(142)),
      ]),
    );

class KitShopOne extends StatelessWidget {
  final KitShop shop;
  final KitProduct p;
  final bool showPrice;
  const KitShopOne({super.key, required this.shop, required this.p, this.showPrice = true});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) => Stack(children: [
          const Positioned.fill(child: ColoredBox(color: Colors.white)),
          Positioned(right: u(70), top: u(56), child: _shopLogo(shop, u(64))),
          Positioned(left: u(60), top: u(150), child: _KitTile(image: p.image, w: u(960), h: u(680), u: u, bg: shop.tint)),
          Positioned(
            right: u(70),
            top: u(864),
            width: u(940),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(u(46), FontWeight.w500, _kInk, h: 1.3)),
              if (showPrice) ...[SizedBox(height: u(12)), _kitPrice(p, u(76), _kInk, _kMute, color: shop.color)],
            ]),
          ),
          Positioned(left: u(60), top: u(1124), child: _shopCta(shop, u)),
        ]),
      );
}

class KitShopGrid extends StatelessWidget {
  final KitShop shop;
  final List<KitProduct> items;
  final String title;
  final bool showPrice;
  const KitShopGrid({super.key, required this.shop, required this.items, required this.title, this.showPrice = true});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) {
          final n = items.length;
          final cols = n >= 5 ? 3 : (n == 1 ? 1 : 2);
          final rows = (n / cols).ceil();
          final cw = (960 - 24.0 * (cols - 1)) / cols;
          final capH = !showPrice ? 56.0 : (n >= 5 ? 96.0 : 104.0);
          final ch = (830 - (rows - 1) * 22.0) / rows - capH;
          return Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
            Positioned(
              right: u(60),
              top: u(60),
              width: u(960),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(title, maxLines: 1, style: _t(u(60), FontWeight.w700, _kInk))),
                  ),
                  SizedBox(width: u(20)),
                  _shopLogo(shop, u(56)),
                ]),
                SizedBox(height: u(10)),
                Container(
                    width: u(90), height: u(8), decoration: BoxDecoration(color: shop.color, borderRadius: BorderRadius.circular(u(4)))),
              ]),
            ),
            Positioned(
              left: u(60),
              top: u(200),
              width: u(960),
              child: Wrap(spacing: u(24), runSpacing: u(22), children: [
                for (final p in items)
                  SizedBox(
                    width: u(cw),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _KitTile(image: p.image, w: u(cw), h: u(ch), r: u(28), pad: 0.06, u: u, bg: shop.tint),
                      SizedBox(
                        height: u(capH),
                        child: Padding(
                          padding: EdgeInsets.only(top: u(10)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(u(n >= 5 ? 24 : 28), FontWeight.w400, _kMute)),
                            if (showPrice) _kitPrice(p, u(n >= 5 ? 36 : 42), _kInk, _kMute, color: shop.color),
                          ]),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            Positioned(left: u(60), top: u(1124), child: _shopCta(shop, u)),
          ]);
        },
      );
}

class KitShopClose extends StatelessWidget {
  final KitShop shop;
  const KitShopClose({super.key, required this.shop});
  @override
  Widget build(BuildContext context) => _KitBoard(
        h: 1350,
        builder: (context, u) => Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: const Alignment(-0.35, -1),
                        end: const Alignment(0.35, 1),
                        colors: [shop.light, shop.color, shop.dark],
                        stops: const [0, 0.6, 1]))),
          ),
          Positioned(left: 0, right: 0, top: u(130), child: Center(child: _shopMark(shop, u(150), onColor: true))),
          Positioned(
            left: u(40),
            right: u(40),
            top: u(320),
            child: Column(children: [
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(shop.name, maxLines: 1, textAlign: TextAlign.center, style: _t(u(80), FontWeight.w700, Colors.white))),
              SizedBox(height: u(8)),
              Text('اطلب الآن، والدفع عند الاستلام',
                  textAlign: TextAlign.center, style: _t(u(40), FontWeight.w400, const Color(0xD9FFFFFF))),
            ]),
          ),
          Positioned(
            left: u(320),
            top: u(560),
            child: Container(
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(40))),
              child: _kitQr(shop.url, u(384)),
            ),
          ),
          Positioned(
              left: 0,
              right: 0,
              top: u(1050),
              child: Text(shop.host,
                  textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: _t(u(52), FontWeight.w700, Colors.white))),
        ]),
      );
}

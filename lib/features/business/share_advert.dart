part of 'business_screens.dart';

// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════
// «بزنس مع باهي»: the general "download Baahy" advert (spec v2, approved by Emad 16 Dec 2026).
// ~/baahy Marketing/business-with-baahy-2026-12/app-advert-2026-12-16/ (spec.md, pieces/*.png); reference
// implementation baahy-ad src/adv/Advert.tsx. Three styles the promoter picks from, each a story (1080×1920) and a
// post (1080×1350): A deal wall · B gift voucher · C the whole store. One family: same header, deal card, payment row
// and code ticket. LIVE: deals, departments, payment methods, the discount and its cap, her code and her link.
// Rules (Emad): no delivery time, no counts (deal prices, % off, the discount and the cap stay), every live payment
// method with its own logo, formal Arabic, «10%» in that order, whole dinars. Product photos are fitted, never cropped.
// ═════════════════════════════════════════════════════════════════════════════════════════════════════════════

const _aNavy = Color(0xFF13234A);
const _aQr = Color(0xFF0B1630);
const _aT = Color(0xFF1FD7E2);
const _aTeal = Color(0xFF0E98A1);
const _aIce = Color(0xFFEFFCFD);
const _aMute = Color(0x9413234A); // navy 58%

enum AdvStyle { a, b, c }

extension AdvStyleName on AdvStyle {
  String get label => switch (this) { AdvStyle.a => 'العروض', AdvStyle.b => 'هدية', AdvStyle.c => 'كل الأقسام' };
}

/// The promoter's last pick, kept on the phone (default A).
class AdvStyleNotifier extends StateNotifier<AdvStyle> {
  static const _key = 'biz_advert_style';
  AdvStyleNotifier() : super(AdvStyle.a) {
    SharedPreferences.getInstance().then((p) {
      final v = p.getString(_key);
      final s = AdvStyle.values.where((x) => x.name == v);
      if (s.isNotEmpty && mounted) state = s.first;
    });
  }
  void set(AdvStyle s) {
    state = s;
    SharedPreferences.getInstance().then((p) => p.setString(_key, s.name));
  }
}

final advStyleProvider = StateNotifierProvider<AdvStyleNotifier, AdvStyle>((ref) => AdvStyleNotifier());

/// Her last pick among the server's advert designs (their id), kept on the phone; null = the first one.
class AdvPickNotifier extends StateNotifier<String?> {
  static const _key = 'biz_advert_pick';
  AdvPickNotifier() : super(null) {
    SharedPreferences.getInstance().then((p) {
      if (mounted) state = p.getString(_key);
    });
  }
  void set(String id) {
    state = id;
    SharedPreferences.getInstance().then((p) => p.setString(_key, id));
  }
}

final advPickProvider = StateNotifierProvider<AdvPickNotifier, String?>((ref) => AdvPickNotifier());

/// The design she picked (else the first).
KitAdvert advPicked(List<KitAdvert> ads, String? id) => ads.firstWhere((a) => a.id == id, orElse: () => ads.first);

/// The server's advert designs as thumbnails with their names (scrolls when there are many).
class AdvServerPicker extends StatelessWidget {
  final List<KitAdvert> ads;
  final String value;
  final bool story;
  final bool dark;
  final ValueChanged<String> onPick;
  const AdvServerPicker({super.key, required this.ads, required this.value, required this.story, required this.onPick, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final w = story ? 58.0 : 72.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: MediaQuery.sizeOf(context).width - 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final a in ads)
            GestureDetector(
              onTap: () => onPick(a.id),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Column(children: [
                  Container(
                    width: w + 6,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: value == a.id ? AppColors.primary : (dark ? const Color(0x33FFFFFF) : context.col.border),
                          width: value == a.id ? 2.2 : 1),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: SizedBox(
                          width: w,
                          child: AspectRatio(
                              aspectRatio: story ? 9 / 16 : 4 / 5, child: Image.file(File(a.file), fit: BoxFit.cover))),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: w + 18,
                    child: Text(a.name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _t(12.5, value == a.id ? FontWeight.w800 : FontWeight.w500,
                            dark ? (value == a.id ? Colors.white : const Color(0xB3FFFFFF)) : context.col.ink1)),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// One payment method's logo: the server's upload, else the bundled copy.
class AdvPay {
  final String id;
  final String? url, asset;
  const AdvPay({required this.id, this.url, this.asset});
  ImageProvider get provider => url != null ? CachedNetworkImageProvider(url!) : AssetImage(asset!) as ImageProvider;
}

const _payAssets = {
  'cash_on_delivery': 'cod.png',
  'cod': 'cod.png',
  'wallet': 'wallet_pay.png',
  'tadawel': 'tadawul.png',
  'tadawul': 'tadawul.png',
  'mobicash': 'mobicash.png',
  'moamlat': 'moamlat_clean.png',
  'paypal': 'paypal.png',
  'lypay': 'lypay.png',
  'sadad': 'sadad.png',
};

/// Every enabled method in the server's order (app-config → payment_methods).
List<AdvPay> advPays(AppConfig c) => [
      for (final m in c.paymentMethods.where((m) => m.enabled))
        if (_payOf(m) case final p?) p,
    ];

AdvPay? _payOf(PaymentMethod m) {
  final url = Product.resolveImageUrl(m.iconUrl);
  // The uploaded moamlat file has a transparency checkerboard baked in (spec v2): use the clean copy until it is
  // re-uploaded (a new upload gets a new file name).
  final bad = url != null && url.endsWith('/payment-logos/moamlat.png');
  if (url != null && !bad) return AdvPay(id: m.id, url: url);
  final a = _payAssets[m.id];
  return a == null ? null : AdvPay(id: m.id, asset: 'assets/images/payment/$a');
}

/// Everything the advert is drawn from.
class AdvData {
  final String code, link;
  final num discount, cap;
  final List<KitDeal> deals;
  final List<KitCat> cats;
  final List<AdvPay> pays;
  const AdvData(
      {required this.code,
      required this.link,
      required this.discount,
      required this.cap,
      this.deals = const [],
      this.cats = const [],
      this.pays = const []});
  factory AdvData.of(KitData d, AppConfig c, {String? code, String? link}) => AdvData(
      code: code ?? d.code,
      link: link ?? d.link,
      discount: d.discount,
      cap: d.discountCap,
      deals: d.deals,
      cats: d.categories,
      pays: advPays(c));

  Iterable<String> get _urls => [
        for (final x in deals) Product.resolveImageUrl(x.image) ?? '',
        for (final x in cats) Product.resolveImageUrl(x.image) ?? '',
      ].where((x) => x.isNotEmpty);
}

/// Loads every picture the advert draws, so a PNG is never captured before its photos arrive.
Future<void> advertPrecache(BuildContext context, AdvData a) => Future.wait([
      for (final u in a._urls) precacheImage(CachedNetworkImageProvider(u), context).catchError((_) {}),
      for (final p in a.pays) precacheImage(p.provider, context).catchError((_) {}),
      for (final s in const [
        'assets/images/badge_appstore.png',
        'assets/images/badge_googleplay.png',
        'assets/images/kit_wordmark_white.png',
        'assets/images/logo_wordmark.png',
      ])
        precacheImage(AssetImage(s), context).catchError((_) {}),
    ]);

/// A CSS `linear-gradient(<deg>, …)` on a [w]×[h] box: same angle and gradient-line length as the browser.
LinearGradient _css(double deg, List<Color> colors, List<double> stops, double w, double h) {
  final r = deg * pi / 180;
  final dx = sin(r), dy = -cos(r);
  final len = (w * sin(r)).abs() + (h * cos(r)).abs();
  final ax = dx * len / w, ay = dy * len / h;
  return LinearGradient(begin: Alignment(-ax, -ay), end: Alignment(ax, ay), colors: colors, stops: stops);
}

// ── The advert ────────────────────────────────────────────────────────────────────────────────────────────────

class BizAdvert extends StatelessWidget {
  final AdvStyle style;
  final bool story;
  final AdvData data;
  const BizAdvert({super.key, required this.style, required this.story, required this.data});

  @override
  Widget build(BuildContext context) => _KitBoard(
        h: story ? 1920 : 1350,
        builder: (context, u) {
          final a = _Adv(u, story, data);
          // A with too few deals for one row shows the whole-store layout (spec: fewer deals than slots).
          final s = style == AdvStyle.a && data.deals.length < 3 ? AdvStyle.c : style;
          return Stack(
              clipBehavior: Clip.hardEdge,
              children: switch (s) {
                AdvStyle.a => a.styleA(),
                AdvStyle.b => a.styleB(),
                AdvStyle.c => a.styleC(),
              });
        },
      );
}

/// The parts, measured in board pixels (1080 wide).
class _Adv {
  final double Function(double) u;
  final bool story;
  final AdvData d;
  _Adv(this.u, this.story, this.d);

  bool get post => !story;

  Widget _pos({double? left, double? right, double? top, double? width, required Widget child}) => Positioned(
      left: left == null ? null : u(left),
      right: right == null ? null : u(right),
      top: top == null ? null : u(top),
      width: width == null ? null : u(width),
      child: child);

  // Arabic copy: Tajawal first (its own spaces and widths, as on the boards), Manrope for any Latin.
  TextStyle _ar(double s, FontWeight w, Color c, {double h = 1.3}) =>
      TextStyle(fontFamily: 'Tajawal', fontFamilyFallback: const ['Manrope'], fontSize: u(s), fontWeight: w, color: c, height: h);
  TextStyle _lat(double s, Color c, {FontWeight w = FontWeight.w800, double h = 1.3, double ls = 0}) =>
      _t(u(s), w, c, h: h).copyWith(letterSpacing: u(ls));

  // ── family parts ──

  Widget header({bool white = true}) => _pos(
        left: 60,
        right: 60,
        top: story ? 150 : 52,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Image.asset(white ? 'assets/images/kit_wordmark_white.png' : 'assets/images/logo_wordmark.png', height: u(story ? 64 : 54)),
          badges(story ? 52 : 46),
        ]),
      );

  Widget badges(double h) => Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/badge_appstore.png', height: u(h)),
          SizedBox(width: u(h * 0.25)),
          Image.asset('assets/images/badge_googleplay.png', height: u(h)),
        ]),
      );

  /// «224 د.ل»: the number in Manrope 800, then the currency.
  Widget lyd(int n, double s) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('$n', textDirection: TextDirection.ltr, style: _lat(s, _aNavy, h: 1.2, ls: -s * 0.02)),
          SizedBox(width: u(s * 0.2)),
          Text('د.ل', style: _ar(s * 0.62, FontWeight.w500, _aNavy, h: 1.2)),
        ],
      );

  /// The struck old price: the number only, a line at half height turned −7°.
  Widget old(int n, double s) {
    const c = Color(0x7313234A);
    return Stack(clipBehavior: Clip.none, children: [
      Text('$n', textDirection: TextDirection.ltr, style: _lat(s, c, w: FontWeight.w500, h: 1.2)),
      Positioned(
        left: -u(3),
        right: -u(3),
        top: 0,
        bottom: 0,
        child: Center(
          child: Transform.rotate(angle: -7 * pi / 180, child: Container(height: u(max(2, s * 0.07)), color: c)),
        ),
      ),
    ]);
  }

  Widget pill(int pct, double s) => Container(
        padding: EdgeInsets.fromLTRB(u(s * 0.55), u(s * 0.3), u(s * 0.55), u(s * 0.2)),
        decoration: BoxDecoration(color: _aNavy, borderRadius: BorderRadius.circular(9999)),
        child: Text('-$pct%', textDirection: TextDirection.ltr, style: _lat(s, _aT, h: 1.2)),
      );

  Widget fit(String? image, double w, double h, {double pad = 0.07, double r = 16}) => SizedBox(
        width: u(w),
        height: u(h),
        child: Center(child: _AdvPhoto(image: image, maxW: u(w * (1 - 2 * pad)), maxH: u(h * (1 - 2 * pad)), r: u(r))),
      );

  List<BoxShadow> get _cardShadow => [
        BoxShadow(color: const Color(0x1A0B1630), blurRadius: u(44), offset: Offset(0, u(18))),
        BoxShadow(color: const Color(0xFFE9EEF2), spreadRadius: u(1.5))
      ];

  Widget dealCard(KitDeal x, double w, double h, double ph, double ps, {bool center = false, List<BoxShadow>? shadow}) => Container(
        width: u(w),
        height: u(h),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(30)), boxShadow: shadow ?? _cardShadow),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(u(30)),
          child: Stack(children: [
            Positioned(left: 0, top: 0, child: fit(x.image, w, ph)),
            Positioned(right: u(12), top: u(12), child: pill(x.pct, ps * 0.56)),
            Positioned(
              right: u(center ? 0 : 20),
              left: u(center ? 0 : 16),
              top: u(ph + 2),
              child: Row(
                mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [lyd(x.price, ps), SizedBox(width: u(ps * 0.25)), old(x.oldPrice, ps * 0.56)],
              ),
            ),
          ]),
        ),
      );

  /// «طرق الدفع في تطبيق باهي» and every live method's logo on a white chip (4–8 fit the 960 row).
  Widget payRow(double h, {Color title = _aNavy, bool hair = true}) => SizedBox(
        width: u(960),
        child: Column(children: [
          Text('طرق الدفع في تطبيق باهي', textAlign: TextAlign.center, style: _ar(h * 0.27, FontWeight.w700, title)),
          SizedBox(height: u(h * 0.14)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, p) in d.pays.indexed) ...[
                if (i > 0) SizedBox(width: u(h * 0.14)),
                Container(
                  height: u(h),
                  constraints: BoxConstraints(minWidth: u(h)),
                  padding: EdgeInsets.symmetric(horizontal: u(h * 0.18)),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(u(h * 0.24)),
                    boxShadow: hair
                        ? [BoxShadow(color: const Color(0xFFE6EDF0), spreadRadius: u(1.5))]
                        : [BoxShadow(color: const Color(0x2906282E), blurRadius: u(24), offset: Offset(0, u(10)))],
                  ),
                  child: _AdvPayLogo(pay: p, h: u(h)),
                ),
              ],
            ]),
          ),
        ]),
      );

  Widget qr(double s) => Container(
        width: u(s),
        height: u(s),
        padding: EdgeInsets.all(u(s * 0.08)),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(u(s * 0.12))),
        // qr_flutter rounds each module to half a point, which at this small on-screen size shrank the code about 15% and
        // widened the white margin (studio, 17 Dec). Drawn large, then scaled down, the code fills the 8% quiet zone exactly.
        child: FittedBox(
          child: SizedBox.square(
            dimension: 1000,
            child: QrImageView(
              data: d.link,
              padding: EdgeInsets.zero,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: _aQr),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: _aQr),
            ),
          ),
        ),
      );

  Widget codeBox(double s, Color c, Color border, {Color bg = Colors.transparent}) => CustomPaint(
        foregroundPainter: _AdvDash(color: border, width: u(3), radius: u(s * 0.28), dash: u(9), gap: u(6)),
        child: Container(
          padding: EdgeInsets.fromLTRB(u(s * 0.38), u(s * 0.1), u(s * 0.38), u(s * 0.04)),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(u(s * 0.28))),
          // Shrinks to fit where the box is bounded: a 12-character code is twice AUDIT's width (22 Dec).
          child: FittedBox(
              fit: BoxFit.scaleDown, child: Text(d.code, textDirection: TextDirection.ltr, style: _lat(s, c, h: 1.3, ls: s * 0.08))),
        ),
      );

  /// «للعملاء الجدد · *تطبق الشروط» (Emad 2026-12-17: no cap on shared material; checkout shows it).
  Widget capLine(double s, Color c) => Text('للعملاء الجدد · *تطبق الشروط', style: _ar(s, FontWeight.w500, c));

  /// The code ticket: the offer, the cap, «حمّل التطبيق واستخدم الكود», her code and the QR (A navy, C tiffany).
  Widget ticket({required bool navy, required double h}) {
    final ink = navy ? Colors.white : _aNavy;
    final sub = navy ? const Color(0xB3FFFFFF) : const Color(0xB813234A);
    return Container(
      width: u(960),
      height: u(h),
      padding: EdgeInsets.symmetric(horizontal: u(h * 0.17)),
      decoration: BoxDecoration(
        color: navy ? _aNavy : null,
        gradient: navy ? null : _css(120, const [_aT, Color(0xFF3FE0E9)], const [0, 1], 960, h),
        borderRadius: BorderRadius.circular(u(34)),
        boxShadow: navy ? null : [BoxShadow(color: const Color(0x420E98A1), blurRadius: u(50), offset: Offset(0, u(22)))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: 'خصم ', style: _ar(h * 0.165, FontWeight.w700, ink)),
              TextSpan(text: pctS(d.discount), style: _lat(h * 0.17, navy ? _aT : _aNavy)),
              TextSpan(text: ' على طلبك الأول', style: _ar(h * 0.165, FontWeight.w700, ink)),
            ])),
            capLine(h * 0.1, sub),
            SizedBox(height: u(h * 0.06)),
            Row(children: [
              Text('حمّل التطبيق\nواستخدم الكود', style: _ar(h * 0.1, FontWeight.w500, sub, h: 1.2)),
              SizedBox(width: u(h * 0.08)),
              Flexible(child: codeBox(h * 0.2, navy ? _aT : _aNavy, navy ? _aT : _aNavy, bg: navy ? Colors.transparent : const Color(0x8CFFFFFF))),
            ]),
          ]),
        ),
        SizedBox(width: u(28)),
        qr(h - 60),
      ]),
    );
  }

  // ── A · Deal wall ──

  List<Widget> styleA() {
    final full = story ? (d.deals.length >= 6 ? 6 : 3) : 3;
    final deals = d.deals.take(full).toList();
    // One row only (fewer than 6 deals on the story): the payment row and ticket close up the gap.
    final lift = story && full == 3 ? 374.0 : 0.0;
    final th = post ? 450.0 : 350.0, ph = post ? 360.0 : 264.0;
    return [
      const Positioned.fill(child: ColoredBox(color: Colors.white)),
      Positioned(
        left: 0,
        top: 0,
        width: u(1080),
        height: u(story ? 790 : 600),
        child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: _css(160, const [Color(0xFF6BEAF1), _aT, Color(0xFF14C3CE)], const [0, 0.48, 1], 1080, story ? 790 : 600))),
      ),
      _pos(
          left: -40,
          top: story ? 90 : 10,
          child: Text('%', textDirection: TextDirection.ltr, style: _lat(story ? 600 : 520, const Color(0x29FFFFFF), h: 1))),
      header(),
      _pos(
        right: 60,
        top: story ? 250 : 128,
        width: 960,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('تخفيضات حقيقية\nفي تطبيق باهي', style: _ar(story ? 88 : 72, FontWeight.w700, _aNavy, h: 1.16)),
          SizedBox(height: u(story ? 12 : 8)),
          Text('منتجات مختارة بأسعار مخفّضة من متاجر متعددة', style: _ar(story ? 40 : 34, FontWeight.w500, const Color(0xC713234A))),
        ]),
      ),
      _pos(
        left: 60,
        top: story ? 580 : 400,
        width: 960,
        child: Wrap(spacing: u(24), runSpacing: u(24), children: [
          for (final x in deals) dealCard(x, 304, th, ph, story ? 44 : 50),
        ]),
      ),
      _pos(left: 60, top: (story ? 1336 : 880) - lift, child: payRow(story ? 104 : 96)),
      _pos(left: 60, top: (story ? 1522 : 1056) - lift, child: ticket(navy: true, h: story ? 210 : 214)),
    ];
  }

  // ── B · Gift voucher ──

  List<Widget> styleB() {
    final ds = d.deals;
    final fw = post ? 188.0 : 198.0, fh = post ? 244.0 : 262.0, fy = post ? 128.0 : 262.0;
    final xs = post ? const [46.0, 246.0, 446.0, 646.0, 846.0] : const [24.0, 233.0, 441.0, 649.0, 858.0];
    const rots = [-7.0, -3.5, 0.0, 3.5, 7.0], ys = [24.0, 7.0, 0.0, 7.0, 24.0];
    // Slot → deal: the first deal in the middle, the next ones outwards. Fewer than 5: the middle 3 (spec).
    final slots = <int, KitDeal>{
      if (ds.length >= 5) ...{
        0: ds[3],
        1: ds[1],
        2: ds[0],
        3: ds[2],
        4: ds[4]
      } else if (ds.length >= 3) ...{
        1: ds[1],
        2: ds[0],
        3: ds[2]
      } else if (ds.length == 2) ...{
        1: ds[1],
        3: ds[0]
      } else if (ds.length == 1) ...{
        2: ds[0]
      },
    };
    final shadow = [BoxShadow(color: const Color(0x4706282E), blurRadius: u(60), offset: Offset(0, u(26)))];
    Widget fan(int i) => Positioned(
          left: u(xs[i]),
          top: u(fy + ys[i]),
          child: Transform.rotate(
              angle: rots[i] * pi / 180, child: dealCard(slots[i]!, fw, fh, fh - 66, post ? 30 : 32, center: true, shadow: shadow)),
        );
    // The board's fixed mix (studio, 17 Dec): نساء، رجال، أطفال، عطور، إلكترونيات، البيت والأجهزة; others only fill a gap.
    const fixed = [1, 25, 46, 61, 90, 119];
    final cats = [
      for (final id in fixed) ...d.cats.where((c) => c.id == id),
      ...d.cats.where((c) => !fixed.contains(c.id)),
    ].take(6).toList();
    final h = 1080.0 * (story ? 1920 / 1080 : 1350 / 1080);
    return [
      Positioned.fill(
        child: DecoratedBox(
            decoration: BoxDecoration(gradient: _css(168, const [_aTeal, Color(0xFF14BFCB), _aT], const [0, 0.52, 1], 1080, h))),
      ),
      _pos(left: -260, top: story ? 980 : 700, child: _ring(760, const Color(0x2EFFFFFF))),
      _pos(right: -300, top: -200, child: _ring(820, const Color(0x24FFFFFF))),
      header(),
      // The middle card on top.
      for (final i in const [0, 4, 1, 3, 2])
        if (slots.containsKey(i)) fan(i),
      _pos(left: 60, top: story ? 590 : 410, child: voucher(post ? 600 : 680, post ? 360 : 420)),
      if (story && cats.isNotEmpty)
        _pos(
          left: 30,
          right: 30,
          top: 1316,
          child: Row(
            mainAxisAlignment: cats.length >= 4 ? MainAxisAlignment.spaceBetween : MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final c in cats) catDot(c, 120, 26)],
          ),
        ),
      _pos(left: 60, top: story ? 1540 : 1060, child: payRow(story ? 104 : 96, title: Colors.white, hair: false)),
    ];
  }

  Widget _ring(double s, Color c) =>
      Container(width: u(s), height: u(s), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: u(2))));

  Widget voucher(double h, double split) => SizedBox(
        width: u(960),
        height: u(h),
        child: CustomPaint(
          painter: _VoucherPainter(radius: u(40), split: u(split), notch: u(34), shadowBlur: u(90), shadowY: u(40)),
          child: Stack(children: [
            _pos(
              left: 0,
              right: 0,
              top: post ? 30 : 40,
              child: Column(children: [
                Text('هدية لك من تطبيق باهي', style: _ar(post ? 34 : 40, FontWeight.w700, _aTeal)),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('خصم', style: _ar(post ? 70 : 80, FontWeight.w700, _aNavy)),
                  SizedBox(width: u(26)),
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (b) => _css(170, const [_aT, _aTeal], const [0, 1], b.width, b.height).createShader(b),
                    child: Text(pctS(d.discount),
                        textDirection: TextDirection.ltr, style: _lat(post ? 180 : 210, Colors.white, h: 1, ls: -7)),
                  ),
                ]),
                Text('على طلبك الأول', style: _ar(post ? 46 : 52, FontWeight.w700, _aNavy)),
                capLine(post ? 28 : 30, _aMute),
              ]),
            ),
            Positioned(
              left: u(50),
              right: u(50),
              top: u(split - 1.5),
              height: u(3),
              child: CustomPaint(painter: _AdvDash(color: const Color(0xFFD3E7EA), width: u(3), dash: u(9), gap: u(7))),
            ),
            Positioned(
              left: u(44),
              right: u(44),
              top: u(split + 24),
              bottom: u(24),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('حمّل تطبيق باهي واستخدم الكود', style: _ar(post ? 28 : 32, FontWeight.w500, _aMute)),
                    SizedBox(height: u(8)),
                    codeBox(post ? 62 : 72, _aNavy, _aTeal, bg: _aIce),
                  ]),
                ),
                SizedBox(width: u(28)),
                qr(post ? 170 : 196),
              ]),
            ),
          ]),
        ),
      );

  Widget catDot(KitCat c, double dd, double s) => SizedBox(
        width: u(dd + 30),
        child: Column(children: [
          Container(
            width: u(dd),
            height: u(dd),
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF2F4F5), boxShadow: [
              BoxShadow(color: const Color(0x4006282E), blurRadius: u(30), offset: Offset(0, u(14))),
              BoxShadow(color: const Color(0xE6FFFFFF), spreadRadius: u(5)),
            ]),
            child: ClipOval(child: _advNet(c.image, BoxFit.cover)),
          ),
          SizedBox(height: u(10)),
          Text(c.name,
              textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.clip, style: _ar(s, FontWeight.w500, Colors.white, h: 1.15)),
        ]),
      );

  // ── C · The whole store ──

  List<Widget> styleC() {
    final cats = d.cats.take(story ? 9 : 8).toList();
    final cw = post ? 225.0 : 304.0, ch = post ? 178.0 : 184.0;
    final ds = d.deals;
    final strip = ds.length >= 6 ? ds.sublist(3, 6) : ds.take(3).toList();
    // Fewer than 3 deals: no strip, and the payment row and ticket close up the gap.
    final hasStrip = strip.length == 3;
    final lift = hasStrip ? 0.0 : (story ? 180.0 : 172.0);
    final h = story ? 1920.0 : 1350.0;
    return [
      Positioned.fill(
          child: DecoratedBox(decoration: BoxDecoration(gradient: _css(180, const [Colors.white, _aIce], const [0, 1], 1080, h)))),
      header(white: false),
      _pos(
        right: 60,
        top: story ? 250 : 126,
        width: 960,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(story ? 'تسوّق كل شيء\nمن تطبيق واحد' : 'تسوّق كل شيء من تطبيق واحد',
              style: _ar(story ? 80 : 64, FontWeight.w700, _aNavy, h: 1.15)),
          SizedBox(height: u(story ? 10 : 4)),
          Text('كل الأقسام من متاجر متعددة في مكان واحد', style: _ar(story ? 36 : 30, FontWeight.w500, _aMute)),
        ]),
      ),
      _pos(
        left: 60,
        top: story ? 548 : 262,
        width: 960,
        child: Wrap(spacing: u(post ? 20 : 24), runSpacing: u(post ? 20 : 24), children: [
          for (final c in cats) catTile(c, cw, ch, post ? 24 : 28),
        ]),
      ),
      if (hasStrip)
        _pos(
          left: 60,
          top: story ? 1172 : 656,
          width: 960,
          child: Row(children: [
            for (final (i, x) in strip.indexed) ...[if (i > 0) SizedBox(width: u(21)), dealChip(x, 306, post ? 144 : 150)],
          ]),
        ),
      _pos(left: 60, top: (story ? 1352 : 828) - lift, child: payRow(story ? 104 : 96)),
      _pos(left: 60, top: (story ? 1530 : 1004) - lift, child: ticket(navy: false, h: story ? 206 : 236)),
    ];
  }

  Widget catTile(KitCat c, double w, double h, double s) => Container(
        width: u(w),
        height: u(h),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: const Color(0xFFF1F3F4), borderRadius: BorderRadius.circular(u(28))),
        child: Stack(children: [
          // Baahy's own department pictures: cropping is fine here (never product photos).
          Positioned.fill(child: _advNet(c.image, BoxFit.cover, align: const Alignment(0, -0.2))),
          Positioned(
            right: u(12),
            bottom: u(12),
            child: Container(
              constraints: BoxConstraints(maxWidth: u(w - 24)),
              padding: EdgeInsets.fromLTRB(u(s * 0.6), u(s * 0.34), u(s * 0.6), u(s * 0.22)),
              decoration: BoxDecoration(
                color: const Color(0xF0FFFFFF),
                borderRadius: BorderRadius.circular(u(16)),
                boxShadow: [BoxShadow(color: const Color(0x1A0B1630), blurRadius: u(18), offset: Offset(0, u(6)))],
              ),
              child: Text(c.name, maxLines: 2, overflow: TextOverflow.clip, style: _ar(s, FontWeight.w700, _aNavy, h: 1.15)),
            ),
          ),
        ]),
      );

  Widget dealChip(KitDeal x, double w, double h) => Container(
        width: u(w),
        height: u(h),
        padding: EdgeInsets.only(right: u(16), left: u(10)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(u(26)),
          boxShadow: [BoxShadow(color: const Color(0xFFE6EDF0), spreadRadius: u(1.5))],
        ),
        child: Row(children: [
          fit(x.image, 120, h - 20, pad: 0.04, r: 12),
          SizedBox(width: u(10)),
          Flexible(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              lyd(x.price, 42),
              SizedBox(height: u(2)),
              old(x.oldPrice, 24),
              SizedBox(height: u(6)),
              pill(x.pct, 20),
            ]),
          ),
        ]),
      );
}

/// A network picture from a storage path or URL (cached, no placeholder: the PNG waits for it).
Widget _advNet(String? image, BoxFit fit, {Alignment align = Alignment.center}) {
  final url = Product.resolveImageUrl(image);
  if (url == null) return const SizedBox.shrink();
  return Image(image: CachedNetworkImageProvider(url), fit: fit, alignment: align, errorBuilder: (_, __, ___) => const SizedBox.shrink());
}

/// Reads a picture's size once it arrives (synchronously when it is already cached, as it is before a capture).
mixin _AdvImageSize<T extends StatefulWidget> on State<T> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  Size? imgSize;
  bool _sync = false;

  ImageProvider? get advProvider;

  void _resolveImage() {
    final p = advProvider;
    if (p == null) return;
    final s = p.resolve(createLocalImageConfiguration(context));
    if (s.key == _stream?.key) return;
    if (_listener != null) _stream?.removeListener(_listener!);
    _listener = ImageStreamListener((info, _) {
      final z = Size(info.image.width.toDouble(), info.image.height.toDouble());
      info.dispose();
      if (_sync) {
        imgSize = z;
      } else if (mounted) {
        setState(() => imgSize = z);
      }
    }, onError: (_, __) {});
    _stream = s;
    _sync = true;
    s.addListener(_listener!);
    _sync = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    super.dispose();
  }
}

/// A product photo fitted inside [maxW]×[maxH] with its own corners rounded: never cropped.
class _AdvPhoto extends StatefulWidget {
  final String? image;
  final double maxW, maxH, r;
  const _AdvPhoto({required this.image, required this.maxW, required this.maxH, required this.r});
  @override
  State<_AdvPhoto> createState() => _AdvPhotoState();
}

class _AdvPhotoState extends State<_AdvPhoto> with _AdvImageSize<_AdvPhoto> {
  @override
  ImageProvider? get advProvider {
    final url = Product.resolveImageUrl(widget.image);
    return url == null ? null : CachedNetworkImageProvider(url);
  }

  @override
  void didUpdateWidget(covariant _AdvPhoto old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _resolveImage();
  }

  @override
  Widget build(BuildContext context) {
    final p = advProvider;
    final z = imgSize;
    if (p == null || z == null || z.isEmpty) return const SizedBox.shrink();
    final k = min(widget.maxW / z.width, widget.maxH / z.height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.r),
      child: Image(
          image: p, width: z.width * k, height: z.height * k, fit: BoxFit.fill, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
  }
}

/// A payment logo: 0.62 of the chip, or 0.5 for wide marks (aspect above 1.8, such as lypay).
class _AdvPayLogo extends StatefulWidget {
  final AdvPay pay;
  final double h;
  const _AdvPayLogo({required this.pay, required this.h});
  @override
  State<_AdvPayLogo> createState() => _AdvPayLogoState();
}

class _AdvPayLogoState extends State<_AdvPayLogo> with _AdvImageSize<_AdvPayLogo> {
  @override
  ImageProvider? get advProvider => widget.pay.provider;

  @override
  void didUpdateWidget(covariant _AdvPayLogo old) {
    super.didUpdateWidget(old);
    if (old.pay.url != widget.pay.url || old.pay.asset != widget.pay.asset) _resolveImage();
  }

  @override
  Widget build(BuildContext context) {
    final z = imgSize;
    if (z == null || z.isEmpty) return SizedBox(width: widget.h * 0.62, height: widget.h * 0.62);
    final ar = z.width / z.height;
    final lh = widget.h * (ar > 1.8 ? 0.5 : 0.62);
    return Image(image: advProvider!, width: lh * ar, height: lh, fit: BoxFit.fill, errorBuilder: (_, __, ___) => const SizedBox.shrink());
  }
}

/// A dashed line (no [radius]) or a dashed rounded rectangle.
class _AdvDash extends CustomPainter {
  final Color color;
  final double width, dash, gap;
  final double? radius;
  _AdvDash({required this.color, required this.width, required this.dash, required this.gap, this.radius});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = radius == null
        ? (Path()
          ..moveTo(0, size.height / 2)
          ..lineTo(size.width, size.height / 2))
        : (Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(width / 2), Radius.circular(radius!))));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, min(d + dash, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AdvDash o) => o.color != color || o.width != width || o.radius != radius;
}

/// B's voucher: a white card with two round notches cut out at the perforation, and its shadow.
class _VoucherPainter extends CustomPainter {
  final double radius, split, notch, shadowBlur, shadowY;
  _VoucherPainter({required this.radius, required this.split, required this.notch, required this.shadowBlur, required this.shadowY});
  Path _shape(Size s) => Path.combine(
        PathOperation.difference,
        Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius))),
        Path()
          ..addOval(Rect.fromCircle(center: Offset(0, split), radius: notch))
          ..addOval(Rect.fromCircle(center: Offset(s.width, split), radius: notch)),
      );
  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);
    canvas.drawPath(
        shape.shift(Offset(0, shadowY)),
        Paint()
          ..color = const Color(0x4D06282E)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, Shadow.convertRadiusToSigma(shadowBlur)));
    canvas.drawPath(shape, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _VoucherPainter o) => o.radius != radius || o.split != split || o.notch != notch;
}

// ── The style picker: three small thumbnails (kit «تطبيق باهي» and the share-code card) ─────────────────────

class AdvStylePicker extends StatelessWidget {
  final AdvStyle value;
  final bool story;
  final AdvData data;
  final ValueChanged<AdvStyle> onPick;
  final bool dark;
  /// The picture baahy.com drew for each style, when it has (24 Dec 2026): the thumbnail then shows exactly what
  /// will be shared. A style missing here is drawn the old way.
  final Map<AdvStyle, String?> pictures;
  const AdvStylePicker(
      {super.key, required this.value, required this.story, required this.data, required this.onPick, this.dark = false, this.pictures = const {}});

  @override
  Widget build(BuildContext context) {
    final w = story ? 58.0 : 72.0;
    return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final s in AdvStyle.values)
        GestureDetector(
          onTap: () => onPick(s),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Column(children: [
              Container(
                width: w + 6,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: value == s ? AppColors.primary : (dark ? const Color(0x33FFFFFF) : context.col.border),
                      width: value == s ? 2.2 : 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: IgnorePointer(
                      child: SizedBox(
                          width: w,
                          child: pictures[s] != null
                              ? AspectRatio(aspectRatio: story ? 9 / 16 : 4 / 5, child: Image.file(File(pictures[s]!), fit: BoxFit.cover))
                              : BizAdvert(style: s, story: story, data: data))),
                ),
              ),
              const SizedBox(height: 6),
              Text(s.label,
                  style: _t(12.5, value == s ? FontWeight.w800 : FontWeight.w500,
                      dark ? (value == s ? Colors.white : const Color(0xB3FFFFFF)) : context.col.ink1)),
            ]),
          ),
        ),
    ]);
  }
}

// ── The share-code sheet's general card (no product): the advert as a story ─────────────────────────────────

class _BizAdvertCardScreen extends ConsumerStatefulWidget {
  final BizCardScreen w;
  const _BizAdvertCardScreen({required this.w});
  @override
  ConsumerState<_BizAdvertCardScreen> createState() => _BizAdvertCardScreenState();
}

class _BizAdvertCardScreenState extends ConsumerState<_BizAdvertCardScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  static const KitWhat _app = (kind: 'app', ref: null);

  /// The advert designs baahy.com drew for her (24 Dec 2026: staff upload them, as many as they like; no app build).
  /// null = the server does not draw them: the built-in three are drawn here as before.
  List<KitAdvert>? _ads;
  bool _adsAsked = false, _adsBusy = false;

  void _askAds() {
    if (_adsAsked) return;
    _adsAsked = true;
    _adsBusy = true;
    () async {
      final dir = await getTemporaryDirectory();
      final ads = await kitServerAdverts(fmt: 'story', style: 'white', dir: dir.path);
      if (!mounted) return;
      setState(() {
        _adsBusy = false;
        _ads = (ads == null || ads.isEmpty) ? null : ads;
      });
    }();
  }

  /// The picture as a file: the advert baahy.com drew (as picked), else the one drawn here at 1080 px.
  Future<File> _file(AdvData a, KitAdvert? picked) async {
    if (picked != null) return File(picked.file);
    await advertPrecache(context, a);
    // Photos that just arrived are laid out on the next frame.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await WidgetsBinding.instance.endOfFrame;
    final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    final dir = await getTemporaryDirectory();
    // A neutral name (it shows when the file is shared).
    final f = File('${dir.path}/advert-${widget.w.code}-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(data!.buffer.asUint8List());
    return f;
  }

  /// Facebook «منشور»: baahy.com's 4:5 advert in the picked design (null = the story is posted).
  Future<String?> _post(KitAdvert? picked) async {
    final dir = await getTemporaryDirectory();
    final posts = await kitServerAdverts(fmt: 'post45', style: 'white', dir: dir.path);
    if (posts == null || posts.isEmpty) return null;
    for (final p in posts) {
      if (picked != null && p.id == picked.id) return p.file;
    }
    return posts.first.file;
  }

  Future<void> _share(AdvData a, KitAdvert? picked, String ch) async {
    if (_adsBusy || _busy) return;
    setState(() => _busy = true);
    try {
      final f = await _file(a, picked);
      if (!mounted) return;
      await _sendPicture(context, ch, f.path, widget.w.caption, post: () => _post(picked));
    } catch (_) {
      if (mounted) _kitToast(context, 'تعذّرت المشاركة، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w;
    final kit = ref.watch(kitDataProvider(_app));
    final style = ref.watch(advStyleProvider);
    final cfg = ref.watch(appConfigProvider);
    final d = kit.valueOrNull;
    // No kit (programme off, network): the previous general card, so sharing still works.
    if (d == null && kit.hasError) {
      return BizCardScreen(
          legacy: true, code: w.code, link: w.link, caption: w.caption, target: w.target, discount: w.discount, discountCap: w.discountCap);
    }
    final a =
        d == null ? null : AdvData.of(d, cfg, code: w.code, link: w.link.isEmpty ? null : w.link).withOffer(w.discount, w.discountCap);
    if (a != null) _askAds();
    final ads = _ads;
    final picked = ads == null ? null : advPicked(ads, ref.watch(advPickProvider));
    return Scaffold(
      backgroundColor: const Color(0xFF1B1F24),
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: Text('صور جاهزة للنشر', style: _t(17, FontWeight.w700, Colors.white))),
      body: SafeArea(
        child: a == null
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : Column(children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: _adsBusy
                          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                          : picked != null
                              ? Image.file(File(picked.file), fit: BoxFit.contain)
                              : RepaintBoundary(key: _key, child: BizAdvert(style: style, story: true, data: a)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_adsBusy)
                  const SizedBox(height: 120)
                else if (ads != null && picked != null)
                  AdvServerPicker(
                      ads: ads, value: picked.id, story: true, dark: true, onPick: (id) => ref.read(advPickProvider.notifier).set(id))
                else
                  AdvStylePicker(value: style, story: true, data: a, dark: true, onPick: (s) => ref.read(advStyleProvider.notifier).set(s)),
                const SizedBox(height: 16),
                _PictureChannels(busy: _busy || _adsBusy, onPick: (ch) => _share(a, picked, ch)),
              ]),
      ),
    );
  }
}

extension on AdvData {
  /// The hub's own discount and cap win over the kit's (the card was opened with them).
  AdvData withOffer(num discount, num? cap) =>
      AdvData(code: code, link: link, discount: discount, cap: cap ?? this.cap, deals: deals, cats: cats, pays: pays);
}

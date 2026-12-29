// Shared pieces of the prepaid-cards screens: the board palette, its line icons, the brand tile (fallback
// rule), the code blocks (shown / hidden / failed) and the small buttons.
part of 'cards_screens.dart';

const _fb = ['Tajawal'];
TextStyle _t(double size, FontWeight w, Color c, {double? h, double? ls}) => TextStyle(
    fontFamily: 'Manrope',
    fontFamilyFallback: _fb,
    fontSize: size,
    fontWeight: w,
    color: c,
    height: h,
    letterSpacing: ls);

/// «10 د.ل» with the number isolated so it never mirrors in Arabic.
String _lyd(BuildContext c, double v) => '\u2066${cardAmount(v)}\u2069 ${c.s.lydUnit}';

/// What a bought card is: its face value («1$») for international cards, else its dinar amount.
String _cardWhat(BuildContext c, CardRow r) => r.label != null ? '\u2066${r.label}\u2069' : _lyd(c, r.value);

/// «بطاقة واحدة» / «بطاقتان» / «3 بطاقات» (the cap is 5, so no larger forms are needed).
String _cardsCount(BuildContext c, int n) {
  if (!c.isAr) return n == 1 ? '1 card' : '$n cards';
  return switch (n) { 1 => 'كرت واحد', 2 => 'كرتان', _ => '$n كروت' };
}

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر'
];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _day(BuildContext c, DateTime d) =>
    c.isAr ? '${d.day} ${_months[d.month - 1]}' : '${d.day} ${_monthsEn[d.month - 1]}';

/// The code in groups of 4: «4829 1736 0542 18».
String _grouped(String code) {
  final s = code.replaceAll(' ', '');
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && i % 4 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// The boards' tokens (boards.py, light + dark). Dark follows the app's dark tokens; buttons #26C0C7.
class _Cp {
  final BuildContext c;
  const _Cp(this.c);
  bool get dark => Theme.of(c).brightness == Brightness.dark;
  Color get bg => dark ? c.col.bg : Colors.white;
  Color get soft => dark ? c.col.surfaceSoft : const Color(0xFFF8F9F9);
  Color get img => dark ? const Color(0xFF1C2726) : const Color(0xFFF4F5F5);
  Color get bd => c.col.border;
  Color get bd2 => c.col.borderStrong;
  Color get i0 => c.col.ink0;
  Color get i1 => c.col.ink1;
  Color get i2 => c.col.ink2;
  Color get i3 => c.col.ink3;
  Color get i4 => c.col.ink4;

  /// Tiffany: the main bottom button and the success tick only.
  Color get t => dark ? AppColors.primaryDim : AppColors.primary;
  Color get tl => dark ? const Color(0x2426C0C7) : AppColors.teal50;

  /// Tiffany text links.
  Color get tt => dark ? const Color(0xFF5FD8DE) : AppColors.teal700;
  Color get off => dark ? c.col.surfaceSoft : const Color(0xFFEEF0F3);
}

// ── Line icons (the boards' SVG paths, 24-unit box) ───────────────────────────

enum _I { back, chev, search, copy, phone, bolt, card, info, eye, alert, check, wallet, cards, close }

const _paths = <_I, List<String>>{
  _I.back: ['M9 6l6 6-6 6'],
  _I.chev: ['M15 6l-6 6 6 6'],
  _I.search: ['M20 20l-4-4'],
  _I.copy: ['M5 15V6a2 2 0 0 1 2-2h8'],
  _I.phone: ['M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z'],
  _I.bolt: ['M13 2L4 14h7l-1 8 9-12h-7z'],
  _I.card: ['M2.5 10h19M6 15h4'],
  _I.info: ['M12 11v6M12 7.5v.5'],
  _I.eye: ['M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z'],
  _I.alert: ['M12 7v6M12 16.5v.5'],
  _I.check: ['M5 12l5 5 9-10'],
  _I.wallet: ['M16 13h2M3 9h15a3 3 0 0 0-3-3H6'],
  _I.cards: ['M7.5 17.5h6'],
  _I.close: ['M6 6l12 12M18 6L6 18'],
};

class _Ic extends StatelessWidget {
  final _I icon;
  final double size, stroke;
  final Color color;

  /// Arrows point the reading way: mirrored in English.
  final bool mirror;
  const _Ic(this.icon, {this.size = 20, required this.color, this.stroke = 2, this.mirror = false});

  @override
  Widget build(BuildContext context) {
    final p = CustomPaint(size: Size.square(size), painter: _IcPainter(icon, color, stroke));
    return mirror && Directionality.of(context) == TextDirection.ltr ? Transform.flip(flipX: true, child: p) : p;
  }
}

class _IcPainter extends CustomPainter {
  final _I icon;
  final Color color;
  final double stroke;
  _IcPainter(this.icon, this.color, this.stroke);

  static Path _rect(double x, double y, double w, double h, double r) =>
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.save();
    canvas.scale(k);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shapes = <Path>[for (final d in _paths[icon] ?? const <String>[]) _svgPath(d)];
    switch (icon) {
      case _I.search:
        shapes.add(Path()..addOval(Rect.fromCircle(center: const Offset(11, 11), radius: 7)));
      case _I.copy:
        shapes.add(_rect(9, 9, 11, 11, 2));
      case _I.card:
        shapes.add(_rect(2.5, 5, 19, 14, 2.5));
      case _I.info || _I.alert:
        shapes.add(Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9)));
      case _I.eye:
        shapes.add(Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3)));
      case _I.wallet:
        shapes.add(_rect(3, 6, 18, 14, 2.5));
      case _I.cards:
        final m = Matrix4.identity()
          ..translateByDouble(12, 12, 0, 1)
          ..rotateZ(12 * 3.14159265 / 180)
          ..translateByDouble(-12, -12, 0, 1);
        shapes.add(_rect(6, 3, 13, 17, 2.5).transform(m.storage));
        shapes.add(_rect(4, 5, 13, 17, 2.5));
      default:
        break;
    }
    for (final s in shapes) {
      canvas.drawPath(s, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IcPainter old) => old.icon != icon || old.color != color || old.stroke != stroke;
}

/// A minimal SVG path reader (M L H V A C S Z, absolute and relative): enough for the boards' icons.
Path _svgPath(String d) {
  final tokens = RegExp(r'[MmLlHhVvAaCcSsZz]|-?(?:\d+\.?\d*|\.\d+)').allMatches(d).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  var cmd = 'M';
  var cx = 0.0, cy = 0.0, sx = 0.0, sy = 0.0;
  double? lcx, lcy; // last cubic control point, for S
  double n() => double.parse(tokens[i++]);
  bool isNum() => i < tokens.length && !RegExp(r'^[A-Za-z]$').hasMatch(tokens[i]);
  while (i < tokens.length) {
    if (!isNum()) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? cx : 0.0, oy = rel ? cy : 0.0;
    switch (cmd.toUpperCase()) {
      case 'M':
        cx = ox + n();
        cy = oy + n();
        path.moveTo(cx, cy);
        sx = cx;
        sy = cy;
        cmd = rel ? 'l' : 'L'; // further pairs are lines
        lcx = null;
      case 'L':
        cx = ox + n();
        cy = oy + n();
        path.lineTo(cx, cy);
        lcx = null;
      case 'H':
        cx = ox + n();
        path.lineTo(cx, cy);
        lcx = null;
      case 'V':
        cy = oy + n();
        path.lineTo(cx, cy);
        lcx = null;
      case 'A':
        final rx = n(), ry = n(), rot = n(), large = n() != 0, sweep = n() != 0;
        cx = ox + n();
        cy = oy + n();
        path.arcToPoint(Offset(cx, cy),
            radius: Radius.elliptical(rx, ry), rotation: rot, largeArc: large, clockwise: sweep);
        lcx = null;
      case 'C':
        final x1 = ox + n(), y1 = oy + n(), x2 = ox + n(), y2 = oy + n();
        cx = ox + n();
        cy = oy + n();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lcx = x2;
        lcy = y2;
      case 'S':
        final x1 = lcx == null ? cx : 2 * cx - lcx;
        final y1 = lcy == null || lcx == null ? cy : 2 * cy - lcy;
        final x2 = ox + n(), y2 = oy + n();
        cx = ox + n();
        cy = oy + n();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lcx = x2;
        lcy = y2;
      case 'Z':
        path.close();
        cx = sx;
        cy = sy;
        lcx = null;
        if (isNum()) cmd = 'M';
      default:
        i++;
    }
  }
  return path;
}

// ── Brand tile (studio's fallback rule) ───────────────────────────────────────

Color? _hexColor(String? h) {
  if (h == null) return null;
  var s = h.replaceFirst('#', '').trim();
  if (s.length == 3) s = s.split('').map((x) => '$x$x').join();
  final v = int.tryParse(s, radix: 16);
  if (v == null || s.length != 6) return null;
  return Color(0xFF000000 | v);
}

/// A brand as a card, ratio 1.58: 1) its card art; 2) else a gradient color → color_alt with the logo centred,
/// or with no logo the name in white top-right; 3) with no colour a light grey tile with the name in ink.
/// [small] = the 48 pt tile on cart / code rows.
class _BrandArt extends StatelessWidget {
  final CardBrand brand;
  final bool small;
  final bool compact; // full 1.58 tile, but in a small slot (order lists): smaller name
  const _BrandArt(this.brand, {this.small = false, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final art = brand.art;
    final name = brand.label(context.isAr);
    final r = BorderRadius.circular(small ? 8 : 12);
    final c1 = _hexColor(art.color);
    final c2 = _hexColor(art.colorAlt) ?? c1;

    Widget fallback() {
      if (c1 != null) {
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [c1, c2!]),
          ),
          child: art.logo != null
              ? Center(
                  child: FractionallySizedBox(
                    widthFactor: 0.62,
                    heightFactor: 0.62,
                    child: CachedNetworkImage(
                      imageUrl: art.logo!,
                      fit: BoxFit.contain,
                      memCacheWidth: small ? 96 : 240,
                      errorWidget: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                )
              : Stack(children: [
                  PositionedDirectional(
                    top: small ? 4 : 8,
                    start: small ? 5 : 9,
                    end: small ? 4 : 8,
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _t(small ? 7.5 : (compact ? 9 : 12), FontWeight.w700, Colors.white, h: 1.2)),
                  ),
                ]),
        );
      }
      return ColoredBox(
        color: p.img,
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 3 : 8),
            child: Text(name,
                maxLines: small ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _t(small ? 8 : (compact ? 9.5 : 13), FontWeight.w700, p.i0, h: 1.2)),
          ),
        ),
      );
    }

    final tile = ClipRRect(
      borderRadius: r,
      child: art.cardArt != null
          ? CachedNetworkImage(
              imageUrl: art.cardArt!,
              fit: BoxFit.cover,
              memCacheWidth: small ? 120 : 360,
              placeholder: (_, __) => fallback(),
              errorWidget: (_, __, ___) => fallback(),
            )
          : fallback(),
    );
    return small ? SizedBox(width: 48, height: 48 / 1.58, child: tile) : AspectRatio(aspectRatio: 1.58, child: tile);
  }
}

// ── Header, buttons, frames ───────────────────────────────────────────────────

/// The boards' top row: a soft round back button, the title and an optional subtitle.
class _Top extends StatelessWidget {
  final String title;
  final String? sub;
  const _Top(this.title, {this.sub});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(children: [
        _RoundBtn(
          icon: _I.back,
          onTap: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(20, FontWeight.w700, p.i0, h: 1.3)),
            if (sub != null)
              Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12.5, FontWeight.w400, p.i3)),
          ]),
        ),
      ]),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final _I icon;
  final VoidCallback onTap;
  const _RoundBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.soft, shape: BoxShape.circle),
        child: _Ic(icon, size: 18, color: p.i0, mirror: icon == _I.back),
      ),
    );
  }
}

/// The boards' buttons: [primary] = solid tiffany (only the main bottom button); otherwise an outline.
class _Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary, small, busy;
  final Widget? icon;
  const _Btn(this.label, {this.onTap, this.primary = false, this.small = false, this.busy = false, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final on = onTap != null && !busy;
    final bg = primary ? (onTap != null ? p.t : p.off) : Colors.transparent;
    final fg = primary ? (onTap != null ? Colors.white : p.i3) : p.i0;
    return GestureDetector(
      onTap: on ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: small ? 38 : 50,
        padding: EdgeInsets.symmetric(horizontal: small ? 10 : 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: primary ? null : Border.all(color: p.bd2),
        ),
        alignment: Alignment.center,
        child: busy
            ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[icon!, const SizedBox(width: 8)],
                Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(small ? 14 : 16, FontWeight.w700, fg)),
                ),
              ]),
      ),
    );
  }
}

/// Outline card, radius 12.
BoxDecoration _cardBox(_Cp p, {Color? border}) =>
    BoxDecoration(color: p.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border ?? p.bd));

/// The grey tag: «فوري», «بطاقة رقمية · تصل فوراً».
class _Tag extends StatelessWidget {
  final String text;
  final bool bolt;
  const _Tag(this.text, {this.bolt = true});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (bolt) ...[_Ic(_I.bolt, size: 12, color: p.i1), const SizedBox(width: 5)],
        Text(text, style: _t(11.5, FontWeight.w700, p.i1)),
      ]),
    );
  }
}

// ── Code actions ──────────────────────────────────────────────────────────────

void _snack(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

String _cardsError(BuildContext c) => c.tr('تعذّر الاتصال، حاول مجدداً', 'Could not connect, please try again');

/// «نسخ»: the code goes to the clipboard; it is fetched without being shown when not already on screen.
Future<void> _copyCode(BuildContext context, CardRow card, {String? known}) async {
  try {
    final code = known ?? (await CardsApi.reveal(card.id)).code;
    await Clipboard.setData(ClipboardData(text: code));
    if (context.mounted) _snack(context, context.s.copied);
  } catch (_) {
    if (context.mounted) _snack(context, _cardsError(context));
  }
}

/// «اشحن الآن»: dials the brand's recharge string (`*xxx*CODE#`). `*` and `#` are percent-encoded so the
/// phone app keeps them on iPhone and Android.
Future<void> _dialCode(BuildContext context, CardRow card, {String? knownDial}) async {
  try {
    final dial = knownDial ?? (await CardsApi.reveal(card.id)).dial;
    if (dial == null || dial.isEmpty) return;
    // iPhone and Android both dial it: the iPhone shows its one-tap Call prompt for a tel: link whose * and # are
    // percent-encoded (Emad's iPhone, 20 Dec 2026; the 17 Dec «copy only on iPhone» came from the simulator, which
    // has no Phone app). Copy is only the fallback when the phone will not open it.
    final enc = dial.replaceAll(' ', '').replaceAll('*', '%2A').replaceAll('#', '%23');
    final ok = await launchUrl(Uri.parse('tel:$enc'), mode: LaunchMode.externalApplication);
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: dial));
      if (context.mounted) {
        _snack(context, context.tr('نسخنا كود الشحن، افتح تطبيق الهاتف والصقه ثم اتصل',
            'Recharge code copied: open the Phone app, paste it and call'));
      }
    }
  } catch (_) {
    if (context.mounted) _snack(context, _cardsError(context));
  }
}

/// Brand + value row at the top of each code block.
class _BrandLine extends StatelessWidget {
  final CardRow card;
  final Widget? trailing;
  const _BrandLine(this.card, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final b = card.brand;
    return Row(children: [
      if (b != null)
        _BrandArt(b, small: true)
      else
        Container(
            width: 48, height: 30, decoration: BoxDecoration(color: p.img, borderRadius: BorderRadius.circular(8))),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${b?.label(context.isAr) ?? ''} · ${_cardWhat(context, card)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w700, p.i0)),
        ]),
      ),
      if (trailing != null) trailing!,
    ]);
  }
}

/// «طريقة الاستخدام ‹»: a text link; the instructions open under the header it sits in.
class _HowToggle extends StatelessWidget {
  final VoidCallback onTap;
  const _HowToggle(this.onTap);
  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8, top: 4, bottom: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(context.tr('طريقة الاستخدام', 'How to use'), style: _t(11.5, FontWeight.w500, p.tt)),
          const SizedBox(width: 2),
          _Ic(_I.chev, size: 12, color: p.tt, mirror: true),
        ]),
      ),
    );
  }
}

Widget _howText(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, style: _t(12.5, FontWeight.w400, _Cp(context).i2, h: 1.55)),
    );

/// v5 compact: the round 36 pt outline buttons beside a code (copy ink; recharge with a tiffany phone).
class _CircleBtn extends StatelessWidget {
  final _I icon;
  final Color color;
  final VoidCallback? onTap;
  final String label;
  const _CircleBtn(this.icon, this.color, this.label, {this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.bd)),
          child: _Ic(icon, size: 16, color: color),
        ),
      ),
    );
  }
}

/// v5 compact: one slim row per code. The code (or «•••• •••• •••• إظهار» while hidden) with the serial
/// under it once known, then copy and recharge. Recharge only for cards that dial, and never on a used card.
class _CodeRow extends StatefulWidget {
  final CardRow card;
  final bool shown; // 7B: the code on show at once; otherwise hidden until «إظهار»
  const _CodeRow(this.card, {this.shown = false, super.key});
  @override
  State<_CodeRow> createState() => _CodeRowState();
}

class _CodeRowState extends State<_CodeRow> {
  CardSecret? _secret;
  bool _loading = false, _error = false;

  @override
  void initState() {
    super.initState();
    if (widget.shown) _reveal();
  }

  Future<void> _reveal() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final s = await CardsApi.reveal(widget.card.id, show: true);
      if (mounted) setState(() => _secret = s);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = true);
      if (!widget.shown) _snack(context, _cardsError(context));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final card = widget.card;
    final s = _secret;
    final Widget code;
    if (s != null) {
      code = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(_grouped(s.code),
            textDirection: TextDirection.ltr, style: _t(18, FontWeight.w800, p.i0, ls: 1.4)),
      );
    } else if (widget.shown) {
      code = SizedBox(
        height: 24,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: _error
              ? GestureDetector(
                  onTap: _reveal, child: Text(_cardsError(context), style: _t(12.5, FontWeight.w400, p.i2)))
              : SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.t)),
        ),
      );
    } else {
      code = GestureDetector(
        onTap: _reveal,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 24,
          child: Row(children: [
            Flexible(
              child: Text('•••• •••• ••••',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  textDirection: TextDirection.ltr,
                  style: _t(15, FontWeight.w800, p.i3, ls: 1.5)),
            ),
            const SizedBox(width: 8),
            if (_loading)
              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.tt))
            else
              _Ic(_I.eye, size: 15, color: p.tt),
            const SizedBox(width: 4),
            Text(context.tr('إظهار', 'Show'), style: _t(12.5, FontWeight.w700, p.tt)),
          ]),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            code,
            if ((s?.serial ?? '').isNotEmpty)
              Text('${context.tr('الرقم التسلسلي', 'Serial')} \u2066${s!.serial}\u2069',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(10.5, FontWeight.w400, p.i3)),
          ]),
        ),
        const SizedBox(width: 8),
        _CircleBtn(_I.copy, p.i0, context.s.copyBtn, onTap: () => _copyCode(context, card, known: s?.code)),
        if (card.canDial && !card.used) ...[
          const SizedBox(width: 8),
          _CircleBtn(_I.phone, p.t, context.tr('اشحن الآن', 'Recharge now'),
              onTap: () => _dialCode(context, card, knownDial: s?.dial)),
        ],
      ]),
    );
  }
}

/// 7B (v5 compact): the cards of one brand + amount in one outline card — header «ليبيانا · 10 د.ل × 3» with
/// «طريقة الاستخدام» once, then one slim row per code.
class _CardGroup extends StatefulWidget {
  final List<CardRow> cards;
  const _CardGroup(this.cards, {super.key});
  @override
  State<_CardGroup> createState() => _CardGroupState();
}

class _CardGroupState extends State<_CardGroup> {
  bool _how = false;
  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final first = widget.cards.first;
    final b = first.brand;
    final n = widget.cards.length;
    final how = first.howToUse ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: _cardBox(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (b != null) _BrandArt(b, small: true),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${b?.label(context.isAr) ?? ''} · ${_cardWhat(context, first)}'),
                if (n > 1) TextSpan(text: '  × \u2066$n\u2069', style: _t(13, FontWeight.w500, p.i3)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(14.5, FontWeight.w700, p.i0),
            ),
          ),
          if (how.isNotEmpty) _HowToggle(() => setState(() => _how = !_how)),
        ]),
        if (_how && how.isNotEmpty) _howText(context, how),
        const SizedBox(height: 4),
        for (final (i, c) in widget.cards.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: p.bd),
          _CodeRow(c, shown: true, key: ValueKey('r${c.id}')),
        ],
      ]),
    );
  }
}

/// The issued cards grouped by brand + amount, in the order they were bought.
List<List<CardRow>> _groupCards(Iterable<CardRow> cards) {
  final groups = <String, List<CardRow>>{};
  for (final c in cards) {
    groups.putIfAbsent('${c.brand?.productId}|${c.label ?? c.value}', () => []).add(c);
  }
  return groups.values.toList();
}

/// 9 / 10 (v5 compact): one card, its code hidden behind «إظهار»; copy and recharge work without showing it.
/// A used card is dimmed with the «مستخدم» tag and copy only; [undo] adds the way back (used tab).
class _HiddenCodeBlock extends StatefulWidget {
  final CardRow card;
  final String? sub;
  final ValueChanged<bool>? onUsed;
  final bool undo;
  const _HiddenCodeBlock(this.card, {this.sub, this.onUsed, this.undo = false, super.key});
  @override
  State<_HiddenCodeBlock> createState() => _HiddenCodeBlockState();
}

class _HiddenCodeBlockState extends State<_HiddenCodeBlock> {
  bool _saving = false, _how = false;

  Future<void> _mark(bool used) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final r = await CardsApi.markUsed(widget.card.id, used);
      if (!mounted) return; // she left the screen: the list reloads when it is opened again
      widget.onUsed?.call(r);
    } catch (_) {
      if (mounted) _snack(context, _cardsError(context));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _link(String q, String a, VoidCallback onTap) {
    final p = _Cp(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 8),
        child: Text.rich(
          TextSpan(children: [TextSpan(text: '$q '), TextSpan(text: a, style: _t(12, FontWeight.w700, p.tt))]),
          style: _t(12, FontWeight.w400, p.i2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    final card = widget.card;
    final b = card.brand;
    final used = card.used;
    final how = card.howToUse ?? '';
    final head = Row(children: [
      if (b != null) _BrandArt(b, small: true),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${b?.label(context.isAr) ?? ''} · ${_cardWhat(context, card)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(14.5, FontWeight.w700, p.i0)),
          if (widget.sub != null) Text(widget.sub!, style: _t(11, FontWeight.w400, p.i3)),
        ]),
      ),
      if (used)
        _Tag(context.tr('مستخدم', 'Used'), bolt: false)
      else if (how.isNotEmpty)
        _HowToggle(() => setState(() => _how = !_how)),
    ]);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      if (_how && !used && how.isNotEmpty) _howText(context, how),
      const SizedBox(height: 4),
      _CodeRow(card, key: ValueKey('h${card.id}${card.used}')),
    ]);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: _cardBox(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (used) Opacity(opacity: 0.6, child: body) else body,
        if (widget.onUsed != null && !used)
          _link(context.tr('تم الاستخدام؟', 'Used it?'), context.tr('ضعه في المستخدمة', 'Move it to used'),
              () => _mark(true))
        else if (used && widget.undo)
          _link(context.tr('لم يُستخدم بعد؟', 'Not used yet?'),
              context.tr('أعِده إلى غير المستخدمة', 'Move it back to unused'), () => _mark(false)),
      ]),
    );
  }
}

/// 8: the card that could not be issued, in its own block; the money is back in the wallet.
class _FailedBlock extends StatelessWidget {
  final CardRow card;
  const _FailedBlock(this.card);
  @override
  Widget build(BuildContext context) {
    final p = _Cp(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardBox(p, border: AppColors.danger.withValues(alpha: 0.35)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _BrandLine(card),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration:
              BoxDecoration(color: AppColors.danger.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const _Ic(_I.alert, size: 20, color: AppColors.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                    context.tr('تعذّر إصدار الكرت – أُعيد المبلغ إلى محفظتك',
                        'The card could not be issued – the amount is back in your wallet'),
                    style: _t(13.5, FontWeight.w700, p.i0, h: 1.4)),
                const SizedBox(height: 3),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: context.tr('أُعيد ', '')),
                    TextSpan(text: _lyd(context, card.value), style: _t(13, FontWeight.w700, p.i0)),
                    TextSpan(text: context.tr(' إلى محفظة باهي الآن.', ' was returned to your Baahy wallet.')),
                  ]),
                  style: _t(13, FontWeight.w400, p.i2, h: 1.4),
                ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Expanded(
              child: _Btn(context.tr('عرض المحفظة', 'View wallet'),
                  small: true, icon: _Ic(_I.wallet, size: 16, color: p.i0), onTap: () => safePush(context, '/wallet')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Btn(context.tr('شراء كرت آخر', 'Buy another card'),
                  small: true, onTap: () => safePush(context, '/cards')),
            ),
          ]),
        ),
      ]),
    );
  }
}

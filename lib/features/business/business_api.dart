import 'dart:async';
// «بزنس مع باهي» / Business with baahy (Track A, boards approved 15 Dec 2026): the promoter programme.
//
// Everything here reads the server's /business/* answers. While the programme is off for this account
// (admin Settings: business_enabled, or business_test_user_ids for staff testers) the hub answers
// {enabled:false} and every entry point stays hidden, so this code ships dark.
import '../../core/providers/zone_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/providers/auth_provider.dart';

Dio get _dio => ApiClient.instance.dio;

/// Debug-only preview of the screens with made-up numbers (`flutter run --dart-define=BIZ_DEMO=intro|member`),
/// so the boards can be checked without a signed-in tester account. Nothing is sent to the server for it; release
/// builds ignore the flag.
const String _bizDemoFlag = String.fromEnvironment('BIZ_DEMO');
const String kBizDemo = kDebugMode ? _bizDemoFlag : '';
bool get bizDemoOn => kBizDemo.isNotEmpty;

/// Preview modes: `member` (the hub), `ready` (S11, first reward available), `levelup` (S12, a level reached).
bool get _bizDemoMember => const ['member', 'ready', 'levelup', 'terms'].contains(kBizDemo);

/// Preview `terms`: a member staff added, not yet accepting the terms; «أوافق على الشروط» opens the hub.
bool _bizDemoTermsDone = false;

/// Preview only: «أوافق، أنشئ كودي» turns the intro preview into a member, so the whole flow can be walked.
bool _bizDemoJoined = false;

BizHub _demoHub() => BizHub.fromJson({
      'enabled': true,
      'card_images': const [
        'https://api.baahy.com/storage/categories/36649a35eb9bdcf9.webp',
        'https://api.baahy.com/storage/products/V344IH1684/1.webp',
        'https://api.baahy.com/storage/categories/6f674401e5504ec2.webp',
      ],
      'programme': {
        'levels': [
          {'level': 1, 'name': 'مسوّق', 'from': 1, 'to': 49, 'rate': 10, 'repeat_rate': null},
          {'level': 2, 'name': 'مؤثر', 'from': 50, 'to': 99, 'rate': 15, 'repeat_rate': null},
          {'level': 3, 'name': 'شريك', 'from': 100, 'to': null, 'rate': 15, 'repeat_rate': 5},
        ],
        'customer_discount': 10,
        'customer_discount_cap': 39,
        'wallet_bonus': 20,
        'bank_min': 50,
      },
      'suggested_code': 'NOOR25',
      if (_bizDemoMember || _bizDemoJoined) ...{
        'member': {
          'code': 'NOOR25',
          'status': 'active',
          if (kBizDemo == 'terms' && !_bizDemoTermsDone) 'terms_accepted': false,
          'share_url': 'https://baahy.com/r/NOOR25',
          'can_change_code': true,
          'show_name': true,
          'has_bank': false,
          'balance': 112,
          'pending': 136,
          'paid_out': 0
        },
        'month': kBizDemo == 'levelup'
            ? {
                'count': 50,
                'pending': 4,
                'level': 2,
                'level_name': 'مؤثر',
                'rate': 15,
                'next_level_at': 100,
                'left': 50,
                'next_level_name': 'شريك',
                'next_rate': 15,
                'rerate_added': 412
              }
            : {
                'count': 3,
                'pending': 2,
                'level': 1,
                'level_name': 'مسوّق',
                'rate': 10,
                'next_level_at': 50,
                'left': 47,
                'next_level_name': 'مؤثر',
                'next_rate': 15
              },
        'first_payout': true,
        'customers': [
          {
            'name': 'أحمد ب.',
            'status': 'registered',
            'chip': 'مسجّل',
            'note': 'سجّل ولم يطلب بعد',
            'amount': 0,
            'potential': 'حتى 10%',
            'can_remind': true,
            'link_id': 1
          },
          {'name': 'مريم ك.', 'status': 'delivered', 'chip': 'تم التوصيل', 'note': '10% من 681 د.ل', 'amount': 68},
          {'name': 'هند ع.', 'status': 'delivered', 'chip': 'تم التوصيل', 'note': '10% من 441 د.ل', 'amount': 44},
          {'name': 'سارة م.', 'status': 'confirmed', 'chip': 'مؤكد', 'note': '6% من 400 د.ل', 'amount': 24},
        ],
      },
    });

int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
num _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

/// Whole numbers print without a decimal point (10, not 10.0).
String pct(num v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

class BizLevel {
  final int level;
  final String name;
  final int from;
  final int? to;
  final num rate;
  final num? repeatRate;
  const BizLevel(this.level, this.name, this.from, this.to, this.rate, this.repeatRate);
  factory BizLevel.fromJson(Map j) => BizLevel(_int(j['level']), '${j['name'] ?? ''}', _int(j['from']),
      j['to'] == null ? null : _int(j['to']), _num(j['rate']), j['repeat_rate'] == null ? null : _num(j['repeat_rate']));
}

class BizProgramme {
  final List<BizLevel> levels;
  final num discount, discountCap, walletBonus, bankMin;

  /// Most a member earns on one new customer's first order, and how long شريك earns on that customer's later orders.
  final num firstCap;
  final int repeatDays;
  final String headline, footnote, termsUrl;

  /// Live products in the app, rounded down to the hundred («أكثر من 4,000 منتج» on the share story).
  final int productsLive;
  const BizProgramme(
      {required this.levels,
      required this.discount,
      required this.discountCap,
      required this.walletBonus,
      required this.bankMin,
      this.firstCap = 100,
      this.repeatDays = 90,
      this.productsLive = 0,
      required this.headline,
      required this.footnote,
      required this.termsUrl});
  factory BizProgramme.fromJson(Map j) => BizProgramme(
        levels: ((j['levels'] as List?) ?? const []).map((e) => BizLevel.fromJson(e as Map)).toList(),
        discount: _num(j['customer_discount'] ?? 10),
        discountCap: _num(j['customer_discount_cap'] ?? 39),
        walletBonus: _num(j['wallet_bonus'] ?? 20),
        bankMin: _num(j['bank_min'] ?? 50),
        firstCap: _num(j['first_cap'] ?? 100),
        repeatDays: _int(j['repeat_days'] ?? 90),
        productsLive: _int(j['products_live'] ?? 0),
        headline: '${j['headline'] ?? 'اربح حتى 15%* من كل عميل جديد يطلب باستخدام كودك'}',
        footnote: '${j['footnote'] ?? '*تختلف المكافأة حسب المنتج، وفق شروط البرنامج'}',
        termsUrl: '${j['terms_url'] ?? 'https://baahy.com/business/terms'}',
      );

  /// The highest «حتى X%» on offer (the headline number).
  num get topRate => levels.isEmpty ? 15 : levels.map((l) => l.rate).reduce((a, b) => a > b ? a : b);

  /// What an order of [price] earns at [rate]: on what she pays after her discount (with its cap), rounded down,
  /// at most [firstCap].
  int example(num price, num rate) {
    final off = (price * discount / 100) > discountCap ? discountCap : price * discount / 100;
    final x = ((price - off) * rate / 100).floor();
    return x > firstCap ? firstCap.toInt() : x;
  }

  /// «خصم 10% على طلبك الأول» with its cap, so a big order is not promised more than it gets.
  String get offerAr => 'خصم ${pct(discount)}%* على طلبك الأول (*تطبق الشروط)';
}

class BizCustomer {
  final String name, status, chip;
  final String? note, potential, repeatNote;
  final int amount;
  final bool canRemind;
  final int? linkId;
  const BizCustomer(
      {required this.name,
      required this.status,
      required this.chip,
      this.note,
      this.potential,
      this.repeatNote,
      required this.amount,
      this.canRemind = false,
      this.linkId});
  factory BizCustomer.fromJson(Map j) {
    final status = '${j['status'] ?? ''}';
    final chip = '${j['chip'] ?? ''}';
    // `returned` (22 Dec): the first order came back after its reward was counted, so it earns nothing now. Never
    // a «حتى X%» line or an amount for it, even if an older row carried one.
    final returned = status == 'returned';
    return BizCustomer(
        name: '${j['name'] ?? ''}',
        status: status,
        chip: chip.isNotEmpty ? chip : (returned ? 'مُرجَع' : chip),
        note: j['note'] as String?,
        potential: returned ? null : j['potential'] as String?,
        repeatNote: returned ? null : j['repeat_note'] as String?,
        amount: returned ? 0 : _int(j['amount']),
        canRemind: !returned && j['can_remind'] == true,
        linkId: j['link_id'] == null ? null : _int(j['link_id']),
      );
  }

  /// How far along this customer is (registered → confirmed), for the 5-step bar on each row.
  int get step => switch (status) {
        'registered' => 1,
        'ordered' => 2,
        'on_the_way' => 3,
        'delivered' => 4,
        'confirmed' => 5,
        _ => 0,
      };
}

class BizMember {
  /// The member row's id when the server sends it (null on servers that do not).
  final int? id;
  final String code, status, shareUrl;
  final bool canChangeCode, showName, hasBank;
  final String? bankHolder, ibanLast4;

  /// Her saved bank's name, to fill the bank form (22 Dec).
  final String? bankName;

  /// Why staff paused her code, when the server says (shown on the hub and the account card).
  final String? pausedReason;
  final int balance, pending, paidOut;

  /// false only when staff added her («Add member»): she accepts the terms once before using the hub (CMO 25 Dec).
  final bool termsAccepted;
  const BizMember(
      {this.id,
      required this.code,
      required this.status,
      required this.shareUrl,
      required this.canChangeCode,
      required this.showName,
      required this.hasBank,
      this.bankHolder,
      this.ibanLast4,
      this.bankName,
      this.pausedReason,
      required this.balance,
      required this.pending,
      required this.paidOut,
      this.termsAccepted = true});
  factory BizMember.fromJson(Map j) => BizMember(
        id: j['id'] == null ? null : _int(j['id']),
        code: '${j['code'] ?? ''}',
        status: '${j['status'] ?? 'active'}',
        shareUrl: '${j['share_url'] ?? ''}',
        canChangeCode: j['can_change_code'] == true,
        showName: j['show_name'] == true,
        hasBank: j['has_bank'] == true,
        bankHolder: j['bank_holder'] as String?,
        ibanLast4: j['iban_last4'] as String?,
        bankName: j['bank_name'] is String && (j['bank_name'] as String).trim().isNotEmpty ? (j['bank_name'] as String).trim() : null,
        pausedReason: (j['paused_reason'] is String && (j['paused_reason'] as String).trim().isNotEmpty)
            ? (j['paused_reason'] as String).trim()
            : null,
        balance: _int(j['balance']),
        pending: _int(j['pending']),
        paidOut: _int(j['paid_out']),
        // Older servers do not send it: accepted.
        termsAccepted: j['terms_accepted'] != false,
      );
  bool get active => status == 'active';
}

class BizMonth {
  final int count, pending, level, left;
  final String levelName;
  final num rate;
  final int? nextAt;
  final String? nextName;
  final num? nextRate;

  /// What reaching this month's level added to the pending balance (S12 «+N د.ل»).
  final int rerateAdded;
  const BizMonth(
      {required this.count,
      required this.pending,
      required this.level,
      required this.left,
      required this.levelName,
      required this.rate,
      this.nextAt,
      this.nextName,
      this.nextRate,
      this.rerateAdded = 0});
  factory BizMonth.fromJson(Map j) => BizMonth(
        count: _int(j['count']),
        pending: _int(j['pending']),
        level: _int(j['level']),
        left: _int(j['left']),
        levelName: '${j['level_name'] ?? ''}',
        rate: _num(j['rate']),
        nextAt: j['next_level_at'] == null ? null : _int(j['next_level_at']),
        nextName: j['next_level_name'] as String?,
        nextRate: j['next_rate'] == null ? null : _num(j['next_rate']),
        rerateAdded: _int(j['rerate_added']),
      );
}

class BizHub {
  final bool enabled;
  final BizProgramme? programme;
  final BizMember? member;
  final String? suggestedCode;
  final BizMonth? month;
  final bool firstPayout;
  final List<BizCustomer> customers;

  /// All her customers when the server pages the list (`customers_total`); null on servers that send them all.
  final int? customersTotal;

  /// More customers than [customers] holds, to be fetched page by page («عرض الكل»).
  final bool customersHasMore;

  /// Three share-list product photos for the account card (board A, 17 Dec).
  final List<String> cardImages;
  const BizHub(
      {required this.enabled,
      this.programme,
      this.member,
      this.suggestedCode,
      this.month,
      this.firstPayout = false,
      this.customers = const [],
      this.customersTotal,
      this.customersHasMore = false,
      this.cardImages = const []});
  static const off = BizHub(enabled: false);
  factory BizHub.fromJson(Map j) => j['enabled'] != true
      ? off
      : BizHub(
          enabled: true,
          programme: j['programme'] is Map ? BizProgramme.fromJson(j['programme'] as Map) : null,
          member: j['member'] is Map ? BizMember.fromJson(j['member'] as Map) : null,
          suggestedCode: j['suggested_code'] as String?,
          month: j['month'] is Map ? BizMonth.fromJson(j['month'] as Map) : null,
          firstPayout: j['first_payout'] == true,
          customers: ((j['customers'] as List?) ?? const []).map((e) => BizCustomer.fromJson(e as Map)).toList(),
          customersTotal: j['customers_total'] == null ? null : _int(j['customers_total']),
          customersHasMore: j['customers_has_more'] == true ||
              j['has_more'] == true ||
              (j['customers_total'] != null && _int(j['customers_total']) > ((j['customers'] as List?)?.length ?? 0)),
          cardImages: [for (final u in (j['card_images'] as List? ?? const [])) if (u is String && u.isNotEmpty) u],
        );
  bool get isMember => member != null;
}

/// The hub (S3 / S9). Off or signed out → [BizHub.off], so callers only check `enabled`.
///
/// Refreshed on every hub open, on the Account tab and when the app comes back to the front (audit 22 Dec: it was
/// read once per session). A failed request is not «the programme is off»: the last good hub stays, and with none
/// yet the provider is in error, so the hub screen offers «إعادة المحاولة» instead of «غير متاح».
final bizHubProvider = FutureProvider<BizHub>((ref) async {
  if (bizDemoOn) return _demoHub();
  final signedIn = ref.watch(authProvider.select((a) => a.isLoggedIn));
  if (!signedIn) {
    _lastHub = null; // never carried into the next account
    return BizHub.off;
  }
  // Back in front (from WhatsApp, after a delivery notice…): read it again. The listener lives as long as this answer.
  final life = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(life.dispose);
  try {
    final res = await _dio.get('/business');
    if (res.data is! Map) throw const BizUnexpectedAnswer();
    final hub = _lastHub = BizHub.fromJson(res.data as Map);
    // A promoter browses every seller to share from, wherever she is (catalogue radius, 2026-12-27).
    // Only while her membership is active, as the server decides: a paused member stays in her area
    // (syncFromServer() closes it), so this must not open it again on every hub read.
    if (hub.member?.active == true) unawaited(ref.read(zoneProvider.notifier).setOpenToAll());
    return hub;
  } on DioException catch (e) {
    // Only the server saying no turns the programme off; a blip or a 429 keeps the last hub (audit 2026-12-16).
    final code = e.response?.statusCode;
    if (code == 401 || code == 403 || code == 404) return _lastHub = BizHub.off;
    final last = _lastHub;
    if (last != null) return last;
    rethrow;
  } catch (_) {
    final last = _lastHub;
    if (last != null) return last;
    rethrow;
  }
});
BizHub? _lastHub;

/// The new customer's discount, % (programme setting, 10 until the hub has loaded). Never hardcode «10%» in copy.
num get bizDiscountPct => _lastHub?.programme?.discount ?? 10;

/// The first-order discount's cap from the hub, until the kit's own answer carries it.
num? get bizHubCap => _lastHub?.programme?.discountCap;
int? get bizHubProducts => _lastHub?.programme?.productsLive;

/// A member's reward on one product (S7), for the size/colour she picked when it has its own price: 0 = show nothing
/// (not a member, programme off, or no margin).
final bizProductRewardProvider =
    FutureProvider.autoDispose.family<({int reward, bool varies, String? label, String? url}), ({int id, int? variationId})>((ref, key) async {
  final id = key.id;
  final hub = await ref.watch(bizHubProvider.future);
  if (!hub.enabled || !(hub.member?.active ?? false)) return (reward: 0, varies: false, label: null, url: null);
  if (bizDemoOn) return (reward: 36, varies: false, label: null, url: 'https://baahy.com/r/NOOR25?p=$id');
  try {
    final res =
        await _dio.get('/business/products/$id/reward', queryParameters: {if (key.variationId != null) 'variation_id': key.variationId});
    final d = res.data as Map;
    // varies: sizes at different prices and none picked yet → «حتى» the highest (Emad 2026-12-16).
    return (reward: _int(d['reward']), varies: d['varies'] == true, label: d['label'] as String?, url: d['share_url'] as String?);
  } catch (_) {
    return (reward: 0, varies: false, label: null, url: null);
  }
});

class BizPick {
  final int id, price, reward;
  final bool rewardVaries; // sizes at different prices: the reward is «حتى» this
  final int? oldPrice;
  final String name, shareUrl;
  final String? image;
  const BizPick(
      {required this.id, required this.price, required this.reward, this.rewardVaries = false, this.oldPrice, required this.name, required this.shareUrl, this.image});
  factory BizPick.fromJson(Map j) => BizPick(
      id: _int(j['id']),
      price: _int(j['price']),
      reward: _int(j['reward']),
      rewardVaries: j['reward_varies'] == true,
      oldPrice: j['old_price'] == null ? null : _int(j['old_price']),
      name: '${j['name'] ?? ''}',
      shareUrl: '${j['share_url'] ?? ''}',
      image: j['image'] as String?);
}

/// «منتجات مقترحة للمشاركة اليوم» (S6).
final bizPicksProvider = FutureProvider.autoDispose<List<BizPick>>((ref) async {
  if (bizDemoOn) {
    // Real products (public list) with made-up rewards, so the row shows real photos.
    try {
      final res = await _dio.get('/products', queryParameters: {'per_page': 6, 'sort': 'popular'});
      final list = ((res.data as Map)['data'] is Map ? (res.data['data']['data'] as List) : (res.data['data'] as List));
      return list.take(6).map((e) {
        final m = e as Map;
        final price = _num(m['sale_price'] ?? m['price']).toInt();
        final imgs = m['images'] is List ? m['images'] as List : const [];
        return BizPick(
            id: _int(m['id']),
            price: price,
            reward: (price * 0.09).floor(),
            name: '${m['name_ar'] ?? m['name'] ?? ''}',
            shareUrl: 'https://baahy.com/r/NOOR25?p=${m['id']}',
            image: imgs.isNotEmpty ? '${imgs.first}' : m['image'] as String?);
      }).toList();
    } catch (_) {
      return const [];
    }
  }
  try {
    final res = await _dio.get('/business/picks');
    return (((res.data as Map)['items'] as List?) ?? const []).map((e) => BizPick.fromJson(e as Map)).toList();
  } catch (_) {
    return const [];
  }
});

/// The server answered, but not with what the call needs (the programme turned off for her meanwhile, or a reply
/// without its data). Shown as an error, never as «كودك جاهز null» (audit 22 Dec).
class BizUnexpectedAnswer implements Exception {
  /// true = the server said the programme is off for this account.
  final bool off;
  const BizUnexpectedAnswer({this.off = false});
}

final _arabic = RegExp(r'[\u0600-\u06FF]');

/// The server's Arabic reason from a 422, or a generic line. Text with no Arabic letters (Laravel's own English
/// validation messages such as «The code field is required.») is never shown: the generic line replaces it.
String bizError(Object e, bool isAr) {
  if (e is BizUnexpectedAnswer && e.off) {
    return isAr ? 'بزنس مع باهي غير متاح حالياً' : 'Business with Baahy is not available right now';
  }
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map) {
      final m = data['message'];
      if (m is String && _arabic.hasMatch(m)) return m;
      // A validation answer: the first field message, when it is Arabic.
      final errs = data['errors'];
      if (errs is Map) {
        for (final v in errs.values) {
          final first = v is List && v.isNotEmpty ? v.first : v;
          if (first is String && _arabic.hasMatch(first)) return first;
        }
      }
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return isAr ? 'تعذّر الاتصال، حاول مرة أخرى' : 'Could not connect, try again';
    }
  }
  return isAr ? 'حدث خطأ، حاول مرة أخرى' : 'Something went wrong, try again';
}

/// The answer as a map that says the call worked: `success` not false and `enabled` not false.
Map _okAnswer(dynamic data) {
  if (data is! Map) throw const BizUnexpectedAnswer();
  if (data['enabled'] == false) throw const BizUnexpectedAnswer(off: true);
  if (data['success'] == false) throw const BizUnexpectedAnswer();
  return data;
}

/// The code a join / change answer carries, or an error (never the text «null»).
String _codeFrom(dynamic data) {
  final c = _okAnswer(data)['code'];
  if (c is! String || c.trim().isEmpty) throw const BizUnexpectedAnswer();
  return c.trim();
}

class BizApi {
  static Future<({bool ok, String? message})> checkCode(String code) async {
    if (bizDemoOn) return (ok: true, message: 'الكود متاح');
    final res = await _dio.get('/business/code-check', queryParameters: {'code': code});
    final d = _okAnswer(res.data);
    final msg = d['message'];
    return (ok: d['ok'] == true, message: msg is String && _arabic.hasMatch(msg) ? msg : null);
  }

  /// A member staff added accepts the programme terms (server records the date; withdrawals wait for it).
  static Future<void> acceptTerms() async {
    if (bizDemoOn) {
      _bizDemoTermsDone = true;
      return;
    }
    final res = await _dio.post('/business/accept-terms', data: {'accept_terms': true});
    _okAnswer(res.data);
  }

  static Future<String> join(String code) async {
    if (bizDemoOn) {
      _bizDemoJoined = true;
      return code;
    }
    final res = await _dio.post('/business/join', data: {'code': code, 'accept_terms': true});
    return _codeFrom(res.data);
  }

  static Future<String> changeCode(String code) async {
    final res = await _dio.post('/business/code', data: {'code': code});
    return _codeFrom(res.data);
  }

  static Future<void> setShowName(bool on) async {
    final res = await _dio.post('/business/settings', data: {'show_name': on});
    _okAnswer(res.data);
  }

  /// Wallet (any time, no minimum, +bonus at once) or bank (from the minimum, paid within 2–3 working days; Emad 22 Dec). Returns the server's withdrawal row.
  static Future<Map> withdraw({required String method, String? iban, String? holder, String? bank}) async {
    final res = await _dio.post('/business/withdraw', data: {
      'method': method,
      if (iban != null) 'iban': iban,
      if (holder != null) 'holder': holder,
      if (bank != null) 'bank': bank,
    });
    // The withdrawal row is the proof it happened: without it (programme off, an odd reply) it is an error, not
    // «أُضيفت null د.ل» (audit 22 Dec).
    final w = _okAnswer(res.data)['withdrawal'];
    if (w is! Map || w['amount'] == null) throw const BizUnexpectedAnswer();
    return w;
  }

  /// «سجّل ولم يطلب بعد» → a ready, polite message with her link (the server never gives us the phone).
  static Future<String> remindText(int linkId) async {
    final res = await _dio.post('/business/customers/$linkId/remind');
    final t = _okAnswer(res.data)['text'];
    if (t is! String || t.trim().isEmpty) throw const BizUnexpectedAnswer();
    return t;
  }

  /// Page [page] (2, 3, …) of «عملائي» when the server pages the list; page 1 comes with the hub. Tries the
  /// customers endpoint, then the hub with `?page=`. An answer that does not say it is paged (an older server)
  /// gives nothing, so page 1 is never shown twice.
  static Future<({List<BizCustomer> items, bool hasMore, int? total})> customersPage(int page) async {
    Response res;
    try {
      res = await _dio.get('/business/customers', queryParameters: {'page': page});
    } on DioException catch (e) {
      if (e.response?.statusCode != 404 && e.response?.statusCode != 405) rethrow;
      res = await _dio.get('/business', queryParameters: {'page': page});
    }
    final d = _okAnswer(res.data);
    final paged = d.containsKey('has_more') || d.containsKey('customers_has_more') || d.containsKey('customers_total') ||
        d.containsKey('page') || d.containsKey('current_page');
    if (!paged) return (items: const <BizCustomer>[], hasMore: false, total: null);
    final raw = d['customers'] ?? d['items'] ?? d['data'];
    final list = raw is List ? raw : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    final items = [for (final e in list) if (e is Map) BizCustomer.fromJson(e)];
    final total = d['customers_total'] ?? d['total'];
    return (
      items: items,
      hasMore: items.isNotEmpty && (d['has_more'] == true || d['customers_has_more'] == true),
      total: total == null ? null : _int(total),
    );
  }

  /// Counted for the weekly report; never blocks the share.
  static void shared(String format, {int? productId}) {
    if (bizDemoOn) return;
    _dio.post('/business/shared', data: {'format': format, if (productId != null) 'product_id': productId}).ignore();
  }
}

// ── The offer a promoter's link brought (the customer's side, S8 Friend) ───────────────────────────────────────

/// «عرض من نور: خصم 10% على طلبك الأول», kept 7 days after a link (or the install match), shown above the
/// product page and on sign-in. The code itself also goes into the pending referral code, so sign-up carries it.
class BizOffer {
  final String code;
  final String bar;
  final DateTime expires;
  const BizOffer(this.code, this.bar, this.expires);

  /// «خصم 10% على طلبك الأول» as the server wrote it in the bar (its real %), without «عرض من نور: ».
  String get offerText {
    final i = bar.indexOf(': ');
    return i >= 0 ? bar.substring(i + 2) : bar;
  }
}

class BizOfferNotifier extends StateNotifier<BizOffer?> {
  BizOfferNotifier() : super(null) {
    _load();
  }
  static const _k = 'biz_offer_v1';

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_k);
    if (raw == null || raw.length != 3) return;
    final exp = DateTime.tryParse(raw[2]);
    if (exp == null || exp.isBefore(DateTime.now())) {
      await p.remove(_k);
      return;
    }
    state = BizOffer(raw[0], raw[1], exp);
  }

  Future<void> save(String code, String bar) async {
    final exp = DateTime.now().add(const Duration(days: 7));
    state = BizOffer(code, bar, exp);
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, [code, bar, exp.toIso8601String()]);
  }

  Future<void> clear() async {
    state = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_k);
  }
}

final bizOfferProvider = StateNotifierProvider<BizOfferNotifier, BizOffer?>((ref) => BizOfferNotifier());

/// A product name as the app shows it: emoji and other picture symbols removed (studio 17 Dec: the app has no
/// emoji font, so «ماي واي ارماني🌸» drew a «?» box), then spaces tidied. Letters, digits and punctuation stay.
String bizCleanName(String s) => s
    .replaceAll(
        RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{25A0}-\u{25FF}'
            r'\u{2700}-\u{27BF}\u{FE00}-\u{FE0F}\u{200D}\u{20E3}\u{E0000}-\u{E007F}\u{2122}\u{00A9}\u{00AE}]',
            unicode: true),
        ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

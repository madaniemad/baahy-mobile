import '../utils/delivery.dart';

class PaymentMethod {
  final String id;
  final String labelAr;
  final String labelEn;
  final double fee;
  final String descriptionAr;
  final String descriptionEn;
  final bool enabled;
  final String? iconUrl; // backend-uploaded icon; falls back to a bundled asset when null

  const PaymentMethod({
    required this.id,
    required this.labelAr,
    required this.labelEn,
    this.fee = 0,
    required this.descriptionAr,
    this.descriptionEn = '',
    this.enabled = true,
    this.iconUrl,
  });

  factory PaymentMethod.fromJson(Map<String, dynamic> j) => PaymentMethod(
    id: j['id'] as String,
    labelAr: _firstNonEmpty([j['label_ar'], j['label_en'], j['id']]),
    labelEn: j['label_en'] as String? ?? '',
    fee: _d(j['fee'] ?? 0),
    descriptionAr: j['description_ar'] as String? ?? '',
    descriptionEn: j['description_en'] as String? ?? '',
    enabled: j['enabled'] as bool? ?? true,
    iconUrl: (j['icon_url'] as String?)?.isNotEmpty == true ? j['icon_url'] as String : null,
  );

  /// First non-blank string among [candidates] — a method with no Arabic label shows its
  /// English label, and only as a last resort the raw gateway id.
  static String _firstNonEmpty(List<dynamic> candidates) {
    for (final c in candidates) {
      if (c is String && c.trim().isNotEmpty) return c;
    }
    return '';
  }

  static double _d(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }
}

class AppConfig {
  final double shippingFee;
  final double collectionFee;
  final double freeShippingThreshold;
  /// Most an order may be worth and still be paid in cash (server setting cod_max_order_total; 0 = no cap).
  /// 2,000 LYD since 2026-12-01 (was a hard-coded 5,000).
  final double codMaxTotal;
  final int returnDays;
  final int deliveryCitiesCount;
  final List<PaymentMethod> paymentMethods;
  final List<String> trendingSearches;
  final double minWalletTopup;
  final int referralGiverAmount;
  final double referralMinOrder;
  final String referralTextAr;
  final String referralTextEn;
  final double cashbackRate;
  final double cashbackMinOrder;
  final double welcomeBonusAmount;
  final double reviewRewardAmount;
  final double tierPlatinumCashback;
  final bool aiEnabled;
  final bool socialEnabled;
  /// The server's switch for the area limit (catalogue radius). Off or missing = no ?zone=, no location question.
  final bool catalogueRadius;
  final String? splashBgImageUrl;
  final bool seasonalEnabled;
  final double seasonalMultiplier;
  final String? seasonalEndsAt;
  final String seasonalLabelAr;
  final String seasonalLabelEn;

  // The first-order offer, for guests: /coupons/welcome needs a signed-in user, so
  // app-config carries the copy a brand-new customer would get. Null = none live.
  final String? firstOrderOfferAr;
  final String? firstOrderOfferEn;
  final String firstOrderOfferSubAr;
  final String firstOrderOfferSubEn;

  // Per-tier benefits (ordered: bronze, silver, gold, platinum)
  final List<double> tierCashbacks;
  final List<double> tierShippingThresholds;
  final List<int> tierReturnDays;

  // Journey milestones (parallel lists: order number → reward amount)
  final List<int> milestoneOrders;
  final List<double> milestoneRewards;

  const AppConfig({
    required this.shippingFee,
    this.collectionFee = 0,
    required this.freeShippingThreshold,
    this.codMaxTotal = 2000,
    this.returnDays = 7,
    this.deliveryCitiesCount = 12,
    required this.paymentMethods,
    required this.trendingSearches,
    required this.minWalletTopup,
    required this.referralGiverAmount,
    this.referralMinOrder = 80.0,
    required this.referralTextAr,
    this.referralTextEn = 'Give 20, Get 20',
    this.cashbackRate = 2.0,
    this.cashbackMinOrder = 80.0,
    this.welcomeBonusAmount = 20.0,
    this.reviewRewardAmount = 3.0,
    this.tierPlatinumCashback = 6.0,
    this.aiEnabled = true,
    this.socialEnabled = false,
    this.catalogueRadius = false,
    this.splashBgImageUrl,
    this.seasonalEnabled = false,
    this.seasonalMultiplier = 2.0,
    this.seasonalEndsAt,
    this.seasonalLabelAr = 'كاش باك مضاعف',
    this.seasonalLabelEn = 'Double cashback',
    this.firstOrderOfferAr,
    this.firstOrderOfferEn,
    this.firstOrderOfferSubAr = '',
    this.firstOrderOfferSubEn = '',
    this.tierCashbacks = const [2.0, 3.0, 4.0, 6.0],
    this.tierShippingThresholds = const [150.0, 120.0, 100.0, 80.0],
    this.tierReturnDays = const [1, 3, 7, 14],
    this.milestoneOrders = const [2, 5, 10, 20, 30, 50],
    this.milestoneRewards = const [10.0, 15.0, 20.0, 30.0, 40.0, 50.0],
  });

  static const AppConfig defaults = AppConfig(
    shippingFee: 10,
    collectionFee: 0,
    freeShippingThreshold: 150,
    paymentMethods: [
      PaymentMethod(
        id: 'cash_on_delivery',
        labelAr: 'الدفع عند الاستلام',
        labelEn: 'Cash on Delivery',
        fee: 5,
        descriptionAr: 'رسوم خدمة 5 د.ل',
        descriptionEn: 'Service fee 5 LD',
      ),
      PaymentMethod(
        id: 'wallet',
        labelAr: 'محفظة باهي',
        labelEn: 'Baahy Wallet',
        fee: 0,
        descriptionAr: 'فوري · بدون رسوم',
        descriptionEn: 'Instant · No fees',
      ),
    ],
    trendingSearches: ['عطور وبخور', 'سماعات لاسلكية', 'عباءات', 'كاميرات', 'ملابس رياضية'],
    minWalletTopup: 5,
    referralGiverAmount: 20,
    referralMinOrder: 80.0,
    referralTextAr: 'أعطِ 20، احصل على 20',
    cashbackRate: 2.0,
    cashbackMinOrder: 80.0,
    welcomeBonusAmount: 20.0,
    reviewRewardAmount: 3.0,
    tierPlatinumCashback: 6.0,
    aiEnabled: true,
    socialEnabled: false,
    seasonalEnabled: false,
    seasonalMultiplier: 2.0,
    seasonalEndsAt: null,
    seasonalLabelAr: 'كاش باك مضاعف',
    seasonalLabelEn: 'Double cashback',
    tierCashbacks: [2.0, 3.0, 4.0, 6.0],
    tierShippingThresholds: [150.0, 120.0, 100.0, 80.0],
    tierReturnDays: [1, 3, 7, 14],
    milestoneOrders: [2, 5, 10, 20, 30, 50],
    milestoneRewards: [10.0, 15.0, 20.0, 30.0, 40.0, 50.0],
  );

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    // Delivery rules are process-wide — the date helpers are pure functions, not
    // widgets — so they are applied here, the one place both load paths (stale
    // cache and fresh network) already pass through. Anything missing or malformed
    // falls back to the compiled defaults rather than blanking a promise.
    final del = j['delivery'];
    if (del is Map) {
      final hour = (del['cutoff_hour'] as num?)?.toInt();
      final wd = (del['closed_weekdays'] as List?)
          ?.map((e) => (e is num) ? e.toInt() : int.tryParse('$e'))
          .whereType<int>()
          .where((d) => d >= 1 && d <= 7)
          .toSet();
      final cd = (del['closed_dates'] as List?)
          ?.map((e) => '$e')
          .where((e) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(e))
          .toSet();
      deliveryRules = DeliveryRules(
        cutoffHour: (hour != null && hour >= 0 && hour <= 23) ? hour : kDispatchCutoffHour,
        closedWeekdays: wd ?? const {DateTime.friday},
        closedDates: cd ?? const {},
      );
    }

    final methods = (j['payment_methods'] as List?)
        ?.map((m) => PaymentMethod.fromJson(m as Map<String, dynamic>))
        .toList();
    final referral  = j['referral']  as Map<String, dynamic>?;
    final rewards   = j['rewards']   as Map<String, dynamic>?;
    final milRaw    = rewards?['milestones'] as List?;
    final offer     = j['first_order_offer'] as Map<String, dynamic>?;

    // Per-tier cashback rates (keys from backend: cashback_rate, tier_silver_cashback, etc.)
    final bronzeCb = _d(rewards?['cashback_rate']          ?? defaults.tierCashbacks[0]);
    final silverCb = _d(rewards?['tier_silver_cashback']   ?? defaults.tierCashbacks[1]);
    final goldCb   = _d(rewards?['tier_gold_cashback']     ?? defaults.tierCashbacks[2]);
    final platCb   = _d(rewards?['tier_platinum_cashback'] ?? defaults.tierCashbacks[3]);

    // Per-tier free shipping thresholds (bronze = top-level free_shipping_threshold)
    final bronzeSh = _d(j['free_shipping_threshold']                       ?? defaults.tierShippingThresholds[0]);
    final silverSh = _d(rewards?['tier_silver_free_shipping']               ?? defaults.tierShippingThresholds[1]);
    final goldSh   = _d(rewards?['tier_gold_free_shipping']                 ?? defaults.tierShippingThresholds[2]);
    final platSh   = _d(rewards?['tier_platinum_free_shipping']             ?? defaults.tierShippingThresholds[3]);

    // Per-tier return days (bronze = inside rewards object, not top-level)
    final bronzeRd = (rewards?['return_days']                  as num?)?.toInt() ?? defaults.tierReturnDays[0];
    final silverRd = (rewards?['tier_silver_return_days']      as num?)?.toInt() ?? defaults.tierReturnDays[1];
    final goldRd   = (rewards?['tier_gold_return_days']        as num?)?.toInt() ?? defaults.tierReturnDays[2];
    final platRd   = (rewards?['tier_platinum_return_days']    as num?)?.toInt() ?? defaults.tierReturnDays[3];

    // Milestones
    List<int> milOrders = defaults.milestoneOrders;
    List<double> milRewards = defaults.milestoneRewards;
    if (milRaw != null && milRaw.isNotEmpty) {
      milOrders  = milRaw.map((m) => (m['order_number'] as num).toInt()).toList();
      milRewards = milRaw.map((m) => _d(m['reward_amount'])).toList();
    }

    return AppConfig(
      shippingFee: _d(j['shipping_fee'] ?? defaults.shippingFee),
      collectionFee: _d(j['collection_fee'] ?? defaults.collectionFee),
      freeShippingThreshold: bronzeSh,
      codMaxTotal: _d(j['cod_max_total'] ?? defaults.codMaxTotal),
      returnDays: bronzeRd, // the DEFAULT window; tiers extend it via tierReturnDays
      deliveryCitiesCount: (j['delivery_cities_count'] as num?)?.toInt() ?? defaults.deliveryCitiesCount,
      paymentMethods: (methods?.isNotEmpty == true) ? methods! : defaults.paymentMethods,
      trendingSearches: (j['trending_searches'] as List?)?.cast<String>() ?? defaults.trendingSearches,
      minWalletTopup: _d(j['min_wallet_topup'] ?? defaults.minWalletTopup),
      referralGiverAmount: (referral?['giver_discount'] as num?)?.toInt() ?? defaults.referralGiverAmount,
      referralMinOrder: _d(referral?['min_order'] ?? defaults.referralMinOrder),
      referralTextAr: referral?['text_ar'] as String? ?? defaults.referralTextAr,
      referralTextEn: referral?['text_en'] as String? ?? defaults.referralTextEn,
      cashbackRate: bronzeCb,
      cashbackMinOrder: _d(rewards?['cashback_min_order'] ?? defaults.cashbackMinOrder),
      welcomeBonusAmount: _d(rewards?['welcome_bonus_amount'] ?? defaults.welcomeBonusAmount),
      reviewRewardAmount: _d(rewards?['review_reward_amount'] ?? defaults.reviewRewardAmount),
      tierPlatinumCashback: platCb,
      aiEnabled: (j['ai_chat_enabled'] as bool?) ?? true,
      socialEnabled: (j['social_enabled'] as bool?) ?? false,
      catalogueRadius: j['catalogue_radius'] == true,
      splashBgImageUrl: j['splash_bg_image'] as String?,
      seasonalEnabled: (j['seasonal'] as Map<String, dynamic>?)?['enabled'] as bool? ?? false,
      seasonalMultiplier: ((j['seasonal'] as Map<String, dynamic>?)?['multiplier'] as num?)?.toDouble() ?? 2.0,
      seasonalEndsAt: (j['seasonal'] as Map<String, dynamic>?)?['ends_at'] as String?,
      seasonalLabelAr: (j['seasonal'] as Map<String, dynamic>?)?['label_ar'] as String? ?? 'كاش باك مضاعف',
      seasonalLabelEn: (j['seasonal'] as Map<String, dynamic>?)?['label_en'] as String? ?? 'Double cashback',
      firstOrderOfferAr: offer?['headline_ar'] as String?,
      firstOrderOfferEn: offer?['headline_en'] as String?,
      firstOrderOfferSubAr: offer?['sub_ar'] as String? ?? '',
      firstOrderOfferSubEn: offer?['sub_en'] as String? ?? '',
      tierCashbacks: [bronzeCb, silverCb, goldCb, platCb],
      tierShippingThresholds: [bronzeSh, silverSh, goldSh, platSh],
      tierReturnDays: [bronzeRd, silverRd, goldRd, platRd],
      milestoneOrders: milOrders,
      milestoneRewards: milRewards,
    );
  }

  static double _d(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }
}

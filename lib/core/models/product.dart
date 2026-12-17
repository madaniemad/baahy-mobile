import '../api/api_client.dart';
import '../debug/fake_campaign.dart';
import 'campaign.dart';
import 'product_family.dart';
export 'product_family.dart';
// Re-exported so the product-detail `part` files (which cannot import) can use the shared size/label helpers.
export '../utils/size_order.dart';

class Product {
  final int id;
  final String name;
  final String nameAr;
  final String? sku;
  final double price;
  final double? salePrice;
  final double? currentPrice;
  final bool inStock;
  final int? stockQuantity;
  final String status;
  final bool featured;
  final String productType;
  final List<String> images;
  final Vendor? vendor;
  final Category? category;
  final List<ProductVariation> variations;
  final List<ProductAttribute> productAttributes;
  final double? averageRating;
  final int? reviewsCount;
  final int? soldCount;
  final String? description;
  final String? descriptionAr;
  final String? brand;
  final String fulfillmentType;
  final bool manageStock;
  /// The seller is on holiday (baahyShops): still orderable, ships from this day.
  final DateTime? shipsAfter;
  /// Admin/backend-assigned promo badge keys. Only the *manual* editorial
  /// badges live here (e.g. 'original','warranty'); baahy+, trending,
  /// fast-moving, new and big-deal are derived automatically.
  final List<String> badges;
  final DateTime? createdAt;
  /// False when the server says this product is not for sale (product detail's `purchasable`).
  /// Absent on list endpoints and older responses, so it defaults to true.
  final bool purchasable;
  /// Set while the product is on campaign price (e.g. Baahy Friday): drives the fixed campaign tag.
  final ProductCampaign? campaign;
  /// The same item in other colours / capacities / models: separate products shown as options
  /// (product detail only). Not variations.
  final ProductFamily? family;
  /// A large item delivered only inside Tripoli (2026-11-17): checkout refuses any other city.
  final bool tripoliOnly;
  /// Personal item (makeup, skincare, perfume, underwear…, 2026-11-19): returned only when damaged,
  /// expired or wrong, never exchanged. Null = the normal rules (and always null while the server
  /// switch is off or on an older API).
  final ReturnRule? returnRule;
  /// A prepaid card (17 Dec 2026): bought online only, its own order, no delivery, coupon or offer.
  /// Set by the cards screens (CardsApi.cartProduct) or the server's `is_card`, and kept in the saved cart.
  final bool isCard;

  const Product({
    required this.id,
    required this.name,
    required this.nameAr,
    this.sku,
    required this.price,
    this.salePrice,
    this.currentPrice,
    required this.inStock,
    this.stockQuantity,
    required this.status,
    this.featured = false,
    this.productType = 'simple',
    this.images = const [],
    this.vendor,
    this.category,
    this.variations = const [],
    this.productAttributes = const [],
    this.averageRating,
    this.reviewsCount,
    this.soldCount,
    this.description,
    this.descriptionAr,
    this.brand,
    this.fulfillmentType = 'inherit',
    this.shipsAfter,
    this.manageStock = false,
    this.badges = const [],
    this.createdAt,
    this.purchasable = true,
    this.campaign,
    this.family,
    this.tripoliOnly = false,
    this.returnRule,
    this.isCard = false,
  });

  /// True for products created within the last 14 days.
  bool get isNewArrival {
    final c = createdAt;
    if (c == null) return false;
    return DateTime.now().difference(c).inDays <= 14;
  }

  /// On sale at all: the server's `purchasable` (product detail) and the raw `status` (the wishlist
  /// embeds the bare product row, where only `active` sells). Stock is a separate question.
  bool get forSale => purchasable && status == 'active';

  double get displayPrice => currentPrice ?? salePrice ?? price;
  bool get hasDiscount => salePrice != null && salePrice! < price;
  bool get fulfilledByBaahy {
    if (fulfillmentType == 'baahy') return true;
    if (fulfillmentType == 'vendor') return false;
    return vendor?.fulfillmentType == 'baahy';
  }
  int get discountPercent => hasDiscount
      ? ((1 - displayPrice / price) * 100).round()
      : 0;
  String? get firstImage => images.isNotEmpty ? images.first : null;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'name_ar': nameAr,
    if (tripoliOnly) 'tripoli_only': true,
    if (isCard) 'is_card': true,
    // Kept so a saved cart still shows the personal-items note after a restart.
    if (returnRule != null) 'return_rule': returnRule!.toJson(),
    'sku': sku,
    'price': price,
    'sale_price': salePrice,
    'current_price': currentPrice,
    'in_stock': inStock,
    'stock_quantity': stockQuantity,
    'status': status,
    'featured': featured,
    'product_type': productType,
    'images': images,
    'vendor': vendor?.toJson(),
    'category': category?.toJson(),
    'variations': variations.map((v) => v.toJson()).toList(),
    'average_rating': averageRating,
    'reviews_count': reviewsCount,
    'sold_count': soldCount,
    'description': description,
    'description_ar': descriptionAr,
    'brand': brand,
    'fulfillment_type': fulfillmentType,
    'manage_stock': manageStock,
    // Kept so a saved cart still shows the product's badges after a restart.
    if (badges.isNotEmpty) 'badges': badges,
    if (!purchasable) 'purchasable': false,
    // Kept so cached lists still show the campaign tag; a debug fake tag is never written to disk.
    if (campaign != null && !kFakeCampaign) 'campaign': campaign!.toJson(),
    if (shipsAfter != null) 'ships_after': '${shipsAfter!.year}-${shipsAfter!.month.toString().padLeft(2, '0')}-${shipsAfter!.day.toString().padLeft(2, '0')}',
  };

  static double _d(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: j['id'],
    name: j['name'] ?? '',
    nameAr: j['name_ar'] ?? j['name'] ?? '',
    sku: j['sku'],
    price: _d(j['price']),
    salePrice: j['sale_price'] != null ? _d(j['sale_price']) : null,
    currentPrice: j['current_price'] != null ? _d(j['current_price']) : null,
    manageStock: j['manage_stock'] == true || j['manage_stock'] == 1,
    inStock: (j['manage_stock'] == true || j['manage_stock'] == 1)
        ? (j['in_stock'] == true || j['in_stock'] == 1)
        : (j['in_stock'] != false && j['in_stock'] != 0),
    stockQuantity: () {
      if ((j['product_type'] ?? 'simple') == 'variable') {
        final raw = j['variations_sum_stock_quantity'];
        if (raw != null) {
          final sum = raw is int ? raw : int.tryParse(raw.toString()) ?? 0;
          if (sum > 0) return sum;
        }
      }
      return j['stock_quantity'];
    }(),
    status: j['status'] ?? 'active',
    featured: j['featured'] == true || j['featured'] == 1,
    productType: j['product_type'] ?? 'simple',
    images: _parseImages(j['images'] ?? j['image_urls']),
    vendor: j['vendor'] != null ? Vendor.fromJson(j['vendor']) : null,
    category: j['category'] != null ? Category.fromJson(j['category']) : null,
    variations: (j['variations'] as List?)
        ?.map((v) => ProductVariation.fromJson(v)).toList() ?? [],
    productAttributes: _parseAttrs(j['attribute_types']),
    averageRating: j['average_rating'] != null ? _d(j['average_rating']) : null,
    reviewsCount: j['reviews_count'],
    soldCount: j['sold_count'] != null ? _d(j['sold_count']).toInt() : null,
    description: j['description'],
    descriptionAr: j['description_ar'],
    brand: j['brand'] as String?,
    fulfillmentType: j['fulfillment_type'] as String? ?? 'inherit',
    badges: _parseBadges(j['badges']),
    createdAt: _parseDate(j['created_at']),
    shipsAfter: _parseDate(j['ships_after']),
    purchasable: j['purchasable'] != false && j['purchasable'] != 0,
    campaign: ProductCampaign.tryParse(j['campaign']) ?? (kFakeCampaign ? fakeProductCampaign(j) : null),
    family: ProductFamily.tryParse(j['family']),
    tripoliOnly: j['tripoli_only'] == true || j['tripoli_only'] == 1,
    returnRule: ReturnRule.tryParse(j['return_rule']),
    isCard: j['is_card'] == true || j['is_card'] == 1,
  );

  static DateTime? _parseDate(dynamic raw) {
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  static List<String> _parseBadges(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      // tolerate CSV or JSON-ish string from the API
      return raw.split(RegExp(r'[,\s]+'))
          .map((e) => e.replaceAll(RegExp(r'[\[\]"]'), '').trim().toLowerCase())
          .where((e) => e.isNotEmpty).toList();
    }
    return const [];
  }

  static List<ProductAttribute> _parseAttrs(dynamic raw) {
    try {
      if (raw == null || raw is! List) return [];
      return raw.map((a) => ProductAttribute.fromJson(a as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static String get _storageBase => ApiClient.storageBase;

  /// Public wrapper — order lines carry their own image snapshot and need the same resolution.
  static String? resolveImageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    return _resolveImageUrl(path);
  }

  static String _resolveImageUrl(String path) {
    final fixed = path.replaceAll('/api/storage/', '/storage/');
    if (fixed.startsWith('http')) return fixed;
    var p = fixed.replaceAll(RegExp(r'^/+'), '');
    if (p.startsWith('storage/')) p = p.substring(8);
    return _storageBase + p;
  }

  static List<String> _parseImages(dynamic raw) {
    if (raw == null) return [];
    List<String> paths;
    if (raw is List) {
      paths = raw.map((e) => e.toString()).toList();
    } else if (raw is String) {
      try {
        paths = raw.replaceAll(RegExp(r'^\[|\]$'), '').split(',')
            .map((e) => e.trim().replaceAll('"', '')).where((e) => e.isNotEmpty).toList();
      } catch (_) { return []; }
    } else {
      return [];
    }
    return paths.where((p) => p.isNotEmpty).map(_resolveImageUrl).toList();
  }
}

/// `return_rule` on a product (backend ReturnPolicy::forProduct): set only for a personal item while
/// the server switch is on. Anything else (null, an old API, a malformed value) parses to null.
class ReturnRule {
  final String noteAr;
  final String noteEn;
  /// Reason keys a personal item may still be returned for.
  final List<String> reasons;

  const ReturnRule({required this.noteAr, required this.noteEn, this.reasons = const []});

  String note(bool isAr) => isAr ? noteAr : noteEn;

  static ReturnRule? tryParse(dynamic raw) {
    if (raw is! Map || raw['personal'] != true) return null;
    final ar = raw['note_ar'] is String ? (raw['note_ar'] as String).trim() : '';
    final en = raw['note_en'] is String ? (raw['note_en'] as String).trim() : '';
    final reasons = raw['reasons'] is List
        ? (raw['reasons'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    return ReturnRule(
      noteAr: ar.isNotEmpty ? ar : kPersonalItemNoteAr,
      noteEn: en.isNotEmpty ? en : kPersonalItemNoteEn,
      reasons: reasons,
    );
  }

  Map<String, dynamic> toJson() => {
    'personal': true,
    'note_ar': noteAr,
    'note_en': noteEn,
    'reasons': reasons,
  };
}

/// The server's wording (App\Support\ReturnPolicy::NOTE_AR / NOTE_EN), used when a note is missing.
const kPersonalItemNoteAr =
    'منتج شخصي: لا يُقبل إرجاعه إلا إذا وصل تالفاً أو به عيب، أو منتهي الصلاحية، أو مختلفاً عن الطلب.';
const kPersonalItemNoteEn =
    'Personal item: returnable only if it arrives damaged or defective, expired, or different from what you ordered.';

class ProductAttributeValue {
  final int id;
  final String value;
  final String valueAr;
  final String? colorHex;

  const ProductAttributeValue({
    required this.id,
    required this.value,
    required this.valueAr,
    this.colorHex,
  });

  factory ProductAttributeValue.fromJson(Map<String, dynamic> j) => ProductAttributeValue(
    id: j['id'] ?? 0,
    value: j['value'] ?? '',
    valueAr: j['value_ar'] ?? j['value'] ?? '',
    colorHex: j['color_hex'] is String ? j['color_hex'] as String : null,
  );
}

class ProductAttribute {
  final int id;
  final String name;
  final String nameAr;
  final String displayType;
  final List<ProductAttributeValue> values;

  const ProductAttribute({
    required this.id,
    required this.name,
    required this.nameAr,
    this.displayType = 'button',
    this.values = const [],
  });

  factory ProductAttribute.fromJson(Map<String, dynamic> j) => ProductAttribute(
    id: j['id'] ?? 0,
    name: j['name'] ?? '',
    nameAr: j['name_ar'] ?? j['name'] ?? '',
    displayType: j['display_type'] ?? 'button',
    values: (j['values'] as List?)?.map((v) => ProductAttributeValue.fromJson(v)).toList() ?? [],
  );
}

class ProductVariation {
  final int id;
  final String? sku;
  final double price;
  final double? salePrice;
  final int stockQuantity;
  final bool isActive;
  final bool inStock;
  final List<VariationAttribute> attributes;

  const ProductVariation({
    required this.id,
    this.sku,
    required this.price,
    this.salePrice,
    required this.stockQuantity,
    this.isActive = true,
    this.inStock = true,
    this.attributes = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'sku': sku,
    'price': price,
    'sale_price': salePrice,
    'stock_quantity': stockQuantity,
    'is_active': isActive,
    'in_stock': inStock,
    'variation_attributes': attributes.map((a) => a.toJson()).toList(),
  };

  factory ProductVariation.fromJson(Map<String, dynamic> j) => ProductVariation(
    id: j['id'],
    sku: j['sku'],
    price: Product._d(j['price']),
    salePrice: j['sale_price'] != null ? Product._d(j['sale_price']) : null,
    stockQuantity: j['stock_quantity'] ?? 0,
    isActive: j['is_active'] == true || j['is_active'] == 1,
    inStock: j['in_stock'] == true || j['in_stock'] == 1,
    attributes: (j['variation_attributes'] as List?)
        ?.map((a) => VariationAttribute.fromJson(a)).toList() ?? [],
  );
}

class VariationAttribute {
  final String typeName;
  final String typeNameAr;
  final String value;
  final String valueAr;
  final String? colorHex;

  const VariationAttribute({
    required this.typeName,
    required this.typeNameAr,
    required this.value,
    required this.valueAr,
    this.colorHex,
  });

  Map<String, dynamic> toJson() => {
    'attribute_type': {'name': typeName, 'name_ar': typeNameAr},
    'attribute_value': {'value': value, 'value_ar': valueAr, 'color_hex': colorHex},
  };

  factory VariationAttribute.fromJson(Map<String, dynamic> j) {
    final typeName = j['attribute_type']?['name'] ?? '';
    final value = j['attribute_value']?['value'] ?? '';
    return VariationAttribute(
      typeName: typeName,
      // A null OR blank Arabic text counts as missing: show the English one rather than nothing.
      typeNameAr: _arOrEn(j['attribute_type']?['name_ar'], typeName),
      value: value,
      valueAr: _arOrEn(j['attribute_value']?['value_ar'], value),
      colorHex: j['attribute_value']?['color_hex'],
    );
  }

  static String _arOrEn(dynamic ar, String en) {
    final s = ar is String ? ar : (ar?.toString() ?? '');
    return s.trim().isEmpty ? en : s;
  }
}

class Vendor {
  final int id;
  final String storeName;
  final String storeNameAr;
  final String? logo;
  /// A square copy of the logo whose whole design fits a circle (server RoundLogo, 2026-11-21).
  final String? logoRound;
  final String? banner;
  final String? city;
  final String? description;
  final String? descriptionAr;
  final double? averageRating;
  final String fulfillmentType;
  final double? collectionFee;
  /// White-label seller: the API shows the shop as Baahy and has no public store page for it
  /// (`/vendors/{id}` is 404), so the app must not link to one.
  final bool anonymous;

  const Vendor({
    required this.id,
    required this.storeName,
    required this.storeNameAr,
    this.logo,
    this.logoRound,
    this.banner,
    this.city,
    this.description,
    this.descriptionAr,
    this.averageRating,
    this.fulfillmentType = 'vendor',
    this.collectionFee,
    this.anonymous = false,
  });

  bool get fulfilledByBaahy => fulfillmentType == 'baahy';

  /// The logo for a circle or a small square tile: the circle-safe copy when the server has one.
  String? get circleLogo => (logoRound ?? '').isNotEmpty ? logoRound : logo;

  Map<String, dynamic> toJson() => {
    'id': id,
    'store_name': storeName,
    'store_name_ar': storeNameAr,
    'logo': logo,
    if (logoRound != null) 'logo_round': logoRound,
    'banner': banner,
    'city': city,
    'average_rating': averageRating,
    'fulfillment_type': fulfillmentType,
    'collection_fee': collectionFee,
    if (anonymous) 'anonymous': true,
  };

  factory Vendor.fromJson(Map<String, dynamic> j) => Vendor(
    id: (j['id'] as num?)?.toInt() ?? 0,
    storeName: j['store_name'] ?? j['name'] ?? '',
    storeNameAr: j['store_name_ar'] ?? j['store_name'] ?? j['name'] ?? '',
    logo: j['logo'],
    logoRound: j['logo_round'],
    banner: j['banner'],
    city: j['city'],
    description: j['description'],
    descriptionAr: j['description_ar'],
    averageRating: j['average_rating'] != null ? Product._d(j['average_rating']) : null,
    fulfillmentType: j['fulfillment_type'] as String? ?? 'vendor',
    collectionFee: j['collection_fee'] != null ? Product._d(j['collection_fee']) : null,
    anonymous: j['anonymous'] == true || j['anonymous'] == 1,
  );
}

class CategoryBanner {
  final int id;
  final String imageUrl;
  final String? action;

  const CategoryBanner({required this.id, required this.imageUrl, this.action});

  factory CategoryBanner.fromJson(Map<String, dynamic> j) => CategoryBanner(
    id: j['id'] ?? 0,
    imageUrl: j['image_url'] ?? '',
    action: j['action'] as String?,
  );

  Map<String, dynamic> toJson() => {'id': id, 'image_url': imageUrl, 'action': action};
}

class Category {
  final int id;
  final String name;
  final String nameAr;
  final String? image;
  final int? parentId;
  final Category? parent;
  final List<Category> children;
  final int? sortOrder;
  final List<CategoryBanner> banners;

  const Category({
    required this.id,
    required this.name,
    required this.nameAr,
    this.image,
    this.parentId,
    this.parent,
    this.children = const [],
    this.sortOrder,
    this.banners = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'name_ar': nameAr,
    'image': image,
    'parent_id': parentId,
    'children': children.map((c) => c.toJson()).toList(),
    'sort_order': sortOrder,
    // Kept in the home disk cache too: without it a category page opened from cached data had no banner (16 Dec).
    'banners': banners.map((b) => b.toJson()).toList(),
  };

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: j['id'],
    name: j['name'] ?? '',
    nameAr: j['name_ar'] ?? j['name'] ?? '',
    image: _resolveImage(j['image']),
    parentId: j['parent_id'],
    parent: j['parent'] != null ? Category.fromJson(j['parent']) : null,
    children: (j['children'] as List?)
        ?.map((c) => Category.fromJson(c)).toList() ?? [],
    sortOrder: j['sort_order'],
    banners: (j['banners'] as List?)
        ?.map((b) => CategoryBanner.fromJson(b as Map<String, dynamic>)).toList() ?? [],
  );

  static String? _resolveImage(dynamic v) {
    if (v == null || (v as String).isEmpty) return null;
    // Backend bug: sometimes generates /api/storage/ instead of /storage/
    final url = v.replaceAll('/api/storage/', '/storage/');
    if (url.startsWith('http')) return url;
    return ApiClient.storageBase + url.replaceAll(RegExp(r'^/+'), '');
  }
}

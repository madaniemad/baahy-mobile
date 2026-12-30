// Centralised UI strings — add new keys here, use context.s.key in widgets.
class AppStrings {
  final bool isAr;
  const AppStrings(this.isAr);

  String get appName        => isAr ? 'باهي'            : 'Baahy';
  String get tagline        => isAr ? 'سوق ليبيا الإلكتروني' : 'Libya\'s Online Market';

  // ── Bottom nav ──────────────────────────────────────────────────────────────
  String get navHome        => isAr ? 'الرئيسية'  : 'Home';
  String get navWishlist    => isAr ? 'المفضلة'   : 'Wishlist';
  String get navBrowse      => isAr ? 'الأقسام'   : 'Categories';
  String get navCart        => isAr ? 'السلة'      : 'Cart';
  String get navAccount     => isAr ? 'حسابي'      : 'Account';

  // ── Auth ────────────────────────────────────────────────────────────────────
  String get authHi         => isAr ? 'مرحباً'                   : 'Hello';
  String get authTitle      => isAr ? 'سجّل دخولك إلى باهي'     : 'Sign in to Baahy';
  String get authSub        => isAr ? 'احفظ مفضلاتك، تابع طلباتك، واكسب مكافآت مع كل طلب.' : 'Save favourites, track orders, and earn rewards with every purchase.';
  String get authBenefit1   => isAr ? 'مكافآت وكاش باك'          : 'Rewards & Cashback';
  String get authBenefit2   => isAr ? 'متابعة الطلبات'            : 'Order Tracking';
  String get authBenefit3   => isAr ? 'حفظ المفضلة'               : 'Save Favourites';
  String get createAccount  => isAr ? 'إنشاء حساب جديد'           : 'Create Account';
  String get continueGuest  => isAr ? 'تابع كضيف'                 : 'Continue as guest';
  String get orDivider      => isAr ? 'أو'                         : 'or';

  String get enterPhone     => isAr ? 'أدخل رقم هاتفك'            : 'Enter your phone number';
  // OTP goes WhatsApp first, SMS if it can't be delivered there — say so, or people wait for an SMS.
  String get phoneSub       => isAr ? 'سنرسل لك رمزاً من 6 أرقام عبر واتساب، أو برسالة نصية إن لم يصل.' : 'We\'ll send a 6-digit code on WhatsApp, or by SMS if it doesn\'t arrive.';
  // Account perks on the phone sign-in page — short, and true for new AND returning customers
  // (Emad, 2026-10-23: the long "once you sign in" list was messy). Amounts from /app-config.
  String get accountPerks   => isAr ? 'مزايا حسابك'                : 'Your account perks';
  // Since 2026-11-30 the welcome gift lands when the first order is delivered, not at sign-up (Emad).
  String perkWelcome(String a)   => isAr ? '$a د.ل في محفظتك بعد توصيل طلبك الأول' : '$a LYD in your wallet after your first order is delivered';
  String perkFirstOrder(String p) => isAr ? 'خصم $p لأول طلب'        : '$p off your first order';
  String perkCashback(String p)  => isAr ? 'كاش باك حتى $p%'         : 'Up to $p% cashback';
  String perkInvite(String a)    => isAr ? '$a د.ل لكل صديق تدعوه'  : '$a LYD per friend you invite';
  String inviteRewardLine(String amount, String minOrder) => isAr
      ? 'بهذا الكود يكسب صديقك $amount د.ل بعد توصيل أول طلب لك ($minOrder د.ل فأكثر).'
      : 'With this code your friend earns $amount LYD once your first order ($minOrder LYD or more) is delivered.';
  String get termsLead      => isAr ? 'بالمتابعة، أنت توافق على ' : 'By continuing, you agree to the ';
  String get termsLink      => isAr ? 'الشروط والأحكام'          : 'Terms & Conditions';
  String get termsAnd       => isAr ? ' و'                         : ' and ';
  String get privacyLink    => isAr ? 'سياسة الخصوصية'           : 'Privacy Policy';
  String get sendCode       => isAr ? 'إرسال الرمز'               : 'Send Code';
  String get termsAgreement => isAr ? 'بالمتابعة، أنت توافق على الشروط والأحكام وسياسة الخصوصية.' : 'By continuing, you agree to the Terms & Conditions and Privacy Policy.';

  String get confirmNumber  => isAr ? 'أدخل رمز التحقق'           : 'Enter verification code';
  String get codeSentTo     => isAr ? 'لقد أرسلنا رمزاً من 6 أرقام إلى' : 'We sent a 6-digit code to';
  String get didntReceive   => isAr ? 'لم يصلك الرمز؟'             : 'Didn\'t receive the code?';
  String get verify         => isAr ? 'تحقق'                      : 'Verify';
  String get resendIn       => isAr ? 'إعادة الإرسال خلال'         : 'Resend in';
  String get seconds        => isAr ? 'ثانية'                     : 's';
  String get resendCode     => isAr ? 'إعادة إرسال الرمز'          : 'Resend code';
  String get wrongCode      => isAr ? 'رمز خاطئ، حاول مجدداً'     : 'Wrong code, please try again';
  String get notReceivedInfo=> isAr ? 'هذا الرمز صالح لمدة 10 دقائق فقط لأمان حسابك.' : 'This code is valid for 10 minutes only for your account security.';

  // ── Home ────────────────────────────────────────────────────────────────────
  String get seeAll         => isAr ? 'عرض الكل'               : 'See all';
  String get newArrivals    => isAr ? 'وصل حديثاً'             : 'New Arrivals';
  String get bestSellers    => isAr ? 'الأكثر مبيعاً'          : 'Bestsellers';
  String get featuredDeals  => isAr ? 'عروض مميزة'             : 'Featured Deals';
  String get under50        => isAr ? 'تحت 50 د.ل'             : 'Under 50 LD';
  String get recentlyViewed => isAr ? 'شاهدته مؤخراً'          : 'Recently Viewed';
  String get activeOrder    => isAr ? 'طلبك في الطريق'         : 'Your order is on the way';
  String get trackOrder     => isAr ? 'تتبّع الطلب'            : 'Track Order';

  // ── Product ─────────────────────────────────────────────────────────────────
  String get brand          => isAr ? 'الماركة'                : 'Brand';
  String get size           => isAr ? 'المقاس'                 : 'Size';
  String get color          => isAr ? 'اللون'                  : 'Color';
  String get qty            => isAr ? 'العدد:'                 : 'Qty:';
  String get inStock        => isAr ? 'متوفّر'                 : 'In Stock';
  String get outOfStock     => isAr ? 'نفدت الكمية'            : 'Out of Stock';
  String get lowStock       => isAr ? 'كمية محدودة'            : 'Low Stock';
  String get addToCart      => isAr ? 'أضف للسلة'              : 'Add to Cart';
  String get buyNow         => isAr ? 'اشترِ الآن'             : 'Buy Now';
  String get selectSize     => isAr ? 'اختر المقاس'            : 'Select Size';
  String get selectOptions  => isAr ? 'اختر الخيارات أولاً'    : 'Select options first';
  String get notifyMe       => isAr ? 'أعلمني عند التوفر'      : 'Notify me when available';
  String get description    => isAr ? 'الوصف'                  : 'Description';
  String get reviews        => isAr ? 'التقييمات'              : 'Reviews';
  String get writeReview    => isAr ? 'اكتب تقييماً'           : 'Write a Review';
  String get noReviews      => isAr ? 'لا توجد تقييمات بعد'   : 'No reviews yet';
  String get delivery       => isAr ? 'التوصيل'                : 'Delivery';
  String get returns        => isAr ? 'الإرجاع'                : 'Returns';
  String get addedToCart    => isAr ? 'تمت الإضافة للسلة'      : 'Added to Cart';
  String get viewCart       => isAr ? 'عرض السلة'              : 'View Cart';
  String get continueShopping=>isAr ? 'مواصلة التسوق'          : 'Continue Shopping';
  String get shareProd      => isAr ? 'مشاركة المنتج'          : 'Share Product';

  // ── Cart ────────────────────────────────────────────────────────────────────
  String get cartTitle      => isAr ? 'السلة'                  : 'Cart';
  String get emptyCart      => isAr ? 'السلة فارغة'            : 'Your cart is empty';
  String get shopNow        => isAr ? 'تسوق الآن'              : 'Shop Now';
  String get clearAll       => isAr ? 'مسح الكل'               : 'Clear All';
  String get clearCart      => isAr ? 'مسح السلة'              : 'Clear Cart';
  String get clearCartMsg   => isAr ? 'هل تريد إزالة جميع المنتجات من السلة؟' : 'Remove all items from your cart?';
  String get remove         => isAr ? 'إزالة'                  : 'Remove';
  String get cancel         => isAr ? 'إلغاء'                  : 'Cancel';
  String get confirm        => isAr ? 'تأكيد'                  : 'Confirm';
  String get freeShippingIn => isAr ? 'أضف'                    : 'Add';
  String get toFreeShip     => isAr ? 'للشحن المجاني'          : 'for free shipping';
  String get freeShipEarned => isAr ? '🎉 حصلت على شحن مجاني!' : '🎉 You earned free shipping!';
  String get deliveryBy     => isAr ? 'توصيل باهي'             : 'Baahy Delivery';
  String get oneShipment    => isAr ? 'شحنة واحدة · 1-2 يوم'  : 'One shipment · 1-2 days';
  String get coupon         => isAr ? 'كوبون خصم'              : 'Discount Coupon';
  String get couponHint     => isAr ? 'أدخل الكوبون'           : 'Enter coupon code';
  String get apply          => isAr ? 'تطبيق'                  : 'Apply';
  String get couponApplied  => isAr ? 'تم تطبيق الكوبون'       : 'Coupon applied';
  String get subtotal       => isAr ? 'المجموع'                : 'Subtotal';
  String get shipping       => isAr ? 'التوصيل'               : 'Delivery';
  String get discount       => isAr ? 'الخصم'                  : 'Discount';
  String get total          => isAr ? 'الإجمالي'               : 'Total';
  String get free           => isAr ? 'مجاني'                  : 'Free';
  String get checkout       => isAr ? 'إتمام الشراء'           : 'Checkout';

  // ── Checkout ────────────────────────────────────────────────────────────────
  String get checkoutTitle  => isAr ? 'الدفع'                  : 'Checkout';
  String get address        => isAr ? 'العنوان'                : 'Address';
  String get payment        => isAr ? 'الدفع'                  : 'Payment';
  String get review         => isAr ? 'المراجعة'               : 'Review';
  String get shippingAddr   => isAr ? 'عنوان التوصيل'          : 'Delivery Address';
  String get addAddress     => isAr ? 'إضافة عنوان'            : 'Add Address';
  String get paymentMethod  => isAr ? 'طريقة الدفع'            : 'Payment Method';
  String get placeOrder     => isAr ? 'تأكيد الطلب'            : 'Place Order';
  String get orderSummary   => isAr ? 'ملخص الطلب'             : 'Order Summary';
  String get continueBtn    => isAr ? 'متابعة'                 : 'Continue';
  String get back           => isAr ? 'رجوع'                   : 'Back';

  // ── Order confirmed ─────────────────────────────────────────────────────────
  String get orderConfirmed => isAr ? 'تم تأكيد طلبك! 🎉'     : 'Order Confirmed! 🎉';
  String get orderConfirmSub=> isAr ? 'سنبدأ بتجهيز طلبك قريباً وسنُعلمك عند التوصيل.' : 'We\'ll prepare your order soon and notify you when it ships.';
  String get trackOrders    => isAr ? 'تتبع طلباتي'            : 'Track My Orders';
  String get backHome       => isAr ? 'العودة للرئيسية'        : 'Back to Home';
  String get orderNum       => isAr ? 'رقم الطلب'              : 'Order Number';
  String get estimatedDel   => isAr ? 'التسليم المتوقع'        : 'Estimated Delivery';

  // ── Orders ──────────────────────────────────────────────────────────────────
  String get myOrders       => isAr ? 'طلباتي'                 : 'My Orders';
  String get allOrders      => isAr ? 'الكل'                   : 'All';
  String get activeOrders   => isAr ? 'نشطة'                   : 'Active';
  String get completedOrders=> isAr ? 'مكتملة'                 : 'Completed';
  String get noOrders       => isAr ? 'لا توجد طلبات'          : 'No orders yet';
  String get loadFailed     => isAr ? 'تعذر تحميل الطلبات'     : 'Failed to load orders';
  String get items          => isAr ? 'منتج'                   : 'item(s)';

  String statusLabel(String s) {
    switch (s) {
      case 'pending_confirmation': return isAr ? 'بانتظار التأكيد' : 'Pending Confirmation';
      case 'pending_vendor':       return isAr ? 'قيد التأكيد مع البائع' : 'Confirming with the seller';
      case 'pending':              return isAr ? 'قيد الانتظار'    : 'Pending';
      case 'paid':                 return isAr ? 'تم الدفع'        : 'Paid';
      case 'confirmed':            return isAr ? 'مؤكد'            : 'Confirmed';
      case 'processing':           return isAr ? 'قيد التجهيز'    : 'Processing';
      case 'fulfilled':            return isAr ? 'قيد التجهيز'    : 'Processing';
      case 'shipped':              return isAr ? 'في الطريق'       : 'Shipped';
      case 'out_for_delivery':     return isAr ? 'قيد التوصيل'    : 'Out for Delivery';
      case 'delivered':            return isAr ? 'تم التسليم'      : 'Delivered';
      case 'cancelled':            return isAr ? 'ملغي'            : 'Cancelled';
      case 'returned':             return isAr ? 'تم الإرجاع'      : 'Returned';
      case 'refunded':             return isAr ? 'تم استرداد المبلغ' : 'Refunded';
      case 'pending_payment':      return isAr ? 'بانتظار الدفع'   : 'Awaiting payment';
      case 'returned_to_vendor':   return isAr ? 'أُعيد إلى البائع' : 'Returned to seller';
      case 'failed':               return isAr ? 'تعذّر التوصيل'   : 'Delivery failed';
      case 'partial_return':       return isAr ? 'تم إرجاع جزء من الطلب' : 'Partly returned';
      default: return s;
    }
  }

  /// Payment status, for the ones worth telling the customer about.
  String paymentStatusLabel(String s) {
    switch (s) {
      case 'paid':             return isAr ? 'مدفوع'                     : 'Paid';
      case 'pending':          return isAr ? 'بانتظار الدفع'             : 'Awaiting payment';
      case 'refunded':         return isAr ? 'تم استرداد المبلغ'         : 'Refunded';
      case 'partial_refunded': return isAr ? 'تم استرداد جزء من المبلغ'  : 'Partly refunded';
      case 'void':             return isAr ? 'أُلغيت عملية الدفع'         : 'Payment voided';
      default: return s;
    }
  }

  /// A short line under an order that ended without a normal delivery.
  String? orderEndedNote(String s) {
    switch (s) {
      case 'failed':             return isAr ? 'لم يتم تسليم هذا الطلب.' : 'This order was not delivered.';
      case 'returned_to_vendor': return isAr ? 'لم يتم تسليم هذا الطلب، وأُعيدت منتجاته إلى البائع.' : 'This order was not delivered and its items went back to the seller.';
      case 'partial_return':     return isAr ? 'تم إرجاع بعض منتجات هذا الطلب.' : 'Some items from this order were returned.';
      default: return null;
    }
  }

  String get paymentStatusTitle  => isAr ? 'حالة الدفع'                     : 'Payment status';
  String get doorstepTitle       => isAr ? 'منتجات لم تُستلم عند التسليم'   : 'Items not accepted at delivery';
  String get doorstepNote        => isAr ? 'لا تُحتسب قيمة هذه المنتجات ضمن المبلغ المستحق.' : 'These items are not included in the amount due.';
  String get doorstepDeductionLabel => isAr ? 'منتجات لم تُستلم'           : 'Items not accepted';
  String get awaitingPaymentTitle    => isAr ? 'طلبك بانتظار إتمام الدفع'  : 'Your order is awaiting payment';
  String get awaitingPaymentSub      => isAr ? 'سنبدأ بتجهيز طلبك بعد تأكيد الدفع' : 'We will start preparing it once the payment is confirmed';
  String get confirmingWithSellerSub => isAr ? 'نتحقق من توفر المنتجات لدى البائع' : 'We are checking the items with the seller';

  // ── Browse / Search ─────────────────────────────────────────────────────────
  String get categories     => isAr ? 'الأقسام'               : 'Categories';
  String get searchHint     => isAr ? 'ابحث عن منتجات، ماركات، متاجر…' : 'Search products, brands, stores…';
  String get noResults      => isAr ? 'لا نتائج لـ'            : 'No results for';
  String get searchAnyway   => isAr ? 'ابحث على أي حال'        : 'Search anyway';
  String get trendingNow    => isAr ? 'رائج الآن'              : 'Trending Now';
  String get recentSearches => isAr ? 'عمليات البحث الأخيرة'  : 'Recent Searches';
  String get filters        => isAr ? 'الفلاتر'                : 'Filters';
  String get resetFilters   => isAr ? 'إعادة ضبط'              : 'Reset';
  String get applyFilters   => isAr ? 'تطبيق الفلاتر'          : 'Apply Filters';
  String get category       => isAr ? 'القسم'                  : 'Category';
  String get priceRange     => isAr ? 'نطاق السعر'             : 'Price Range';
  String get dealsOnly      => isAr ? 'عروض فقط'               : 'Deals Only';
  String get removeFilters  => isAr ? 'إزالة الفلاتر'          : 'Remove Filters';
  String get noResultsFound => isAr ? 'لا توجد نتائج'           : 'No results found';
  String get inStockOnly    => isAr ? 'متوفّر فقط'             : 'In Stock Only';
  String get sortBy         => isAr ? 'ترتيب حسب'              : 'Sort By';
  String get noProducts     => isAr ? 'لا توجد منتجات'         : 'No products';
  String get loadError      => isAr ? 'تعذر التحميل'           : 'Failed to load';
  String get all            => isAr ? 'الكل'                   : 'All';
  String get products       => isAr ? 'المنتجات'               : 'Products';
  String get loadMoreFailed => isAr ? 'تعذر تحميل المزيد'      : "Couldn't load more";
  String searchForQuery(String q)    => isAr ? 'ابحث عن «$q»'          : 'Search for “$q”';
  String noResultsForQuery(String q) => isAr ? 'لا توجد نتائج لبحثك «$q»' : 'No results for “$q”';

  // ── Account ─────────────────────────────────────────────────────────────────
  String get myAccount      => isAr ? 'حسابي'                  : 'My Account';
  String get signIn         => isAr ? 'تسجيل الدخول'           : 'Sign In';
  String get signOut        => isAr ? 'تسجيل الخروج'           : 'Sign Out';
  String get signInPrompt   => isAr ? 'سجّل دخولك إلى باهي'   : 'Sign in to Baahy';
  String get signInSub      => isAr ? 'احفظ مفضلتك، تتبّع طلباتك، وزامن عبر الأجهزة.' : 'Save your wishlist, track orders, and sync across devices.';
  String get myProfile      => isAr ? 'ملفي الشخصي'            : 'My Profile';
  String get myAddresses    => isAr ? 'عناويني'                : 'My Addresses';
  String get myWallet       => isAr ? 'محفظتي'                 : 'My Wallet';
  String get inviteFriends  => isAr ? 'ادعُ أصدقاءك'           : 'Invite Friends';
  String get notifications  => isAr ? 'الإشعارات'              : 'Notifications';
  String get language       => isAr ? 'اللغة'                  : 'Language';
  String get switchLang     => isAr ? 'English'                : 'العربية';
  // Seller onboarding is web-only, so this opens baahy.com/vendor/register in the browser.
  String get sellerCtaTitle => isAr ? 'بائع؟ افتح متجرك الآن'    : 'A seller? Open your store now';
  String get sellerCtaSub   => isAr ? 'بع منتجاتك على باهي — بدون رسوم تسجيل أو رسوم شهرية'
                                    : 'Sell on Baahy — no signup fee, no monthly fee';
  String get verified       => isAr ? 'موثّق'                  : 'Verified';
  String get activeOrdersLbl=> isAr ? 'طلبات نشطة'             : 'Active Orders';
  String get totalOrdersLbl => isAr ? 'إجمالي الطلبات'        : 'Total Orders';
  String get savedItems     => isAr ? 'محفوظة'                 : 'Saved';
  String get hello          => isAr ? 'أهلاً بك'              : 'Hello';

  // ── Wishlist ─────────────────────────────────────────────────────────────────
  String get wishlistTitle  => isAr ? 'المفضلة'                : 'Wishlist';
  String get wishlistEmpty  => isAr ? 'مفضلتك فارغة'           : 'Your wishlist is empty';
  String get wishlistSub    => isAr ? 'اضغط على القلب لحفظ المنتج لوقت لاحق.' : 'Tap the heart to save products for later.';
  String get priceDrops     => isAr ? 'تخفيضات الأسعار'        : 'Price Drops';
  String get priceDropBanner=> isAr ? 'انخفض سعره — أضفه قبل نفاد الكمية' : 'dropped in price — add before it sells out';
  String priceDropSavings(int count, String saved) => isAr
      ? '$count منتجات انخفضت أسعارها  •  وفّر حتى $saved'
      : '$count items on sale  •  Save up to $saved';
  String get choose         => isAr ? 'اختر'                   : 'Pick';
  String get add            => isAr ? 'أضف'                    : 'Add';
  String get soldOut        => isAr ? 'نفد'                    : 'Sold Out';

  // ── Addresses ────────────────────────────────────────────────────────────────
  String get addressesTitle => isAr ? 'عناويني'                : 'My Addresses';
  String get addNewAddress  => isAr ? 'إضافة عنوان جديد'       : 'Add New Address';
  String get defaultAddr    => isAr ? 'افتراضي'                : 'Default';
  String get setDefault     => isAr ? 'تعيين كافتراضي'         : 'Set as Default';
  String get editAddress    => isAr ? 'تعديل'                  : 'Edit';
  String get deleteAddress  => isAr ? 'حذف'                    : 'Delete';
  String get deleteAddrConf => isAr ? 'هل تريد حذف هذا العنوان؟' : 'Delete this address?';
  String get homeLabel      => isAr ? 'المنزل'                 : 'Home';
  String get officeLabel    => isAr ? 'العمل'                  : 'Office';
  String get otherLabel     => isAr ? 'أخرى'                   : 'Other';
  String get cityLabel      => isAr ? 'المدينة'                : 'City';
  String get streetLabel    => isAr ? 'الشارع والمنطقة'        : 'Street & Area';
  String get notesLabel     => isAr ? 'ملاحظات للسائق'         : 'Notes for driver';
  String get saveAddress    => isAr ? 'حفظ العنوان'            : 'Save Address';

  // ── Wallet ───────────────────────────────────────────────────────────────────
  String get walletTitle    => isAr ? 'المحفظة'                : 'Wallet';
  String get walletBalance  => isAr ? 'الرصيد المتاح'          : 'Available Balance';
  String get topUp          => isAr ? 'شحن الرصيد'             : 'Top Up';
  String get transactions   => isAr ? 'المعاملات'              : 'Transactions';
  String get noTransactions => isAr ? 'لا توجد معاملات'        : 'No transactions yet';

  // ── Notifications ────────────────────────────────────────────────────────────
  String get activity       => isAr ? 'النشاط'                 : 'Activity';
  String get markAllRead    => isAr ? 'قراءة الكل'             : 'Mark all read';
  String get upToDate       => isAr ? 'أنت على اطلاع تام.'    : 'You\'re all caught up.';
  String get notifSub       => isAr ? 'ستظهر هنا إشعارات الطلبات والعروض.' : 'Order updates and promotions will appear here.';
  String get today          => isAr ? 'اليوم'                  : 'Today';
  String get earlier        => isAr ? 'سابقاً'                 : 'Earlier';

  // ── General ──────────────────────────────────────────────────────────────────
  String get save           => isAr ? 'حفظ'                    : 'Save';
  String get close          => isAr ? 'إغلاق'                  : 'Close';
  String get loading        => isAr ? 'جارٍ التحميل…'          : 'Loading…';
  String get retry          => isAr ? 'إعادة المحاولة'         : 'Retry';
  String get error          => isAr ? 'حدث خطأ'                : 'Something went wrong';
  String get tryAgain       => isAr ? 'حاول مجدداً'            : 'Try again';
  String get errorTryAgain  => isAr ? 'حدث خطأ، حاول مجدداً'   : 'Something went wrong, try again';
  String get noInternet     => isAr ? 'لا يوجد اتصال بالإنترنت' : 'No internet connection';
  String get checkInternet  => isAr ? 'تحقق من اتصالك وحاول مجدداً' : 'Check your connection and try again';
  String get lyd            => isAr ? 'د.ل'                    : 'LD';
  String get change         => isAr ? 'تغيير'                  : 'Change';

  // ── Home extras ──────────────────────────────────────────────────────────────
  String get shopByBrand       => isAr ? 'تسوّق حسب الماركة'   : 'Shop by Brand';
  String get welcomeBaahy      => isAr ? 'أهلاً بك في باهي'    : 'Welcome to Baahy';
  String get discoverProducts  => isAr ? 'اكتشف آلاف المنتجات من متاجر ليبيا' : 'Discover thousands of products from Libya\'s stores';
  String get baahyPromise      => isAr ? 'وعد باهي'             : 'Baahy Promise';
  String get baahyPromiseSub   => isAr ? 'نختار ونخزّن ونوصّل كل طلب بأنفسنا.' : 'We hand-pick, store & deliver every order ourselves.';
  String baahyPromiseDetail(int cities) => isAr
      ? 'منتجات مفحوصة. مستودعات حقيقية. سائقو باهي في $cities مدينة. إذا حدث خطأ، نحن من يحلّه.'
      : 'Inspected products. Real warehouses. Baahy drivers in $cities cities. If something goes wrong, we fix it.';
  String get onTheWay          => isAr ? 'في الطريق'            : 'On the way';

  // ── Checkout extras ──────────────────────────────────────────────────────────
  String get pleaseSelectAddr  => isAr ? 'يرجى اختيار عنوان التوصيل' : 'Please select a delivery address';
  String get orderError        => isAr ? 'حدث خطأ، حاول مجدداً'  : 'Something went wrong, please try again';
  // `422 far_seller` at checkout: some products come from a seller too far to deliver from.
  String get farSellerRemove   => isAr ? 'احذفها من السلة'        : 'Remove them from the cart';
  String get farSellerFallback => isAr ? 'بعض المنتجات في سلتك من متجر بعيد عن عنوان التوصيل ولا يمكن توصيلها إليه.'
                                       : 'Some products in your cart come from a store too far from your delivery address to be delivered there.';
  String get whereToDeliver    => isAr ? 'أين نوصل الطلب؟'       : 'Where should we deliver?';
  String get notesOptional     => isAr ? 'ملاحظات (اختياري)'     : 'Notes (optional)';
  String get codTripiliOnly    => isAr ? 'الدفع عند الاستلام متاح فقط لمناطق طرابلس. يرجى اختيار طريقة دفع إلكترونية.' : 'Cash on delivery is available for Tripoli area only. Please choose an electronic payment method.';
  String walletCoversAll(String amt) => isAr ? 'محفظتك تغطي كامل الطلب ($amt د.ل)' : 'Your wallet covers the full order ($amt LD)';
  String walletPartial(String w, String d) => isAr ? 'محفظة: $w د.ل  +  $d د.ل' : 'Wallet: $w LD  +  $d LD';
  String walletBalanceLabel(String amt) => isAr ? 'رصيدك: $amt د.ل' : 'Balance: $amt LD';
  String get walletEmpty       => isAr ? 'رصيدك فارغ'             : 'Your wallet is empty';
  String serviceFeeN(String n) => isAr ? 'رسوم خدمة $n د.ل'      : 'Service fee $n LD';
  String get noFees            => isAr ? 'بدون رسوم'              : 'No fees';
  String get notesHint         => isAr ? 'أي تعليمات خاصة بطلبك...' : 'Any special instructions for your order...';
  String get reviewOrderTitle  => isAr ? 'مراجعة الطلب'          : 'Review Order';
  String get deliverTo         => isAr ? 'التسليم إلى'            : 'Deliver to';
  String get topUpShort        => isAr ? 'شحن الرصيد'            : 'Top Up';
  String get addrLabel         => isAr ? 'عنوان'                  : 'Address';
  String productsCountN(int n) => isAr ? 'المنتجات ($n)'          : 'Products ($n)';

  // ── Order confirmed extras ───────────────────────────────────────────────────
  String get orderDone         => isAr ? 'تم الطلب!'             : 'Order Placed!';
  String get deliveryLabel     => isAr ? 'التسليم'               : 'Delivery';
  String get paidLabel         => isAr ? 'المدفوع'               : 'Paid';
  String confirmSent(String n) => isAr
      ? 'أرسلنا رسالة تأكيد · رقم الطلب $n'
      : 'Confirmation sent · Order $n';
  String daysUnit(String d)    => isAr ? '$d يوم'                 : '$d day(s)';

  // ── Product detail extras ────────────────────────────────────────────────────
  String get notifyAvailability=> isAr ? 'سنعلمك عند توفر المنتج'  : "We'll notify you when available";
  String get requestFailed     => isAr ? 'تعذّر تسجيل الطلب، حاول مجدداً' : 'Failed to register request, try again';
  String get loadProductFailed => isAr ? 'تعذر تحميل المنتج'      : 'Failed to load product';
  // A product that is not on sale (404, or `purchasable: false`).
  String get productUnavailable     => isAr ? 'نفدت كمية هذا المنتج' : 'This product is out of stock';
  String get productUnavailableShort => isAr ? 'نفدت الكمية' : 'Out of stock';
  String get productUnavailableBody => isAr
      ? 'نعتذر، هذا المنتج غير معروض للبيع في الوقت الحالي. يمكنك تصفّح منتجات أخرى في باهي.'
      : 'Sorry, this product is not on sale at the moment. You can browse other products on Baahy.';
  String nSold(int n)          => isAr ? '$n مُباع'               : '$n sold';
  String get trustedSellers    => isAr ? 'منتجات موثوقة من بائعين معتمدين • الدفع آمن ومضمون' : 'Trusted products from verified sellers • Safe & secure payment';
  // Personal items: no change-of-mind return or exchange (2026-11-19, backend ReturnPolicy).
  String get personalItemsCartNote => isAr
      ? 'تحتوي سلتك على منتجات شخصية لا يُقبل إرجاعها أو استبدالها إلا إذا وصلت تالفة أو بها عيب، أو غير مطابقة للوصف.'
      : 'Your cart contains personal items that cannot be returned or exchanged unless they arrive damaged or defective, or not as described.';
  String get personalItemLabel     => isAr ? 'منتج شخصي' : 'Personal item';
  String get personalNoExchange    => isAr ? 'المنتجات الشخصية لا تُستبدل' : 'Personal items cannot be exchanged';
  String get soldByBaahy       => isAr ? 'يُباع ويُسلَّم عبر باهي'  : 'Sold & delivered by Baahy';
  String get qualityChecked    => isAr ? 'مفحوص الجودة · مخزَّن في مستودعنا بطرابلس' : 'Quality checked · Stored in our Tripoli warehouse';
  String get deliveredDirect   => isAr ? 'يُوصَّل مباشرةً من مستودعات باهي' : 'Delivered from Baahy warehouses';
  String get frequentlyBought  => isAr ? 'تُشترى عادةً معاً'      : 'Frequently Bought Together';
  String totalForN(int n)      => isAr ? 'الإجمالي لـ $n منتج'    : 'Total for $n item(s)';
  String addNToCart(int n)     => isAr ? 'أضف $n للسلة'           : 'Add $n to Cart';
  String reviewsCountN(int n)  => isAr ? 'التقييمات ($n)'          : 'Reviews ($n)';
  String get seeAllReviews     => isAr ? 'الكل ←'                 : 'See all →';
  String basedOnN(int n)       => isAr ? 'بناءً على $n تقييم موثّق' : 'Based on $n verified review(s)';
  String deliveryToCity(String c) => isAr ? 'التوصيل إلى $c' : 'Delivery to ${translateCity(c)}';
  String get visitStore        => isAr ? 'زيارة المتجر'            : 'Visit Store';
  String get priceLabel       => isAr ? 'السعر'                   : 'Price';

  // ── Search extras ────────────────────────────────────────────────────────────
  String get seeAllResultsFor  => isAr ? 'عرض كل النتائج لـ'      : 'See all results for';

  // ── Reviews extras ───────────────────────────────────────────────────────────
  String get loadReviewsFailed => isAr ? 'تعذر تحميل التقييمات'   : 'Failed to load reviews';
  String noReviewsForN(int n)  => isAr ? 'لا توجد تقييمات لـ $n نجوم' : 'No $n-star reviews';
  String get reviewSent        => isAr ? 'شكراً! تم إرسال تقييمك' : 'Thank you! Review submitted';
  String get writeYourReview   => isAr ? 'اكتب تقييمك'            : 'Write Your Review';
  String get shareThoughtsHint => isAr ? 'شارك رأيك في هذا المنتج...' : 'Share your thoughts on this product...';
  String get publishReview     => isAr ? 'نشر التقييم'             : 'Submit Review';
  String reviewCountN(int n)   => isAr ? '$n تقييم'                : '$n review(s)';
  String get shopReply         => isAr ? 'رد المتجر'               : "Shop's reply";

  // ── Referral extras ──────────────────────────────────────────────────────────
  String get inviteTitle       => isAr ? 'ادعُ أصدقاءك'           : 'Invite Your Friends';
  String get howItWorks        => isAr ? 'كيف يعمل'               : 'How it Works';
  String get yourCode          => isAr ? 'كودك'                   : 'Your Code';
  String get copied            => isAr ? 'نُسخ'                   : 'Copied';
  String get copyBtn           => isAr ? 'نسخ'                    : 'Copy';
  String get orShareVia        => isAr ? 'أو شارك عبر'            : 'Or share via';
  String get whatsapp          => isAr ? 'واتساب'                  : 'WhatsApp';
  String get viaSMS            => isAr ? 'رسالة'                   : 'Message';
  String get moreOptions       => isAr ? 'المزيد'                  : 'More';
  // A gift of 0 is never promised («0 د.ل»): a friend's 0 or the inviter's 0 leaves that sentence out.
  String referralSubtitle(int friendGets, int youGet, int minOrder) => youGet <= 0
      ? (friendGets <= 0
          ? (isAr ? 'شارك كودك مع أصدقائك.' : 'Share your code with friends.')
          : isAr
          ? 'شارك كودك — يحصل صديقك على $friendGets د.ل في محفظته بعد توصيل طلبه الأول.'
          : 'Share your code — your friend gets $friendGets LD in their wallet after their first order is delivered.')
      : friendGets <= 0
      ? (isAr
          ? 'شارك كودك مع أصدقائك، وتحصل على $youGet د.ل بعد أول طلب لصديقك بقيمة $minOrder د.ل أو أكثر ويتم استلامه.'
          : 'Share your code with friends, and you get $youGet LD after a friend\'s first order of $minOrder LD or more is delivered.')
      : isAr
      ? 'شارك كودك — يحصل صديقك على $friendGets د.ل في محفظته بعد توصيل طلبه الأول، وتحصل أنت على $youGet د.ل بعد أول طلب له بقيمة $minOrder د.ل أو أكثر ويتم استلامه.'
      : 'Share your code — your friend gets $friendGets LD in their wallet after their first order is delivered, and you get $youGet LD after their first order of $minOrder LD or more is delivered.';
  String get referralStep1     => isAr ? 'شارك كودك مع صديق'      : 'Share your code with a friend';
  String referralStep2(int friendGets) => friendGets <= 0
      ? (isAr ? 'ينضم صديقك إلى باهي ويُتمّ طلبه الأول' : 'Your friend joins Baahy and places a first order')
      : isAr
      ? 'ينضم صديقك ويحصل على $friendGets د.ل في محفظته بعد توصيل طلبه الأول'
      : 'Your friend joins and gets $friendGets LD in their wallet after their first order is delivered';
  String referralStep3(int youGet, int minOrder) => isAr
      ? 'بعد أول طلب له بقيمة $minOrder د.ل أو أكثر واستلامه، تحصل أنت على $youGet د.ل'
      : 'After their first order of $minOrder LD or more is delivered, you get $youGet LD';
  String get statInvited       => isAr ? 'دعوة'                    : 'Invites';
  String get statJoined        => isAr ? 'انضموا'                  : 'Joined';
  String get statEarned        => isAr ? 'ربحت'                    : 'Earned';
  String get lydUnit           => isAr ? 'د.ل'                     : 'LD';
  String referralShareWhatsApp(String code, int amount) => amount <= 0
      ? (isAr
          ? 'جرّب تطبيق باهي للتسوق! سجّل بكودي $code: خصم على طلبك الأول 🛍️'
          : 'Try the Baahy shopping app! Sign up with my code $code: a discount on your first order 🛍️')
      : isAr
      ? 'جرّب تطبيق باهي للتسوق! سجّل بكودي $code: خصم على طلبك الأول، و$amount د.ل في محفظتك بعد توصيله 🛍️'
      : 'Try the Baahy shopping app! Sign up with my code $code: a discount on your first order, and $amount LD in your wallet once it is delivered 🛍️';
  String referralShareSMS(String code, int amount) => amount <= 0
      ? (isAr ? 'كود باهي: $code · خصم على طلبك الأول' : 'Baahy code: $code · a discount on your first order')
      : isAr
      ? 'كود باهي: $code · $amount د.ل في محفظتك بعد توصيل طلبك الأول'
      : 'Baahy code: $code · $amount LD in your wallet after your first order is delivered';
  String referralShareGeneral(String code, int amount) => amount <= 0
      ? (isAr
          ? 'جرّب تطبيق باهي للتسوق! سجّل بكودي $code: خصم على طلبك الأول'
          : 'Try the Baahy shopping app! Sign up with my code $code: a discount on your first order')
      : isAr
      ? 'جرّب تطبيق باهي للتسوق! سجّل بكودي $code: خصم على طلبك الأول، و$amount د.ل في محفظتك بعد توصيله'
      : 'Try the Baahy shopping app! Sign up with my code $code: a discount on your first order, and $amount LD in your wallet once it is delivered';

  // ── Onboarding extras ────────────────────────────────────────────────────────
  String get startShopping     => isAr ? 'ابدأ التسوق'            : 'Start Shopping';
  String versionN(String v)    => isAr ? 'الإصدار $v'             : 'Version $v';
  String get addingToCart      => isAr ? 'جارٍ إضافة المنتجات إلى السلة...' : 'Adding items to cart...';
  String get noItemsInStock    => isAr ? 'نفدت كمية المنتجات' : 'Items are out of stock';
  String get reorder           => isAr ? 'إعادة الطلب'            : 'Reorder';
  String get downloadInvoice   => isAr ? 'تنزيل الفاتورة'         : 'Download Invoice';
  String get pleaseSelectPayment => isAr ? 'يرجى اختيار طريقة الدفع' : 'Please select a payment method';
  String get skipBtn           => isAr ? 'تخطي'                   : 'Skip';
  String get saveForLater      => isAr ? 'احفظ لاحقاً'           : 'Save for Later';
  String get savedToWishlist   => isAr ? 'تمت الإضافة للمفضلة'   : 'Saved to Wishlist';
  String get viewAllProducts   => isAr ? 'عرض الكل'               : 'View All';
  String get daysLabel         => isAr ? 'يوم'                    : 'day(s)';
  String orderNumber(String n) => isAr ? 'الطلب $n'               : 'Order $n';
  String get orderDetails      => isAr ? 'تفاصيل الطلب'           : 'Order Details';
  String get loadOrderFailed   => isAr ? 'تعذر تحميل الطلب'       : 'Failed to load order';
  String get orderStatus       => isAr ? 'حالة الطلب'             : 'Order Status';
  String get subtotalOrder     => isAr ? 'المجموع الفرعي'         : 'Subtotal';
  String get shippingLabel     => isAr ? 'التوصيل'               : 'Delivery';
  String get discountLabel     => isAr ? 'الخصم'                  : 'Discount';
  String get totalLabel        => isAr ? 'الإجمالي'               : 'Total';
  String get returnItems       => isAr ? 'إرجاع منتجات'           : 'Return Items';
  String get orderHelp         => isAr ? 'مساعدة بخصوص هذا الطلب' : 'Help with this order';
  String get inDelivery        => isAr ? 'قيد التوصيل'            : 'Out for Delivery';
  String get stepPending       => isAr ? 'تم استلام الطلب'        : 'Order Received';
  String get stepConfirmed     => isAr ? 'تم التأكيد'             : 'Confirmed';
  String get stepProcessing    => isAr ? 'قيد التجهيز'            : 'Processing';
  String get stepShipped       => isAr ? 'في الطريق'              : 'On the Way';
  String get stepDelivered     => isAr ? 'تم التسليم'             : 'Delivered';
  String get deliveryPromise   => isAr ? 'طلبك في الطريق إليك'    : 'Your order is on the way';
  // Baahy's own driver while he has the order (GET /orders/{id} → delivery_driver).
  String driverOnTheWay(String name) => isAr ? 'مندوب التوصيل $name في الطريق إليك' : '$name is on the way';
  String get driverHasOrder    => isAr ? 'يحمل طلبك الآن'         : 'Your Baahy driver has your order';
  // Order page: top card, status line, live map, driver card (Emad 2026-11-28; studio board copy table, draft).
  String get statusHistoryShow => isAr ? 'عرض سجل الحالة'         : 'Show status history';
  String get statusHistoryHide => isAr ? 'إخفاء سجل الحالة'       : 'Hide status history';
  String get heroPreparingSub  => isAr ? 'بدأنا بتجهيز طلبك، ويصلك إشعار عند خروجه للتوصيل' : 'We\'ve started preparing your order; you\'ll be notified when it leaves for delivery';
  String get heroCollectedTitle => isAr ? 'استلم المندوب طلبك'    : 'Your driver has your order';
  String get heroCollectedSub  => isAr ? 'يبدأ توصيله إليك قريباً' : 'Delivery to you starts soon';
  String get heroOnWayTitle    => isAr ? 'طلبك في الطريق إليك'    : 'Your order is on its way';
  String get heroOnWaySub      => isAr ? 'المندوب متّجه إليك الآن' : 'Your driver is heading to you now';
  String get heroDeliveredTitle => isAr ? 'تم تسليم طلبك'         : 'Your order was delivered';
  /// «السبت 28 نوفمبر · 4:12 م» / «Sat 28 Nov · 4:12 PM» (Western digits, as across the app).
  String dayDateTime(DateTime t) {
    const daysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final mm = t.minute.toString().padLeft(2, '0');
    return isAr
        ? '${daysAr[t.weekday - 1]} ${t.day} ${monthsAr[t.month - 1]} · $h12:$mm ${t.hour < 12 ? 'ص' : 'م'}'
        : '${daysEn[t.weekday - 1]} ${t.day} ${monthsEn[t.month - 1]} · $h12:$mm ${t.hour < 12 ? 'AM' : 'PM'}';
  }
  String liveEta(int n)        => isAr ? 'يصلك خلال ~$n دقيقة'     : 'Arrives in ~$n min';
  String get liveOnTheWay      => isAr ? 'المندوب في الطريق إليك' : 'Your driver is on the way';
  String get liveSub           => isAr ? 'المندوب في الطريق إليك · يتحدّث الموقع كل 15 ثانية' : 'Your driver is on the way · location updates every 15 s';
  String get liveLocating      => isAr ? 'جارٍ تحديد موقع المندوب…' : 'Locating your driver…';
  String km(String x)          => isAr ? '$x كم'                  : '$x km';
  String get driverRole        => isAr ? 'مندوب التوصيل'          : 'Your driver';
  String get driverCollected   => isAr ? 'استلم طلبك من المتجر'   : 'Collected your order from the store';
  String get driverOnWayToYou  => isAr ? 'في الطريق إليك'         : 'On the way to you';
  /// The driver profile's vehicle (car | motorcycle); null when unknown, and the card leaves it out.
  String? vehicleLabel(String? v) => switch (v) {
    'car' => isAr ? 'سيارة' : 'Car',
    'motorcycle' => isAr ? 'دراجة نارية' : 'Motorcycle',
    _ => null,
  };
  String get callDriver        => isAr ? 'اتصال'                  : 'Call';
  String get messageDriver     => isAr ? 'رسالة'                  : 'Message';
  String driverWaText(String n) => isAr ? 'السلام عليكم، بخصوص طلبي رقم $n' : 'Hello, about my order $n';
  String get couldNotOpenApp   => isAr ? 'تعذر فتح التطبيق'       : 'Could not open the app';
  String get cartUpdateTitle   => isAr ? 'تحديث السلة'            : 'Cart Update';
  String get itemsUnavailable  => isAr ? 'المنتجات التالية نفدت من المخزون:' : 'The following items are sold out:';
  String get priceChangedItems => isAr ? 'تغير سعر المنتجات التالية:' : 'Prices changed for the following items:';
  String get removeAndContinue => isAr ? 'إزالة والمتابعة'        : 'Remove & Continue';
  String get willRemoveUnavailable => isAr ? 'سيتم إزالة المنتجات غير المتاحة والمتابعة.' : 'Unavailable items will be removed before continuing.';
  String get continueUpdatedPrices => isAr ? 'هل تريد المتابعة بالأسعار المحدّثة؟' : 'Continue with updated prices?';
  String get profileUpdated    => isAr ? 'تم تحديث البيانات'      : 'Profile updated';
  String get editProfileTitle  => isAr ? 'تعديل الملف الشخصي'     : 'Edit Profile';
  String get nameLabel         => isAr ? 'الاسم'                  : 'Name';
  String get fullNameHint      => isAr ? 'اسمك الكامل'            : 'Your full name';
  String get saveChanges       => isAr ? 'حفظ التغييرات'          : 'Save Changes';
  String get freeShipTag       => isAr ? 'شحن'                    : 'Free Ship';
  String get loadAddressesFailed => isAr ? 'تعذر تحميل العناوين'  : 'Failed to load addresses';
  String get deleteAddrTitle   => isAr ? 'حذف العنوان'            : 'Delete Address';
  // Account deletion (App Store / Play Store requirement)
  String get deleteAccount     => isAr ? 'حذف الحساب'             : 'Delete Account';
  String get deleteAccountTitle => isAr ? 'حذف حسابك نهائياً؟'    : 'Permanently delete your account?';
  String get deleteAccountBody => isAr
      ? 'سيتم حذف حسابك وبياناتك الشخصية وطلباتك ومحفظتك ومكافآتك بشكل نهائي. لا يمكن التراجع عن هذا الإجراء.'
      : 'Your account, personal data, orders, wallet balance and rewards will be permanently deleted. This cannot be undone.';
  String get deleteAccountConfirm => isAr ? 'نعم، احذف حسابي'     : 'Yes, delete my account';
  String get deleteAccountCancel  => isAr ? 'إلغاء'               : 'Cancel';
  String get deleteAccountFailed  => isAr ? 'تعذّر حذف الحساب، حاول لاحقاً' : 'Could not delete account, please try again';
  String get deleteAccountDone    => isAr ? 'تم حذف حسابك'        : 'Your account has been deleted';
  String get storeLabel        => isAr ? 'المتجر'                 : 'Store';
  String get storeProducts     => isAr ? 'منتجات المتجر'          : 'Store Products';
  String get storesTab         => isAr ? 'المتاجر'               : 'Stores';
  String get categoriesTab     => isAr ? 'التصنيفات'             : 'Categories';
  String get searchStoreHint   => isAr ? 'ابحث عن متجر…'         : 'Search for a store…';
  String get noStoresFound     => isAr ? 'لا توجد متاجر مطابقة'  : 'No matching stores';
  String get loadStoresFailed  => isAr ? 'تعذّر تحميل المتاجر'   : 'Could not load stores';
  String storeProductsN(int n) => isAr ? '$n منتج'                : '$n products';
  String resultsCountN(int n)  => isAr ? '$n منتج'                : (n == 1 ? '1 product' : '$n products');
  String get searchInStoreHint => isAr ? 'ابحث في المتجر…'       : 'Search this store…';
  String get sortLatest        => isAr ? 'الأحدث'                : 'Newest';
  String get sortPopular       => isAr ? 'الأكثر مبيعاً'         : 'Best selling';
  String get sortPriceAsc      => isAr ? 'الأرخص'                : 'Price: low to high';
  String get sortPriceDesc     => isAr ? 'الأغلى'                : 'Price: high to low';
  String get priceFrom         => isAr ? 'من'                    : 'From';
  String get priceTo           => isAr ? 'إلى'                   : 'To';
  String reviewsN(int n)       => isAr ? '($n تقييم)'            : '($n reviews)';
  String get loadProductsFailed => isAr ? 'تعذّر تحميل المنتجات' : 'Failed to load products';
  String get noProductsNow     => isAr ? 'لا توجد منتجات حالياً' : 'No products available';
  String get noResultsForFilters => isAr ? 'لا توجد نتائج لهذه الفلاتر' : 'No results for these filters';
  String get clearFilters      => isAr ? 'مسح الفلاتر'            : 'Clear filters';
  String get baahyWallet       => isAr ? 'محفظة باهي'             : 'Baahy Wallet';
  String get walletHistory     => isAr ? 'السجل'                  : 'History';
  String get availableBalance  => isAr ? 'الرصيد المتاح'          : 'Available Balance';
  String get topUpWallet       => isAr ? 'شحن الرصيد'             : 'Top Up';
  String get sendMoney         => isAr ? 'إرسال'                  : 'Send';
  String get returnReason      => isAr ? 'ما سبب الإرجاع؟'        : 'Reason for return?';
  String get additionalNotes   => isAr ? 'ملاحظات إضافية (اختياري)' : 'Additional notes (optional)';
  String get productPhotos     => isAr ? 'صور المنتج (اختياري)'   : 'Product photos (optional)';
  String get addPhoto          => isAr ? 'إضافة'                  : 'Add';
  String get returnSubmitted   => isAr ? 'تم تقديم طلب الإرجاع'  : 'Return Request Submitted';
  String get refundTo          => isAr ? 'سيعاد الاسترداد إلى'   : 'Refund will be sent to';
  String get baahyWalletInstant => isAr ? 'محفظة باهي (فوري)'    : 'Baahy Wallet (instant)';
  String quantityN(int n)      => isAr ? 'الكمية: $n'             : 'Qty: $n';
  String get loadReturnFailed  => isAr ? 'تعذر تحميل المنتجات'   : 'Failed to load products';
  String get next              => isAr ? 'التالي'                 : 'Next';
  String get done              => isAr ? 'تم'                     : 'Done';
  String get youMayAlsoLike    => isAr ? 'قد يعجبك أيضاً'        : 'You May Also Like';
  String get viewMore          => isAr ? 'عرض المزيد'             : 'View More';
  String get locationFailed    => isAr ? 'تعذّر تحديد الموقع'    : 'Failed to detect location';
  String get selectCityAndStreet => isAr ? 'يرجى اختيار المدينة وإدخال الشارع' : 'Please select a city and enter the street';
  String get tapToOpenMap      => isAr ? 'اضغط لفتح الخريطة وتحديد مدينتك' : 'Tap to open map and set your location';
  String get setAsDefault      => isAr ? 'تعيين كعنوان افتراضي'  : 'Set as default address';
  String get selectCity        => isAr ? 'اختر مدينة'             : 'Select City';
  String get faqTitle          => isAr ? 'الأسئلة الشائعة'        : 'FAQ';
  String get contactUs         => isAr ? 'تواصل معنا'             : 'Contact Us';
  String get hereToHelp        => isAr ? 'نحن هنا لمساعدتك'      : 'We\'re here to help';
  String get supportAvailable  => isAr ? 'فريق الدعم متاح 7 أيام في الأسبوع' : 'Support team available 7 days a week';
  String get discoverCategories=> isAr ? 'تسوّق أحدث المنتجات من مختلف الفئات' : 'Shop the latest products across all categories';

  // ── Browse ───────────────────────────────────────────────────────────────────
  String get sneakPeek         => isAr ? 'الأكثر رواجًا'           : 'Most Popular';

  // ── Tier / Loyalty ───────────────────────────────────────────────────────────
  String get tierLevel          => isAr ? 'مستوى الولاء'           : 'Loyalty Tier';
  String get silverTier         => 'Gold';
  String get goldTier           => 'Platinum';
  String get platinumTier       => 'Black';
  String get bronzeTier         => 'Silver';
  String get noTier             => isAr ? 'بدون مستوى'             : 'No Tier';
  String get ordersToNextTier   => isAr ? 'طلب للمستوى التالي'     : 'orders to next tier';
  String get spendToNextTier    => isAr ? 'د.ل للمستوى التالي'     : 'LD to next tier';
  String get nextMilestone      => isAr ? 'المكافأة القادمة'        : 'Next Milestone';
  String get keepShopping       => isAr ? 'واصل التسوق'             : 'Keep Shopping';
  String get topTier            => isAr ? 'أعلى مستوى 💎'          : 'Top Tier 💎';
  String get seasonalBannerDefault => isAr ? 'كاش باك مضاعف'       : 'Double Cashback';
  String get addBirthday        => isAr ? 'أضف تاريخ ميلادك'       : 'Add your birthday';
  String get birthdayRewardHint => isAr ? 'احصل على مكافأة في عيد ميلادك' : 'Get a reward on your birthday';
  String get birthdayLabel      => isAr ? 'تاريخ الميلاد'           : 'Birthday';

  // ── Rewards onboarding ────────────────────────────────────────────────────────
  String get onbRewardsHeadline1 => isAr ? 'تسوّق'                       : 'Shop';
  String get onbRewardsHeadline2 => isAr ? 'واكسب'                        : 'and earn';
  String get onbCashbackTitle    => isAr ? 'استرداد نقدي على كل طلب'      : 'Cashback on every order';
  String onbCashbackSub(String rate) => isAr ? 'حتى $rate% تُضاف لمحفظتك تلقائياً' : 'Up to $rate% added to your wallet automatically';
  String get onbTiersTitle       => 'Silver · Gold · Platinum · Black';
  String get onbTiersSub         => isAr ? 'كلما تسوّقت أكثر — مزايا أكبر وكاش باك أعلى' : 'The more you shop — bigger perks and higher cashback';
  String get onbReferralTitle    => isAr ? 'ادعُ صديقاً واكسبا معاً'      : 'Invite a friend, both earn';
  String onbReferralSub(String amount) => isAr ? 'كل منكما يحصل على $amount د.ل عند أول توصيل' : 'You each get $amount LD on first delivery';
  String get nextBtn             => isAr ? 'التالي'                       : 'Next';
  String get rewardsArrived      => isAr ? 'برنامج الولاء وصل!'           : 'Loyalty program is here!';
  String get discoverBenefits    => isAr ? 'اكتشف مزاياك'                 : 'Discover your perks';
  String get startShoppingNow    => isAr ? 'ابدأ التسوق الآن'              : 'Start shopping now';
  String get currentTierLabel    => isAr ? 'مستواك الحالي'                 : 'Your current tier';
  String get startYourJourney    => isAr ? 'ابدأ رحلتك'                    : 'Start your journey';
  String get hubProgressTitle    => isAr ? 'التقدم للمستوى التالي'          : 'Progress to next tier';
  String get hubOrders           => isAr ? 'الطلبات'                       : 'Orders';
  String get hubSpend            => isAr ? 'الإنفاق'                       : 'Spend';
  String get hubBothRequired     => isAr ? 'يجب تحقيق الشرطين معاً للترقية' : 'Both conditions required to level up';
  String get hubBenefitsTitle    => isAr ? 'مزايا كل مستوى'                : 'Tier benefits';
  String get hubMilestonesTitle  => isAr ? 'مكافآت الطلبات'                : 'Order rewards';
  String get hubInviteTitle      => isAr ? 'ادعُ أصدقاءك واكسب'            : 'Invite friends, earn together';
  String get hubCashbackHowTitle => isAr ? 'كيف يعمل الاسترداد النقدي؟'   : 'How does cashback work?';
  String get hubCashbackStep1    => isAr ? 'اطلب أي منتج بقيمة 80 د.ل فأكثر' : 'Place any order of 80 LD or more';
  String get hubCashbackStep2    => isAr ? 'استلم طلبك — يُحسب الاسترداد تلقائياً' : 'Receive your order — cashback is calculated automatically';
  String get hubCashbackStep3    => isAr ? 'يُضاف المبلغ لمحفظتك مباشرة'  : 'Amount is added to your wallet instantly';
  String get hubCashbackNote     => isAr ? '* النسبة تزداد مع ارتقائك في المستويات' : '* Rate increases as you level up';
  String get hubCompleted        => isAr ? 'مكتمل ✓'                       : 'Done ✓';
  String get cashbackLabel       => isAr ? 'كاش باك'                       : 'Cashback';
  String orderCashbackEarn(String cashback, String points) => isAr
      ? 'ستكسب $cashback د.ل كاش باك من هذا الطلب'
      : "You'll earn $cashback LD cashback on this order";

  String nudgeMilestone1(String amount) => isAr ? 'أكمل طلباً واحداً واحصل على $amount د.ل بعد الاستلام' : 'Complete 1 order and get $amount LD after receipt';
  String nudgeMilestone2(String amount) => isAr ? 'أكمل طلبين واحصل على $amount د.ل بعد الاستلام'    : 'Complete 2 orders and get $amount LD after receipt';
  String nudgeNoTier(int orders, String spend) => isAr ? 'تسوّق $orders طلبات بـ $spend د.ل للوصول لمستوى Gold' : 'Place $orders orders & spend $spend LD to reach Gold';
  String nudgeSilver(int orders, String spend) => isAr ? 'مستواك Gold — $orders طلب و $spend د.ل من Platinum'       : 'Gold — $orders orders & $spend LD from Platinum';
  String nudgeGold(int orders, String spend)   => isAr ? 'مستواك Platinum — $orders طلب و $spend د.ل من Black'    : 'Platinum — $orders orders & $spend LD from Black';
  String nudgePlatinum(String cashback)        => isAr ? 'أعلى مستوى 💎 — تمتع بـ $cashback% استرداد نقدي على كل طلب' : 'Top tier 💎 — enjoy $cashback% cashback on every order';
  String nudgeCashback(String pct)             => isAr ? 'تحصل على $pct% استرداد نقدي مع كل طلب'   : 'Earn $pct% cashback on every order';
  String nudgeReferral(String amount)          => isAr ? 'ادعُ صديقاً واكسب $amount د.ل'            : 'Invite a friend & earn $amount LD';
  String nudgeWallet(String balance)           => isAr ? 'رصيد محفظتك $balance د.ل — استخدمه الآن' : 'You have $balance LD in wallet — use it now';
  String nudgePending(String amount)           => isAr ? '$amount د.ل مكافآت في انتظار التأكيد'     : '$amount LD rewards pending';

  // ── AI Assistant ─────────────────────────────────────────────────────────────
  String get assistantTitle    => 'baahyAi';
  String get assistantGreeting => isAr ? 'كيف يمكنني مساعدتك اليوم؟' : 'How can I help you today?';
  String get assistantInputHint=> isAr ? 'اكتب رسالتك...'         : 'Type your message...';
  String get assistantLimitHit => isAr ? 'استنفدت رصيدك من المحادثات اليوم.' : 'You\'ve reached your daily limit.';
  String get assistantWhatsapp => isAr ? 'تواصل مع الدعم على واتساب' : 'Contact support on WhatsApp';
  String get assistantError    => isAr ? 'حدث خطأ، حاول مجدداً'  : 'Something went wrong, try again';
  String get browseCategories  => isAr ? 'تصفح الأقسام'           : 'Browse Categories';
  String get askAssistant      => isAr ? 'اسأل المساعد الذكي'     : 'Ask AI Assistant';

  // ── Product detail extras ─────────────────────────────────────────────────────
  String lowStockN(int n)      => isAr ? 'تبقّى $n فقط'            : 'Only $n left';
  String get trustAuthentic    => isAr ? 'منتجات أصلية'            : 'Authentic';
  String get trustReturn       => isAr ? 'إرجاع واستبدال'          : 'Returns';
  String get trustPayment      => isAr ? 'الدفع عند الاستلام'      : 'Cash on Delivery';
  String get trustDelivery     => isAr ? 'توصيل سريع'              : 'Fast Delivery';
  String get trustWarranty     => isAr ? 'ضمان المنتج'             : 'Warranty';
  String get saveAmountPrefix  => isAr ? 'وفّر'                    : 'Save';

  // ── Account extras ──────────────────────────────────────────────────────────
  String get inviteEarnBadge   => isAr ? 'احصل على 10 د.ل'         : 'Get 10 LD';

  // ── Address extras ──────────────────────────────────────────────────────────
  String get editLabel         => isAr ? 'تعديل'                   : 'Edit';
  String get makeDefaultLabel  => isAr ? 'اجعله افتراضياً'         : 'Set as Default';
  String get libyaLandmarkTip  => isAr
      ? 'في ليبيا، المعالم تساعد سائقينا في الوصول إليك بسرعة. أضف مسجداً قريباً أو مخبزاً أو متجراً.'
      : 'In Libya, landmarks help our drivers find you faster. Add a nearby mosque, bakery, or store.';
  String translateAddrLabel(String raw) {
    if (isAr) return raw;
    if (raw == 'المنزل' || raw == 'Home') return 'Home';
    if (raw == 'المكتب' || raw == 'Office') return 'Office';
    if (raw == 'آخر' || raw == 'أخرى' || raw == 'Other') return 'Other';
    return raw;
  }

  // ── Checkout extras ─────────────────────────────────────────────────────────
  String get subtotalLabel     => isAr ? 'المجموع الفرعي'          : 'Subtotal';
  String get shippingCost      => isAr ? 'التوصيل'                : 'Delivery';
  String get couponDiscount    => isAr ? 'خصم الكوبون'             : 'Coupon Discount';
  String get orderTotal        => isAr ? 'الإجمالي'                : 'Total';
  String get freeText          => isAr ? 'مجاني'                   : 'Free';
  /// Shown for a coupon whose benefit IS the delivery — it discounts nothing, so without
  /// its own line the code would look like it did nothing at all.
  String get freeDeliveryOffer => isAr ? 'توصيل مجاني'             : 'Free delivery';

  // ── Wallet ───────────────────────────────────────────────────────────────────
  String get chargeWallet      => isAr ? 'شحن الرصيد'              : 'Charge';

  // ── Contact screen ────────────────────────────────────────────────────────────
  String get whatsappLabel     => isAr ? 'واتساب'                  : 'WhatsApp';
  String get phoneLabel        => isAr ? 'هاتف'                    : 'Phone';
  String get emailLabel        => isAr ? 'البريد الإلكتروني'       : 'Email';
  String get orderComplaintTip => isAr
      ? 'لشكاوى الطلبات، يرجى فتح الطلب من صفحة "طلباتي" والضغط على "مساعدة" للحصول على دعم أسرع.'
      : 'For order issues, open the order from "My Orders" and tap "Help" for faster support.';

  // ── Static policy fallbacks (used when backend has no EN content) ─────────────
  String get privacyPolicyEn => '''Baahy is committed to protecting your privacy. We collect the information you provide voluntarily (name, phone number, address) solely to deliver our service.

We do not share your data with third parties except for delivery and order fulfillment purposes.

We retain your data as long as your account is active. You may request account deletion at any time by contacting support.

We use SSL encryption to protect your data during transmission.

Contact: support@baahy.com''';

  String get termsOfServiceEn => '''By using the Baahy app, you agree to the following terms:

Permitted Use: The app is for personal shopping use only.

Orders: Once confirmed, an order becomes binding. The store reserves the right to cancel in rare cases with a full refund.

Pricing: Prices are in Libyan Dinar and subject to change without notice. The price at confirmation time is binding.

Liability: Baahy is an intermediary between merchants and customers. The merchant bears responsibility for the product and its quality.

Account Termination: We reserve the right to suspend any account that violates these terms.''';

  // ── City translation ─────────────────────────────────────────────────────────
  String translateCity(String city) {
    if (isAr) return city;
    const map = <String, String>{
      'طرابلس': 'Tripoli',
      'بنغازي': 'Benghazi',
      'مصراتة': 'Misrata',
      'الزاوية': 'Zawia',
      'سرت': 'Sirte',
      'درنة': 'Derna',
      'البيضاء': 'Al-Bayda',
      'الخمس': 'Khoms',
      'زليتن': 'Zliten',
      'تاجوراء': 'Tajura',
      'جنزور': 'Janzour',
      'قرجي': 'Gurji',
      'غريان': 'Gharyan',
      'ترهونة': 'Tarhuna',
      'أجدابيا': 'Ajdabiya',
      'الزنتان': 'Zintan',
      'كل ليبيا': 'All Libya',
      'ليبيا': 'Libya',
    };
    return map[city] ?? city;
  }

  // ── Social Friends ────────────────────────────────────────────────────────────
  String get friends              => isAr ? 'الأصدقاء'                    : 'Friends';
  String get myFriends            => isAr ? 'أصدقائي'                     : 'My Friends';
  String get friendRequests       => isAr ? 'الطلبات'                     : 'Requests';
  String get addFriend            => isAr ? 'إضافة صديق'                  : 'Add Friend';
  String get removeFriend         => isAr ? 'إزالة الصديق'                : 'Remove Friend';
  String get friendRequestSent    => isAr ? 'تم إرسال طلب الصداقة'        : 'Friend Request Sent';
  String get privacySettings      => isAr ? 'إعدادات الخصوصية'           : 'Privacy Settings';
  String get myQrCode             => isAr ? 'كود QR الخاص بي'             : 'My QR Code';
  String get chooseUsername       => isAr ? 'اختر اسم مستخدم'             : 'Choose Username';
  String get usernameHint         => isAr ? 'اسم المستخدم'                : 'Username';
  String get wishlistPrivacy      => isAr ? 'قائمة الرغبات'               : 'Wishlist';
  String get purchasesPrivacy     => isAr ? 'المشتريات'                   : 'Purchases';
  String get reviewsPrivacy       => isAr ? 'التقييمات'                   : 'Reviews';
  String get tierPrivacy          => isAr ? 'درجة العضوية'                : 'Tier Badge';
  String get friendsCard          => isAr ? 'الأصدقاء'                    : 'Friends';

  // ── Checkout / orders (2026-10-16) ───────────────────────────────────────────
  String get okGotIt              => isAr ? 'حسناً'                        : 'OK';
  String get paymentReviewTitle   => isAr ? 'دفعتك قيد المراجعة'          : 'Your payment is under review';
  String get paymentReviewDefault => isAr
      ? 'تم استلام دفعتك وهي قيد المراجعة. سيتواصل معك فريق الدعم قريباً — لا تُعِد الدفع.'
      : 'We received your payment and it is under review. Our support team will contact you soon — please do not pay again.';
  String get paymentStillChecking => isAr
      ? 'لم يصلنا تأكيد الدفع بعد. إذا كنت قد دفعت، فسيُؤكَّد طلبك تلقائياً — لا تدفع مرة أخرى.'
      : 'We have not received the payment confirmation yet. If you paid, your order will be confirmed automatically — do not pay again.';
  String get paymentConfirmedOrder => isAr ? 'تم تأكيد دفعتك وطلبك'        : 'Your payment and order are confirmed';
  String get pricesUpdatedNotice  => isAr
      ? 'تم تحديث أسعار بعض المنتجات في سلتك. راجع المجموع ثم اضغط تأكيد الطلب مرة ثانية.'
      : 'Some prices in your cart were updated. Check the total, then tap Place Order again.';
  String get cityNotServed        => isAr
      ? 'لا يوجد توصيل لهذه المدينة حالياً — اختر عنواناً آخر'
      : 'We do not deliver to this city yet — choose another address';
  String get cityMissing          => isAr
      ? 'مدينة هذا العنوان غير محددة — اضغط هنا وحدد موقعك على الخريطة'
      : 'This address has no city — tap here and set your location on the map';
  String get codBlockedForAccount => isAr
      ? 'الدفع عند الاستلام غير متاح لحسابك حالياً. اختر طريقة دفع إلكترونية.'
      : 'Cash on delivery is not available for your account right now. Please choose an electronic payment method.';
  String get nothingToPay         => isAr ? 'لا يوجد مبلغ للدفع'           : 'Nothing to pay';
  String get walletCouponBlocked  => isAr
      ? 'رصيد المكافآت لا يُستخدم مع هذا الكوبون — يبقى لطلبك القادم.'
      : 'Reward credit cannot be combined with this coupon — it stays for your next order.';
  String get walletOfferUnknown   => isAr
      ? 'لم نتمكن من التحقق من عرضك الآن — رصيد المكافآت غير متاح لهذا الطلب.'
      : 'We could not check your offer right now — reward credit is unavailable for this order.';
  String get cancelOrder          => isAr ? 'إلغاء الطلب'                  : 'Cancel order';
  String get cancelOrderQ         => isAr ? 'هل تريد إلغاء هذا الطلب؟'     : 'Cancel this order?';
  String get cancelOrderPaidNote  => isAr
      ? 'يُعاد ما دفعته من المحفظة إلى محفظتك فوراً، أما ما دفعته إلكترونياً فسيتواصل معك فريق الدعم لإعادته.'
      : 'Wallet money goes straight back to your wallet; for an online payment our support team will contact you to refund it.';
  String get keepOrder            => isAr ? 'لا، أبقِ الطلب'               : 'No, keep it';
  String get yesCancelOrder       => isAr ? 'نعم، ألغِ الطلب'              : 'Yes, cancel it';
  String get orderCancelled       => isAr ? 'تم إلغاء الطلب'               : 'Your order was cancelled';
  String get rateProduct          => isAr ? 'قيّم المنتج'                  : 'Rate this product';
  String get reviewHint           => isAr ? 'اكتب رأيك في المنتج (اختياري)' : 'Tell others what you think (optional)';
  String get submitReview         => isAr ? 'إرسال التقييم'                : 'Submit review';
  String get chooseStars          => isAr ? 'اختر عدد النجوم'              : 'Choose a star rating';
  String get reviewThanks         => isAr ? 'شكراً لتقييمك.' : 'Thank you for your review.';

  // ── «حذف» an item from an order (Emad 2026-11-27, option A). «حذف», never «إزالة»; «منتج», never «صنف».
  String get removeItem           => isAr ? 'حذف'                          : 'Remove';
  String get removeItemQ          => isAr ? 'حذف هذا المنتج من طلبك؟'      : 'Remove this item from your order?';
  String get removeCurrentTotal   => isAr ? 'مجموع الطلب الحالي'           : 'Current order total';
  String get removeAmountPaid     => isAr ? 'المبلغ المدفوع'               : 'Amount paid';
  String get removeAfter          => isAr ? 'بعد الحذف'                    : 'After removal';
  String get removeRefundWallet   => isAr ? 'يُعاد الفرق إلى محفظتك'       : 'The difference goes back to your wallet';
  String get removeRefundNote     => isAr
      ? 'يُضاف المبلغ إلى محفظتك فور الحذف، ويمكنك استخدامه في طلبك القادم.'
      : 'The amount is added to your wallet as soon as the item is removed, and you can use it on your next order.';
  String get removeCodNote        => isAr ? 'تدفع المبلغ الجديد عند الاستلام.' : 'You pay the new amount on delivery.';
  String get yesRemoveItem        => isAr ? 'نعم، احذف المنتج'             : 'Yes, remove it';
  String get keepItem             => isAr ? 'لا، أبقِ المنتج'              : 'No, keep it';
  String get removeLastTitle      => isAr ? 'سيُلغى طلبك بالكامل'          : 'Your whole order will be cancelled';
  String get removeLastSub        => isAr
      ? 'هذا هو المنتج الوحيد في طلبك، وحذفه يعني إلغاء الطلب.'
      : 'This is the only item in your order, so removing it cancels the order.';
  /// Footer of a store whose lines are confirmed; followed by the «تحتاج مساعدة؟» link.
  String get removeLockedNote     => isAr
      ? 'أكّد المتجر هذه المنتجات، لذلك لا يمكن حذفها من هنا. لتعديلها: '
      : 'The store has confirmed these items, so they cannot be removed here. To change them: ';
  String get needHelpQ            => isAr ? 'تحتاج مساعدة؟'                : 'Need help?';
  String get removeDone           => isAr ? 'تم حذف المنتج من طلبك'        : 'The item was removed from your order';
  String removeNewTotal(String amount) => isAr ? 'المجموع الجديد $amount' : 'New total $amount';
  String removeNewTotalRefund(String amount, String refund) => isAr
      ? 'المجموع الجديد $amount، وأُعيد $refund إلى محفظتك'
      : 'New total $amount, and $refund went back to your wallet';
  String get removeOrderCancelled => isAr ? 'تم إلغاء طلبك'                : 'Your order was cancelled';

  // ── Account restricted from ordering (2026-10-19) ───────────────────────────
  String get orderingBlockedTitle => isAr
      ? 'لا يمكن إتمام الطلب من حسابك حالياً'
      : 'Orders cannot be placed from your account at the moment';
  String orderingBlockedReason(String reason) => isAr ? 'السبب: $reason' : 'Reason: $reason';
  String get orderingBlockedHelp  => isAr
      ? 'يُرجى التواصل مع فريق الدعم لمساعدتك'
      : 'Please contact our support team so we can help you';
  String get contactSupport       => isAr ? 'تواصل مع فريق الدعم'          : 'Contact support';
  String get orderingBlockedSupportText => isAr
      ? 'مرحباً، لا يمكنني إتمام الطلب من حسابي في تطبيق باهي، أرجو المساعدة.'
      : 'Hello, I cannot place an order from my Baahy app account. Could you please help?';

  // ── Notifications-off reminder (2026-11-04: half the customers who order have them off) ──
  String get notifOffOrderTitle => isAr ? 'فعّل الإشعارات لتعرف متى يصل طلبك'   : 'Turn on notifications to know when your order arrives';
  String get notifOffOrderSub   => isAr ? 'نبلغك عند كل تحديث: التأكيد، الشحن، والتوصيل.' : 'We tell you at every step: confirmed, shipped, delivered.';
  String get notifOffHomeTitle  => isAr ? 'الإشعارات معطّلة'                  : 'Notifications are off';
  String get notifOffHomeSub    => isAr ? 'فعّلها حتى لا تفوتك تحديثات طلباتك.' : "Turn them on so you never miss an update on your orders.";
  String get notifTurnOn        => isAr ? 'تفعيل'                              : 'Turn on';
  // Checkout pop-up (Emad, 2026-11-08). «متابعة» when the phone can still ask (Apple 5.1.1: no
  // "Allow" and no way out before the system question); otherwise it opens Settings and may be closed.
  String get notifPopTitle      => isAr ? 'فعّل الإشعارات'                     : 'Turn on notifications';
  String get notifPopBody       => isAr ? 'لتصلك تحديثات طلبك أولاً بأول: التأكيد، والشحن، والتوصيل.' : 'Get every update on your order: confirmed, shipped, delivered.';
  String get notifPopContinue   => isAr ? 'متابعة'                             : 'Continue';
  String get notifPopSettings   => isAr ? 'فتح الإعدادات'                      : 'Open settings';
  String get notifPopNotNow     => isAr ? 'ليس الآن'                           : 'Not now';

  // ── Campaigns (Baahy Friday and any later one; names/colours come from the API) ──
  String get campaignShopDeals      => isAr ? 'تسوّق العروض'              : 'Shop the deals';
  String campaignOffersChip(String n) => isAr ? 'عروض $n'                : '$n deals';
  String campaignTakingPart(String n) => isAr ? 'مشارك في $n'            : 'Taking part in $n';
  String get campaignSeeStoreDeals  => isAr ? 'شاهد عروض المتجر'          : 'See this store\'s deals';
  String get campaignEndsIn         => isAr ? 'ينتهي خلال'                : 'Ends in';
  String get campaignDays           => isAr ? 'يوم'                       : 'days';
  String get campaignHours          => isAr ? 'ساعة'                      : 'hrs';
  String get campaignMinutes        => isAr ? 'دقيقة'                     : 'min';
  String get campaignSeconds        => isAr ? 'ثانية'                     : 'sec';
  String campaignDaysN(int n)       => isAr ? '$n يوم'                    : (n == 1 ? '1 day' : '$n days');
  String get campaignStores         => isAr ? 'المتاجر المشاركة'          : 'Stores taking part';
  String get campaignCategories     => isAr ? 'تسوّق حسب القسم'           : 'Shop by category';
  String get campaignFilter         => isAr ? 'تصفية'                     : 'Filter';
  String get campaignClear          => isAr ? 'مسح'                       : 'Clear';
  String get campaignSortDiscount   => isAr ? 'الأكبر خصماً'              : 'Biggest discount';
  String get campaignSortPriceAsc   => isAr ? 'الأقل سعراً'               : 'Lowest price';
  String get campaignSortPriceDesc  => isAr ? 'الأعلى سعراً'              : 'Highest price';
  String get campaignSortNewest     => isAr ? 'الأحدث'                    : 'Newest';
  String get campaignEmpty          => isAr ? 'لا توجد عروض هنا حالياً'   : 'No deals here right now';
  String get campaignEmptySub       => isAr ? 'جرّب متجراً أو قسماً آخر.'  : 'Try another store or category.';
  String get campaignShowAll        => isAr ? 'عرض كل العروض'             : 'Show all deals';
  String get campaignEnded          => isAr ? 'انتهت هذه العروض'          : 'These deals have ended';
  String get campaignEndedSub       => isAr ? 'تابع الصفحة الرئيسية لتعرف العروض القادمة.' : 'Keep an eye on the home page for the next deals.';
  String get backToHome             => isAr ? 'العودة للرئيسية'           : 'Back to home';

  // ── «اختر البديل»: exchange with a chosen replacement (Emad 30 Dec 2026, board app-design-2026-12-30-exchange) ──
  String get exReasonTitle          => isAr ? 'ما سبب الاستبدال؟'          : 'Reason for exchange?';
  String get exPickTitle            => isAr ? 'اختر البديل'                 : 'Choose the replacement';
  String exPickSub(String? paid)    => isAr ? 'أي منتج من باهي بالمقاس واللون الذي تريده، ويُحتسب لك ما دفعته${paid == null ? '' : ' ($paid د.ل)'}.'
                                            : 'Any Baahy product in the size and colour you want; what you paid${paid == null ? '' : ' ($paid LYD)'} counts towards it.';
  String get exReplacement          => isAr ? 'البديل'                      : 'Replacement';
  String get exChange               => isAr ? 'تغيير'                       : 'Change';
  String exStripTitle(String name)  => isAr ? 'استبدال: $name'              : 'Exchange: $name';
  String get exReturnedValue        => isAr ? 'قيمة المنتج المُعاد'          : 'Returned item value';
  String get exOnlyReachable        => isAr ? 'تظهر المنتجات المتوفرة التي تصل إلى موقعك فقط.' : 'Only products in stock that deliver to your location are shown.';
  String get exDepartments          => isAr ? 'الأقسام'                     : 'Departments';
  String get exAll                  => isAr ? 'الكل'                        : 'All';
  String exSearchIn(String name)    => isAr ? 'ابحث في $name'               : 'Search in $name';
  String get exSearchAll            => isAr ? 'ابحث في منتجات باهي'         : 'Search Baahy products';
  String get exNoProducts           => isAr ? 'لا توجد منتجات متوفرة هنا تصل إلى موقعك.' : 'No products here deliver to your location.';
  String exReturnedSize(String l)   => isAr ? 'مقاس المنتج المُعاد: $l'     : 'Returned item: $l';
  String get exChooseThis           => isAr ? 'اختيار هذا البديل'           : 'Choose this replacement';
  String get exViewDetails          => isAr ? 'عرض تفاصيل المنتج'           : 'View product details';
  String get exPickOption           => isAr ? 'اختر المقاس واللون أولاً'     : 'Choose the size and colour first';
  String get exSummaryTitle         => isAr ? 'ملخص الاستبدال'              : 'Exchange summary';
  String get exGoesBack             => isAr ? 'يعود إلى البائع'             : 'Goes back to the seller';
  String get exYouGet               => isAr ? 'يصلك'                        : 'You receive';
  String get exTodayPrice           => isAr ? 'سعر اليوم'                   : "Today's price";
  String get exTripFee              => isAr ? 'رسوم رحلة الاستبدال'          : 'Exchange trip fee';
  String get exTripFeeNote          => isAr ? 'لأن سبب الاستبدال اختيارك. يأتي السائق مرة واحدة للمنتجين.' : 'Because the exchange is your choice. The driver comes once for both items.';
  String get exNoFee                => isAr ? 'بدون رسوم'                   : 'No fee';
  String get exNoFeeWrong           => isAr ? 'لأن المنتج وصلك خاطئاً.'      : 'Because you received the wrong item.';
  String get exNoFeeOurs            => isAr ? 'لأن المشكلة من جهتنا.'        : 'Because the problem is on our side.';
  String get exDueTitle             => isAr ? 'الفرق المطلوب دفعه'          : 'Difference to pay';
  String get exPayHow               => isAr ? 'طريقة دفع الفرق'             : 'How to pay the difference';
  String exPayCod(String n)         => isAr ? 'تدفع $n د.ل للسائق عند التسليم.' : 'You pay $n LYD to the driver on delivery.';
  String exPayWallet(String n)      => isAr ? 'يُخصم $n د.ل من محفظتك.'     : '$n LYD is taken from your wallet.';
  String get exPayOnline            => isAr ? 'تدفع الفرق فقط، ثم يُرسَل طلب الاستبدال.' : 'You pay only the difference, then the exchange is sent.';
  String exPayButton(String n)      => isAr ? 'ادفع $n د.ل'                 : 'Pay $n LYD';
  String get exSend                 => isAr ? 'إرسال طلب الاستبدال'         : 'Send exchange request';
  String get exNoDiff               => isAr ? 'لا يوجد فرق'                 : 'No difference';
  String get exNoDiffSub            => isAr ? 'سعر البديل يساوي ما دفعته، فلا تدفع شيئاً.' : 'The replacement costs what you paid, so you pay nothing.';
  String get exToWallet             => isAr ? 'الفرق يُضاف إلى محفظتك'       : 'The difference goes to your wallet';
  String get exToWalletSub          => isAr ? 'يُضاف بعد أن يستلم السائق المنتج المُعاد.' : 'Added once the driver collects the returned item.';
  String get exWalletShort          => isAr ? 'رصيد المحفظة لا يكفي لدفع الفرق.' : 'Your wallet balance does not cover the difference.';
  String get exSentTitle            => isAr ? 'تم إرسال طلب الاستبدال'      : 'Exchange request sent';
  String get exSentBody             => isAr ? 'أرسلنا طلب البديل إلى البائع. يُحضره السائق خلال 24 ساعة من تأكيد البائع، ويستلم المنتج المُعاد في الزيارة نفسها.'
                                            : 'Your replacement order went to the seller. The driver brings it within 24 hours of the seller confirming it, and collects the returned item on the same visit.';
  String get exAwaitTitle           => isAr ? 'بانتظار التحويل'             : 'Waiting for your transfer';
  String exAwaitBody(String n)      => isAr ? 'يُرسَل طلب البديل إلى البائع فور تأكيد تحويل $n د.ل إلى محفظتك.' : 'Your replacement order goes to the seller as soon as your $n LYD transfer to your wallet is confirmed.';
  String get exFailedBody           => isAr ? 'تعذّر إرسال البديل الذي اخترته. سيتواصل معك فريقنا لاختيار بديل آخر.' : 'The replacement you chose could not be sent. Our team will contact you to choose another.';
  String get exAtDoor               => isAr ? 'عند وصول السائق'             : 'When the driver arrives';
  String get exStep1                => isAr ? 'تُسلّم السائق المنتج المُعاد أولاً' : 'You hand the driver the returned item first';
  String get exStep1Sub             => isAr ? 'بحالته الأصلية مع العبوة'      : 'In its original condition, with the packaging';
  String get exStep2                => isAr ? 'ثم يُسلّمك البديل'            : 'Then he hands you the replacement';
  String exDiffLine(String n)       => isAr ? 'الفرق: $n د.ل'               : 'Difference: $n LYD';
  String get exDiffAtDoor           => isAr ? 'تدفعه للسائق عند التسليم'     : 'You pay it to the driver on delivery';
  String get exDiffPaidWallet       => isAr ? 'مدفوع من محفظتك'             : 'Paid from your wallet';
  String exDiffPaidBy(String m)     => isAr ? 'مدفوع عبر $m'                : 'Paid by $m';
  String exToWalletLine(String n)   => isAr ? 'يُضاف $n د.ل إلى محفظتك بعد استلام المنتج المُعاد' : '$n LYD goes to your wallet after the returned item is collected';
  String get exPaidToWallet         => isAr ? 'تمت إضافة المبلغ إلى محفظتك.' : 'The amount was added to your wallet.';
  String exPolicyLeft(String d, String date) => isAr ? 'متبقٍ $d للاستبدال — ينتهي $date' : '$d left to exchange — deadline $date';
  String get homeDeliverTo            => isAr ? 'التوصيل إلى'                 : 'Deliver to';
  String exPolicyLast(String date)  => isAr ? 'آخر يوم للاستبدال — ينتهي $date' : 'Last day to exchange — expires $date';
}

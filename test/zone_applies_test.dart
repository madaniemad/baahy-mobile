import 'package:flutter_test/flutter_test.dart';
import 'package:baahy_customer/core/api/api_client.dart';

void main() {
  bool z(String path, [Map<String, dynamic> q = const {}, String m = 'GET']) =>
      ApiClient.zoneApplies(m, path, q);

  test('catalogue lists carry the zone', () {
    expect(z('/products', {'sort': 'popular'}), isTrue);
    expect(z('/products', {'vendor_ids[]': [3]}), isTrue);
    expect(z('/products/recommended'), isTrue);
    expect(z('/products/featured'), isTrue);
    expect(z('/products/under-100'), isTrue);
    expect(z('/products/filter-options', {'category_id': 1}), isTrue);
    expect(z('/search-suggestions', {'q': 'x'}), isTrue);
    expect(z('/categories'), isTrue);
    expect(z('/vendors', {'app_list': 1}), isTrue);
    expect(z('/home/sections', {'platform': 'mobile'}), isTrue);
    expect(z('/campaigns/current'), isTrue);
    expect(z('/campaigns/white-friday/stores'), isTrue);
    expect(z('https://baahy.com/api/proxy/categories'), isTrue);
  });

  test('everything else never carries it', () {
    expect(z('/products', {'ids[]': ['1']}), isFalse);
    expect(z('/products?ids[]=1&ids[]=2'), isFalse);
    expect(z('/products', {'vendor_id': 5}), isFalse);
    expect(z('/products/filter-options', {'vendor_id': 5}), isFalse);
    expect(z('/vendors', {'ids': '1,2'}), isFalse);
    expect(z('/products/12'), isFalse);
    expect(z('/products/12/family'), isFalse);
    expect(z('/vendors/12'), isFalse);
    expect(z('/brands'), isFalse);
    expect(z('/app-config'), isFalse);
    expect(z('/content/banners'), isFalse);
    expect(z('/shipping/cities'), isFalse);
    expect(z('/addresses'), isFalse);
    expect(z('/orders'), isFalse);
    expect(z('/auth/me'), isFalse);
    expect(z('/business/kit-catalog'), isFalse);
    expect(z('/reseller/catalog'), isFalse);
    expect(z('/products', {}, 'POST'), isFalse);
  });
}

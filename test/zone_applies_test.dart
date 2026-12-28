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
    expect(z('/campaigns/White-Friday/stores'), isTrue);
    expect(z('/campaigns/%D8%A8%D8%A7%D9%87%D9%8A/stores'), isTrue);
    expect(z('/campaigns/باهي/stores'), isTrue);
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
    expect(z('/brands'), isTrue);
    expect(z('/content/banners'), isTrue);
    expect(z('/app-config'), isFalse);
    expect(z('/shipping/cities'), isFalse);
    expect(z('/addresses'), isFalse);
    expect(z('/orders'), isFalse);
    expect(z('/auth/me'), isFalse);
    expect(z('/business/kit-catalog'), isFalse);
    expect(z('/reseller/catalog'), isFalse);
    expect(z('/products', {}, 'POST'), isFalse);
  });

  test('the area is sent only while the server switch is on', () {
    final saved = (ApiClient.catalogueRadius, ApiClient.zone, ApiClient.zoneOff, ApiClient.outsideTripoli);
    addTearDown(() {
      ApiClient.catalogueRadius = saved.$1;
      ApiClient.zone = saved.$2;
      ApiClient.zoneOff = saved.$3;
      ApiClient.outsideTripoli = saved.$4;
    });
    ApiClient.zone = 7;
    ApiClient.zoneOff = false;
    ApiClient.outsideTripoli = false;
    ApiClient.catalogueRadius = false;
    expect(ApiClient.catalogueZone, isNull);
    ApiClient.catalogueRadius = true;
    expect(ApiClient.catalogueZone, 7);
    ApiClient.zoneOff = true;
    expect(ApiClient.catalogueZone, isNull);
  });
}

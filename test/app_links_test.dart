import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:baahy_customer/core/utils/router.dart';

String? go(String link, {bool signedIn = true}) {
  final uri = normaliseIncomingLink(Uri.parse(link));
  return appLinkRedirect(uri, () => signedIn);
}

void main() {
  test('scheme links with no path get a path', () {
    expect(normaliseIncomingLink(Uri.parse('baahy://home')).toString(), 'baahy://home/');
    expect(normaliseIncomingLink(Uri.parse('baahy://cards?x=1')).toString(), 'baahy://cards/?x=1');
    expect(normaliseIncomingLink(Uri.parse('baahy://product/12')).toString(), 'baahy://product/12');
    expect(normaliseIncomingLink(Uri.parse('/home')).toString(), '/home');
    expect(normaliseIncomingLink(Uri.parse('https://baahy.com')).toString(), 'https://baahy.com');
  });

  test('every link lands on its screen', () {
    expect(go('baahy://home'), '/home');
    expect(go('baahy://business'), '/business');
    expect(go('baahy://business', signedIn: false), '/signin');
    expect(go('baahy://business/store'), '/business/store');
    expect(go('baahy://cards'), '/cards');
    expect(go('baahy://cards/55'), '/cards/55');
    expect(go('baahy://my-cards'), '/my-cards');
    expect(go('/my-cards', signedIn: false), '/signin');
    expect(go('https://baahy.com/u/sara?reward=20'), '/friends/sara');
    expect(go('baahy://u/sara'), '/friends/sara');
    expect(go('/friends/sara', signedIn: false), '/signin');
    expect(go('baahy://product/12'), '/product/12');
    expect(go('https://baahy.com/products/12'), '/product/12');
    expect(go('baahy://invite/ABC', signedIn: false), '/signin');
    // In-app routes pass through untouched.
    expect(go('/home'), isNull);
    expect(go('/cards'), isNull);
    expect(go('/business'), isNull);
  });

  testWidgets('a baahy:// link with no path from the phone does not crash go_router', (tester) async {
    final router = GoRouter(
      initialLocation: '/start',
      redirect: (_, s) => appLinkRedirect(s.uri, () => true),
      routes: [
        for (final p in ['/start', '/home', '/business', '/cards', '/my-cards'])
          GoRoute(path: p, builder: (_, __) => Text(p, textDirection: TextDirection.ltr)),
        GoRoute(path: '/friends/:u', builder: (_, s) => Text('friend ${s.pathParameters['u']}', textDirection: TextDirection.ltr)),
      ],
      errorBuilder: (_, __) => const Text('bad link', textDirection: TextDirection.ltr),
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: linkSafeRouterConfig(router)));
    await tester.pumpAndSettle();
    expect(find.text('/start'), findsOneWidget);

    Future<void> push(String location) async {
      final msg = const JSONMethodCodec()
          .encodeMethodCall(MethodCall('pushRouteInformation', {'location': location, 'state': null}));
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', msg, (_) {});
      await tester.pumpAndSettle();
    }

    for (final (link, screen) in [
      ('baahy://home', '/home'),
      ('baahy://business', '/business'),
      ('baahy://cards', '/cards'),
      ('baahy://my-cards', '/my-cards'),
      ('https://baahy.com/u/sara?reward=20', 'friend sara'),
    ]) {
      await push(link);
      expect(tester.takeException(), isNull, reason: link);
      expect(find.text(screen), findsOneWidget, reason: link);
    }
  });
}

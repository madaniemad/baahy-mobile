import '../providers/zone_provider.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../api/api_client.dart';
import '../../features/business/business_api.dart';

const _kPendingReferralCode = 'pending_referral_code';

class DeepLinkService {
  static final DeepLinkService instance = DeepLinkService._();
  DeepLinkService._();

  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  ProviderContainer? _container;

  // Broadcast stream for PayPal payment return token
  final _paypalController = StreamController<String>.broadcast();
  Stream<String> get paypalReturnStream => _paypalController.stream;

  // Broadcast streams for Tadawel and Moamlat order returns
  final _tadawelController = StreamController<String>.broadcast();
  Stream<String> get tadawelReturnStream => _tadawelController.stream;

  final _moamlatController = StreamController<String>.broadcast();
  Stream<String> get moamlatReturnStream => _moamlatController.stream;

  void setContainer(ProviderContainer container) {
    _container = container;
  }

  bool get _isLoggedIn => _container?.read(authProvider).isLoggedIn ?? false;

  Future<void> init() async {
    // Cold start: app was launched by tapping a link
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) await _handleUri(initial);
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
    }

    // Deferred referral: a fresh store-install carries no opening link, but the invite web page
    // copied `baahy-invite:CODE` to the clipboard when the user tapped a store button. Read it
    // ONCE on first launch and stash the code as the pending referral — it then surfaces
    // pre-filled + locked on the sign-in screen, exactly like a captured deep link.
    await _maybeCaptureClipboardReferral();
    // «بزنس مع باهي»: a fresh install with no link and no clipboard marker may still have come from a
    // promoter's link (baahy.com/r/CODE) opened on this connection in the last 7 days. Asked once.
    unawaited(_maybeMatchInstallClick());

    // Warm start: link tapped while app is already running
    _sub = _appLinks.uriLinkStream.listen(
      (uri) => _handleUri(uri),
      onError: (_) {},
    );
  }

  Future<void> _maybeCaptureClipboardReferral() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('referral_clipboard_checked') ?? false) return; // read at most once per install
      await prefs.setBool('referral_clipboard_checked', true);
      if (_isLoggedIn) return;                                      // existing account — not a new invitee
      if (prefs.getString(_kPendingReferralCode) != null) return;  // already captured from a real link
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      const marker = 'baahy-invite:';
      if (!text.startsWith(marker)) return;
      final code = text.substring(marker.length).trim();
      if (code.isEmpty || code.length > 16 || !RegExp(r'^[A-Za-z0-9]+$').hasMatch(code)) return;
      await prefs.setString(_kPendingReferralCode, code.toUpperCase());
      // Clear the marker so the same code can't later attach to a different account.
      await Clipboard.setData(const ClipboardData(text: ''));
      unawaited(_bizCode(code.toUpperCase()));
    } catch (_) {}
  }

  Future<void> _maybeMatchInstallClick() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('biz_install_checked') ?? false) return;
      if (_isLoggedIn || prefs.getString(_kPendingReferralCode) != null) {
        await prefs.setBool('biz_install_checked', true); // signed in, or a link / the clipboard already gave one
        return;
      }
      final res = await ApiClient.instance.dio.post('/business/pending',
          data: {'platform': Platform.isIOS ? 'ios' : 'android'});
      // Marked only once the server answered: a first open with no connection asks again next time.
      await prefs.setBool('biz_install_checked', true);
      final d = res.data as Map;
      if (d['found'] != true) return;
      final code = '${d['code'] ?? ''}'.toUpperCase();
      if (code.isEmpty) return;
      await prefs.setString(_kPendingReferralCode, code);
      unawaited(_container?.read(zoneProvider.notifier).openFromLink(d));
      await _container?.read(bizOfferProvider.notifier).save(code, '${d['bar'] ?? ''}');
    } catch (_) {}
  }

  /// A code from a link: if it is a live promoter code, keep its offer bar; when signed in, link her now
  /// (the server refuses an account that is not new, and then no offer is shown).
  Future<void> _bizCode(String code) async {
    try {
      final res = await ApiClient.instance.dio.get('/business/code/$code');
      final d = res.data as Map;
      if (d['valid'] != true) return;
      // What a promoter shares opens in full for a phone not signed in, as Business settings say (open_all_days);
      // signed in, the server decides once she is linked (only a new customer is).
      if (!_isLoggedIn) unawaited(_container?.read(zoneProvider.notifier).openFromLink(d));
      final bar = '${d['bar'] ?? ''}';
      if (_isLoggedIn) {
        try {
          await ApiClient.instance.dio.post('/business/attach', data: {'code': code});
        } finally {
          unawaited(_container?.read(zoneProvider.notifier).syncFromServer());
        }
      }
      await _container?.read(bizOfferProvider.notifier).save(code, bar);
      if (_isLoggedIn) _container?.invalidate(bizHubProvider);
    } catch (_) {
      // 404 (not a promoter code, or the programme is off) or 422 (not a new customer): nothing to show.
    }
  }

  void dispose() {
    _sub?.cancel();
    _paypalController.close();
    _tadawelController.close();
    _moamlatController.close();
  }

  Future<void> _handleUri(Uri uri) async {
    // PayPal return: baahy://paypal/return?token=PAYPAL_ORDER_ID
    if (uri.scheme == 'baahy' && uri.host == 'paypal' &&
        uri.pathSegments.isNotEmpty && uri.pathSegments.first == 'return') {
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        _paypalController.add(token);
      }
      return;
    }

    // Tadawel return: baahy://payment/tadawel/return?ref=UUID
    if (uri.scheme == 'baahy' && uri.host == 'payment' &&
        uri.pathSegments.length >= 2 && uri.pathSegments[0] == 'tadawel' &&
        uri.pathSegments[1] == 'return') {
      final ref = uri.queryParameters['ref'] ?? uri.queryParameters['order'];
      if (ref != null && ref.isNotEmpty) {
        _tadawelController.add(ref);
      }
      return;
    }

    // Moamlat return: baahy://payment/moamlat/return?ref=UUID
    if (uri.scheme == 'baahy' && uri.host == 'payment' &&
        uri.pathSegments.length >= 2 && uri.pathSegments[0] == 'moamlat' &&
        uri.pathSegments[1] == 'return') {
      final ref = uri.queryParameters['ref'] ?? uri.queryParameters['order'];
      if (ref != null && ref.isNotEmpty) {
        _moamlatController.add(ref);
      }
      return;
    }

    final code = _extractReferralCode(uri);
    if (code != null && code.isNotEmpty) {
      // A promoter code can still link a signed-in customer whose first order is to come.
      unawaited(_bizCode(code.toUpperCase()));
      // Don't store the code if user is already signed in — they can't use it anyway
      if (_isLoggedIn) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPendingReferralCode, code);
    }
  }

  String? _extractReferralCode(Uri uri) {
    // Custom scheme: baahy://invite/CODE, or a promoter's shared list baahy://set/CODE/LIST
    if (uri.scheme == 'baahy' && (uri.host == 'invite' || uri.host == 'set')) {
      return uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    }
    // Universal link: https://baahy.com/invite/CODE or the Next.js host; «بزنس مع باهي» links are /r/CODE(?p=ID)
    if ((uri.host == 'baahy.com' || uri.host == 'www.baahy.com' || uri.host == 'baahy-web.vercel.app')
        && uri.pathSegments.length >= 2) {
      if (uri.pathSegments[0] == 'invite' || uri.pathSegments[0] == 'r') return uri.pathSegments[1];
    }
    // Query param fallback: ?ref=CODE
    final ref = uri.queryParameters['ref'];
    if (ref != null && ref.isNotEmpty) return ref;
    return null;
  }

  /// Read and clear the pending referral code (call after successful sign-up).
  static Future<String?> consumePendingCode() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kPendingReferralCode);
    if (code != null) await prefs.remove(_kPendingReferralCode);
    return code;
  }

  /// Read without clearing (call in sign-in screen to pre-fill the field).
  static Future<String?> peekPendingCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kPendingReferralCode);
  }
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dio/dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'core/utils/router.dart';
import 'core/utils/l10n.dart';
import 'core/services/deep_link_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/providers/zone_provider.dart';
import 'core/providers/delivery_pin_provider.dart';
import 'shared/theme/app_theme.dart';
import 'shared/widgets/pending_payment_watcher.dart';

// ──────────────────────────────────────────────────────────────────────────────
// FIREBASE SETUP:
// 1. Create a Firebase project at https://console.firebase.google.com
// 2. Add Android app (package: com.baahy.customer) → download google-services.json
//    → place at android/app/google-services.json
// 3. Add iOS app (bundle ID: com.baahy.customer) → download GoogleService-Info.plist
//    → place at ios/Runner/GoogleService-Info.plist
// 4. In android/app/build.gradle.kts add:
//    plugins { id("com.google.gms.google-services") }
//    id("com.google.firebase.crashlytics")
// 5. In android/build.gradle.kts add to plugins block (not apply):
//    id("com.google.gms.google-services") version "4.4.2" apply false
//    id("com.google.firebase.crashlytics") version "3.0.2" apply false
// Until then: Firebase is disabled but the app runs normally.
// ──────────────────────────────────────────────────────────────────────────────

bool _firebaseReady = false;
bool _fcmInited = false;
Future<void>? _firebaseInit;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  // Initialize Firebase up front so the push pipeline (getToken → /device-token)
  // can start as soon as it's ready.
  _firebaseInit = _initFirebaseWithRetry();
  await _firebaseInit;
  // The customer's area before the first catalogue request (catalogue radius, 2026-12-27).
  await ZoneNotifier.preload();
  await DeliveryPinNotifier.preload(); // her delivery pin (29 Dec 2026): sent on the first catalogue reads

  await SentryFlutter.init(
    (options) {
      // baahy-mobile. This used to be baahy-web's DSN, copy-pasted, so Flutter crashes and
      // Next.js errors landed in one bucket — and the app's network exceptions (thousands a
      // month) exhausted the shared quota by the 12th, blinding both.
      options.dsn = 'https://c5fb8dc4c0153f53aeaa4c263060ea01@o4511447317807104.ingest.de.sentry.io/4512012175867984';
      options.environment = kReleaseMode ? 'production' : 'debug';
      options.tracesSampleRate = kReleaseMode ? 0.1 : 0.0;
      options.enableAutoSessionTracking = true;
      // Drop 401s. They are the ordinary shape of "not signed in yet" — the app calls
      // authenticated endpoints on cold start and the interceptor already handles the
      // logout. Reported as errors they were ~3,500 events a month across ~1,800 users,
      // a large share of what exhausted the org's free quota by the 12th of each month
      // and blinded us to the failures that mattered.
      options.beforeSend = (event, hint) {
        final ex = event.throwable;
        if (ex is DioException && ex.response?.statusCode == 401) return null;
        return event;
      };
    },
    appRunner: () {
      // Deep links — init early so cold-start URIs are captured before runApp.
      DeepLinkService.instance.init();
      final container = ProviderContainer();
      DeepLinkService.instance.setContainer(container);
      PushNotificationService.instance.setContainer(container);
      runApp(UncontrolledProviderScope(container: container, child: const BaahyApp()));
    },
  );
}

/// Initialize Firebase with a short retry as defensive hardening against a
/// transient plugin-channel race at startup.
///
/// NOTE: the months-long "channel-error, Unable to establish connection on
/// channel" that left Firebase (and all push) dead was NOT a race — it was
/// firebase_core 3.15.0 being incompatible with Flutter 3.41's UIScene/implicit
/// engine. Upgrading to firebase_core 4.x / firebase_messaging 16.x fixed it.
Future<void> _initFirebaseWithRetry() async {
  for (var attempt = 0; attempt < 8; attempt++) {
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
      return;
    } catch (_) {
      await Future.delayed(const Duration(milliseconds: 400));
    }
  }
  debugPrint('[Firebase] not initialized after retries — push disabled');
}

class BaahyApp extends ConsumerWidget {
  const BaahyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Wire push notifications once Firebase settles (fire-and-forget init above).
    // Guard ensures we never call init() more than once across rebuilds.
    if (!_fcmInited && _firebaseInit != null) {
      _firebaseInit!.then((_) {
        if (_firebaseReady && !_fcmInited) {
          _fcmInited = true;
          PushNotificationService.instance.init(router);
        }
      });
    }

    return MaterialApp.router(
      title: 'baahy',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: themeMode,
      // Distribute each text line's leading evenly above and below the glyphs so
      // Arabic text (Tajawal reserves extra vertical space) sits vertically
      // centred in pills/buttons instead of riding high. Applies app-wide.
      // PendingPaymentWatcher follows a card payment interrupted by the app being backgrounded
      // or killed, on open and on every return to the foreground.
      builder: (context, child) => PendingPaymentWatcher(
        router: router,
        child: DefaultTextHeightBehavior(
          textHeightBehavior: const TextHeightBehavior(
            leadingDistribution: TextLeadingDistribution.even,
          ),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      // go_router's pieces with incoming links normalised first (baahy://home crashed go_router 13).
      routerConfig: ref.watch(routerConfigProvider),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../api/api_client.dart';
import '../models/banner.dart';
import '../services/cache_service.dart';
import '../utils/image_url.dart';
import 'zone_provider.dart';

// Banners: show stale cache instantly on cold start, always fetch fresh in background.
// No TTL gate — admin changes must reflect on every app launch.
final bannersProvider = StateNotifierProvider<BannersNotifier, BannersData>((ref) {
  final n = BannersNotifier();
  // Her area changed: the server leaves out banners whose store or category would open empty there (28 Dec 2026).
  ref.listen<int?>(zoneProvider, (prev, next) {
    if (prev != next) unawaited(n.refresh());
  });
  return n;
});

class BannersNotifier extends StateNotifier<BannersData> {
  // Per area: the server leaves out banners that would open empty there, so each area keeps its own copy.
  // No area sent (switch off, outside Tripoli, «بزنس مع باهي» open view) = the old shared key.
  static String get _cacheKey {
    if (ApiClient.outsideTripoli) return 'banners_v2:out';
    final z = ApiClient.catalogueZone;
    return z == null ? 'banners_v2' : 'banners_v2:$z';
  }

  int _seq = 0;

  BannersNotifier() : super(const BannersData()) {
    _load();
  }

  Future<void> _load() async {
    // 1. Load stale cache so banner data is ready.
    final seq = _seq;
    final stale = await CacheService.instance.getStale(_cacheKey);
    // A refresh for her (new) area has already started: its answer wins over this cache.
    if (stale != null && seq == _seq) {
      try { state = BannersData.fromJson(stale); } catch (_) {}
    }

    // 2. Mark initialized immediately — home screen does not wait for the prewarm.
    if (!state.initialized) state = state.copyWith(initialized: true);

    // 3. Pre-warm hero image concurrently so it's in Flutter's cache when it first renders.
    unawaited(_prewarmFirstHero());

    // 4. Always fetch fresh in background.
    await refresh();
  }

  Future<void> _prewarmFirstHero() async {
    final url = state.hero
        .where((b) => b.imageUrl != null)
        .map((b) => b.imageUrl!)
        .firstOrNull;
    if (url == null) return;

    try {
      final provider = CachedNetworkImageProvider(optimizeImg(url, width: 1080));
      final completer = Completer<void>();
      final stream = provider.resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, __) {
          if (!completer.isCompleted) completer.complete();
          stream.removeListener(listener);
        },
        onError: (_, __) {
          if (!completer.isCompleted) completer.complete();
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
      await completer.future
          .timeout(const Duration(seconds: 2), onTimeout: () {
        stream.removeListener(listener);
      });
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
    }
  }

  Future<void> refresh() async {
    // Key and number taken now: only the latest refresh is applied and saved, so an answer for an
    // area she has since left never overwrites the newer one (or lands under the wrong key).
    final seq = ++_seq;
    final key = _cacheKey;
    try {
      final res = await ApiClient.instance.dio.get('/content/banners',
          options: Options(headers: {'Cache-Control': 'no-cache', 'Pragma': 'no-cache'}));
      if (seq != _seq || !mounted) return;
      final data = res.data['data'] as Map<String, dynamic>?;
      if (data != null) {
        await CacheService.instance.set(key, data);
        if (seq != _seq || !mounted) return;
        state = BannersData.fromJson(data);
      }
    } catch (e, st) {
      Sentry.captureException(e, stackTrace: st);
    }
  }
}

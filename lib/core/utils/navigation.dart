import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

DateTime? _lastNavTime;

Future<T?> safePush<T>(BuildContext context, String path, {Object? extra}) {
  final now = DateTime.now();
  if (_lastNavTime != null &&
      now.difference(_lastNavTime!) < const Duration(milliseconds: 600)) {
    return Future.value(null);
  }
  _lastNavTime = now;
  if (extra != null) {
    return context.push<T>(path, extra: extra);
  } else {
    return context.push<T>(path);
  }
}

/// The back arrow of a screen that may have been opened on its own (a notification, a banner or a link) and so
/// has nothing under it: go back when there is somewhere to go, otherwise to [fallback] instead of doing nothing
/// (Emad 20 Dec 2026: «النشاط» opened from a notification could not go back).
void goBack(BuildContext context, [String fallback = '/home']) {
  if (context.canPop()) {
    context.pop();
  } else if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
  } else {
    context.go(fallback);
  }
}

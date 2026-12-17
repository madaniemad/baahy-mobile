import 'dart:io';

import 'package:flutter/services.dart';

/// «بزنس مع باهي» direct sharing (Emad 16 Dec 2026): the pictures go straight into one app instead of the
/// phone's share window. Native side: android/.../MainActivity.kt and ios/Runner/AppDelegate.swift.
/// Every call answers false when the app is not installed or the phone cannot do it, so the caller falls back
/// to the share window.
class DirectShare {
  static const _ch = MethodChannel('baahy/direct_share');

  static Future<bool> _call(String method, Map<String, Object?> args) async {
    try {
      return await _ch.invokeMethod<bool>(method, args) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Android: Facebook / WhatsApp / Instagram's own share screen with the pictures. WhatsApp keeps [text] as the
  /// caption; Facebook and Instagram drop it (Meta allows no pre-filled text), so it is on the clipboard.
  static Future<bool> send(String target, List<String> files, String text) =>
      Platform.isAndroid ? _call('send', {'target': target, 'files': files, 'text': text}) : Future.value(false);

  /// Both phones: the Instagram / Facebook story editor with this 9:16 picture as the background.
  static Future<bool> story(String target, String file, {String? text}) =>
      _call('story', {'target': target, 'files': [file], 'text': text});

  /// iPhone: Instagram's new-post screen with this one picture already chosen (saved to Photos first). True once
  /// the picture is saved and Instagram was opened; false when nothing was saved.
  static Future<bool> instagramPost(String file) =>
      Platform.isIOS ? _call('instagramPost', {'files': [file]}) : Future.value(false);

  /// iPhone: Facebook's own post screen with the pictures (Meta share kit, at most 6). Android uses [send].
  static Future<bool> facebookPost(List<String> files) =>
      Platform.isIOS ? _call('facebookPost', {'files': files}) : Future.value(false);
}

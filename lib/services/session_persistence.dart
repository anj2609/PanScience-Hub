import 'package:flutter/services.dart';

/// Saves web-app login cookies to disk so users stay signed in across app
/// restarts until they log out (see AppDelegate.swift / MainActivity.kt).
class SessionPersistence {
  static const _channel = MethodChannel('panscience_hub/session');

  static Future<void> persist() async {
    try {
      await _channel.invokeMethod<void>('persist');
    } on MissingPluginException {
      // Not available on this platform.
    } on PlatformException {
      // Best effort.
    }
  }
}

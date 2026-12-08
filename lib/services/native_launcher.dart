import 'dart:io';

import 'package:external_app_launcher/external_app_launcher.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../theme.dart';

enum NativeLaunchResult { opened, useWeb, cancelled }

/// Opens a native companion app (OwnChat). When it is not installed, asks
/// the user whether to install it or continue with the web version.
class NativeLauncher {
  static Future<NativeLaunchResult> open(
    BuildContext context,
    OwnApp app,
  ) async {
    if (await _tryLaunch(app)) return NativeLaunchResult.opened;
    if (!context.mounted) return NativeLaunchResult.cancelled;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: HubColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          _NotInstalledSheet(app: app, storeLink: _storeLink(app)),
    );
    switch (choice) {
      case 'store':
        await launchUrl(
          Uri.parse(_storeLink(app)!),
          mode: LaunchMode.externalApplication,
        );
        return NativeLaunchResult.cancelled;
      case 'web':
        return NativeLaunchResult.useWeb;
      default:
        return NativeLaunchResult.cancelled;
    }
  }

  static String? _storeLink(OwnApp app) =>
      Platform.isAndroid ? app.playStoreLink : app.appStoreLink;

  static Future<bool> _tryLaunch(OwnApp app) async {
    try {
      final installed = await LaunchApp.isAppInstalled(
        androidPackageName: app.androidPackage,
        iosUrlScheme: app.iosUrlScheme,
      );
      if (installed != true) return false;
      await LaunchApp.openApp(
        androidPackageName: app.androidPackage,
        iosUrlScheme: app.iosUrlScheme,
        openStore: false,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

class _NotInstalledSheet extends StatelessWidget {
  final OwnApp app;
  final String? storeLink;
  const _NotInstalledSheet({required this.app, required this.storeLink});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(app.icon, width: 72, height: 72),
              ),
              const SizedBox(height: 16),
              Text(
                'Get ${app.name}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                storeLink != null
                    ? '${app.name} works best as its own app. Install it, or keep going on the web for now.'
                    : 'The ${app.name} app isn\'t installed on this device. You can use it on the web.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HubColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              if (storeLink != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(
                      Platform.isIOS
                          ? 'Get it on the App Store'
                          : 'Get it on Google Play',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () => Navigator.pop(context, 'store'),
                  ),
                ),
              if (app.webUrl != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: HubColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.language_rounded),
                    label: const Text('Continue on web'),
                    onPressed: () => Navigator.pop(context, 'web'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

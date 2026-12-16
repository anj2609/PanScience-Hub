/// Central configuration for the PanScience Hub app.
/// Replace the URLs / package IDs below with your production values.
class OwnApp {
  final String id;
  final String name;
  final String tagline;
  final String description;
  final String icon;
  final String? webUrl; // PWA url shown in a WebView
  final String? androidPackage; // native app (OwnChat)
  final String? iosUrlScheme;
  /// Store pages for the native app. Leave null until the app is live on
  /// that store: the "install" option is hidden when no link is set.
  final String? appStoreLink;
  final String? playStoreLink;

  const OwnApp({
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.icon,
    this.webUrl,
    this.androidPackage,
    this.iosUrlScheme,
    this.appStoreLink,
    this.playStoreLink,
  });

  bool get isNative => androidPackage != null || iosUrlScheme != null;
}

class AppConfig {
  static const appName = 'PanScience Hub';

  static const ownChat = OwnApp(
    id: 'ownchat',
    name: 'OwnChat',
    tagline: 'Team messaging',
    description: 'Channels, DMs and calls with your team.',
    icon: 'assets/icons/ownchat_hd.png',
    // OwnChat opens in the in-app WebView. To hand off to the installed
    // OwnChat app instead, restore these two lines:
    // androidPackage: 'com.panscience.ownchat',
    // iosUrlScheme: 'ownchat://',
    // and, once OwnChat is published, e.g.
    // appStoreLink: 'https://apps.apple.com/app/id0000000000',
    // playStoreLink: 'https://play.google.com/store/apps/details?id=com.panscience.ownchat',
    webUrl: 'https://chat.panscience.ai/',
  );

  static const ownTasks = OwnApp(
    id: 'owntasks',
    name: 'OwnTasks',
    tagline: 'Projects & tasks',
    description: 'Plan work, track progress, hit deadlines.',
    icon: 'assets/icons/owntasks.png',
    // Main page: OwnTasks opens a workspace the signed-in user belongs to.
    webUrl: 'https://tasks.panscience.ai/',
  );

  static const ownHrms = OwnApp(
    id: 'ownhrms',
    name: 'OwnHRMS',
    tagline: 'People & HR',
    description: 'Attendance, leave, payroll and your profile.',
    icon: 'assets/icons/ownhrms.png',
    webUrl: 'https://hrms.panscience.ai/',
  );

  static const apps = [ownChat, ownTasks, ownHrms];
}

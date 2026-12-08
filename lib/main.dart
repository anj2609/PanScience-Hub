import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config.dart';
import 'screens/hub_shell.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const PanScienceHubApp());
}

class PanScienceHubApp extends StatelessWidget {
  const PanScienceHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: HubColors.background,
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          surface: HubColors.surface,
        ),
      ),
      // Keep the native chrome legible even with large accessibility fonts.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: child!,
      ),
      home: const HubShell(),
    );
  }
}

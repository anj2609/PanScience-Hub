import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../theme.dart';

sealed class SwitcherAction {}

class SwitchTo extends SwitcherAction {
  final OwnApp app;
  SwitchTo(this.app);
}

class GoHome extends SwitcherAction {}

class ReloadCurrent extends SwitcherAction {}

class CloseApp extends SwitcherAction {
  final OwnApp app;
  CloseApp(this.app);
}

/// Bottom sheet for jumping between PanScience apps from anywhere.
Future<SwitcherAction?> showAppSwitcher(
  BuildContext context, {
  required String? currentId,
  required Set<String> running,
}) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<SwitcherAction>(
    context: context,
    backgroundColor: HubColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => _Switcher(currentId: currentId, running: running),
  );
}

class _Switcher extends StatelessWidget {
  final String? currentId;
  final Set<String> running;
  const _Switcher({required this.currentId, required this.running});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(brightness: Brightness.dark),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(
                child: Text('Switch app',
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              _PillButton(
                icon: Icons.refresh_rounded,
                label: 'Reload',
                onTap: () => Navigator.pop(context, ReloadCurrent()),
              ),
              const SizedBox(width: 8),
              _PillButton(
                icon: Icons.grid_view_rounded,
                label: 'Home',
                onTap: () => Navigator.pop(context, GoHome()),
              ),
            ]),
            const SizedBox(height: 16),
            for (final app in AppConfig.apps)
              _Row(
                app: app,
                current: app.id == currentId,
                running: running.contains(app.id),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final OwnApp app;
  final bool current;
  final bool running;
  const _Row({required this.app, required this.current, required this.running});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: current ? HubColors.surfaceHigh : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: current ? Colors.white24 : HubColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, current ? null : SwitchTo(app)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(app.icon, width: 44, height: 44),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(
                    current
                        ? 'Currently open'
                        : running
                            ? 'Running · tap to resume'
                            : app.isNative
                                ? 'Opens the ${app.name} app'
                                : app.tagline,
                    style: TextStyle(
                        fontSize: 13,
                        color: current || running ? HubColors.live : HubColors.textSecondary),
                  ),
                ]),
              ),
              if (running && !current)
                IconButton(
                  tooltip: 'Close ${app.name}',
                  icon: const Icon(Icons.close_rounded, color: HubColors.textTertiary, size: 20),
                  onPressed: () => Navigator.pop(context, CloseApp(app)),
                )
              else if (current)
                const Icon(Icons.check_circle_rounded, color: HubColors.live, size: 22),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PillButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HubColors.surfaceHigh,
      shape: const StadiumBorder(side: BorderSide(color: HubColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}

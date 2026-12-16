import 'package:flutter/material.dart';

import '../config.dart';
import '../services/native_launcher.dart';
import '../services/session_persistence.dart';
import '../widgets/app_switcher.dart';
import 'home_screen.dart';
import 'web_app_view.dart';

/// Root of the hub. Holds the home screen plus every web app the user has
/// opened, stacked and kept alive, and cross-fades between them.
class HubShell extends StatefulWidget {
  const HubShell({super.key});

  @override
  State<HubShell> createState() => HubShellState();
}

class HubShellState extends State<HubShell> with WidgetsBindingObserver {
  /// Web apps opened this session, in the order they were opened.
  final _opened = <OwnApp>[];
  final _keys = <String, GlobalKey<WebAppViewState>>{};
  String? _currentId; // null = home

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      SessionPersistence.persist();
    }
  }

  Set<String> get _running => _opened.map((a) => a.id).toSet();

  /// Opens [app]; public so tests and deep links can drive the shell.
  Future<void> open(OwnApp app) async {
    // Native apps always try the installed app first, even when a web
    // session is already running, so the user can choose again each time.
    if (app.isNative) {
      final result = await NativeLauncher.open(context, app);
      if (result != NativeLaunchResult.useWeb) return;
    }
    setState(() {
      if (!_running.contains(app.id)) {
        _opened.add(app);
        _keys[app.id] = GlobalKey<WebAppViewState>();
      }
      _currentId = app.id;
    });
  }

  void _goHome() => setState(() => _currentId = null);

  /// Same as the system back gesture.
  void back() => _keys[_currentId]?.currentState?.back();

  void _close(OwnApp app) => setState(() {
    _opened.removeWhere((a) => a.id == app.id);
    _keys.remove(app.id);
    if (_currentId == app.id) _currentId = null;
  });

  Future<void> _showSwitcher() async {
    final action = await showAppSwitcher(
      context,
      currentId: _currentId,
      running: _running,
    );
    switch (action) {
      case SwitchTo(:final app):
        await open(app);
      case GoHome():
        _goHome();
      case ReloadCurrent():
        _keys[_currentId]?.currentState?.reload();
      case CloseApp(:final app):
        _close(app);
      case null:
        break;
    }
  }

  /// Hidden apps must be Offstage: native WebViews ignore Flutter opacity
  /// on iOS, so a merely transparent layer would still show and take taps.
  /// Offstage keeps the WebView (and its login/state) alive while hidden.
  Widget _layer({required bool visible, required Widget child}) {
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: visible,
        child: _EnterTransition(visible: visible, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _keys[_currentId]?.currentState?.back();
      },
      child: Stack(
        children: [
          _layer(
            visible: _currentId == null,
            child: HomeScreen(runningApps: _running, onOpen: open),
          ),
          for (final app in _opened)
            _layer(
              visible: _currentId == app.id,
              child: WebAppView(
                key: _keys[app.id],
                app: app,
                onHome: _goHome,
                onSwitch: _showSwitcher,
              ),
            ),
        ],
      ),
    );
  }
}

/// Slides a layer in slightly whenever it becomes the visible one. Uses a
/// transform rather than opacity so it also works over native WebViews.
class _EnterTransition extends StatefulWidget {
  final bool visible;
  final Widget child;
  const _EnterTransition({required this.visible, required this.child});

  @override
  State<_EnterTransition> createState() => _EnterTransitionState();
}

class _EnterTransitionState extends State<_EnterTransition>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final _offset = Tween(
    begin: const Offset(0, 0.04),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void didUpdateWidget(_EnterTransition old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SlideTransition(position: _offset, child: widget.child);
}

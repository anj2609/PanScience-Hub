import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../theme.dart';

class HomeScreen extends StatelessWidget {
  final Set<String> runningApps;
  final ValueChanged<OwnApp> onOpen;
  const HomeScreen({super.key, required this.runningApps, required this.onOpen});

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: HubColors.background,
      ),
      child: Scaffold(
        backgroundColor: HubColors.background,
        body: Stack(children: [
          const _BackgroundGlow(),
          SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 640;
              final columns = box.maxWidth >= 1000 ? 3 : (wide ? 2 : 1);
              final hPad = wide ? 32.0 : 20.0;
              // Card height follows the user's text size so nothing clips.
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final cardHeight = 92 + 50 * textScale;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 0),
                        sliver: SliverToBoxAdapter(child: _Header(greeting: _greeting)),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(hPad, 28, hPad, 12),
                        sliver: const SliverToBoxAdapter(
                          child: Text('YOUR APPS',
                              style: TextStyle(
                                  color: HubColors.textTertiary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.2)),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: hPad),
                        sliver: SliverGrid(
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            mainAxisExtent: cardHeight,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) {
                              final app = AppConfig.apps[i];
                              return _AppCard(
                                app: app,
                                running: runningApps.contains(app.id),
                                onTap: () => onOpen(app),
                              );
                            },
                            childCount: AppConfig.apps.length,
                          ),
                        ),
                      ),
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: _Footer(),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ]),
      ),
    );
  }
}

class _BackgroundGlow extends StatelessWidget {
  const _BackgroundGlow();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: -160,
      left: -120,
      right: -120,
      height: 420,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [Colors.white.withValues(alpha: 0.07), Colors.transparent],
              stops: const [0, 1],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String greeting;
  const _Header({required this.greeting});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: HubColors.surfaceHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HubColors.border),
          ),
          child: Image.asset('assets/icons/logo_mark.png', fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PanScience',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.1)),
            Text('Innovations',
                style: TextStyle(fontSize: 13, color: HubColors.textSecondary)),
          ]),
        ),
      ]),
      const SizedBox(height: 32),
      Text(greeting,
          style: const TextStyle(fontSize: 15, color: HubColors.textSecondary)),
      const SizedBox(height: 4),
      const FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text('Your workspace',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
      ),
    ]);
  }
}

class _AppCard extends StatefulWidget {
  final OwnApp app;
  final bool running;
  final VoidCallback onTap;
  const _AppCard({required this.app, required this.running, required this.onTap});

  @override
  State<_AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<_AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return Semantics(
      button: true,
      label: 'Open ${app.name}',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: HubColors.border),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [HubColors.surfaceHigh, HubColors.surface],
              ),
            ),
            child: Row(children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 6)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(app.icon, width: 64, height: 64),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                      if (widget.running) ...[
                        const SizedBox(width: 8),
                        const _LiveDot(),
                      ],
                    ]),
                    const SizedBox(height: 4),
                    Text(app.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, color: HubColors.textSecondary, height: 1.3)),
                    if (app.isNative) ...[
                      const SizedBox(height: 8),
                      const _Chip(label: 'App'),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(app.isNative ? Icons.north_east_rounded : Icons.chevron_right_rounded,
                  color: HubColors.textTertiary),
            ]),
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Open in background',
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: HubColors.live,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: HubColors.live.withValues(alpha: 0.6), blurRadius: 6)],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: const TextStyle(fontSize: 11, color: HubColors.textSecondary, fontWeight: FontWeight.w500)),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 32, 20, 16),
        child: Text('PanScience Innovations',
            style: TextStyle(color: HubColors.textTertiary, fontSize: 12)),
      ),
    );
  }
}

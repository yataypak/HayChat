// SPDX-FileCopyrightText: 2026 HayChat Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A short, full-screen brand reveal shown once whenever the app process starts.
class HayChatStartupSplash extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const HayChatStartupSplash({
    required this.child,
    this.enabled = true,
    super.key,
  });

  @override
  State<HayChatStartupSplash> createState() => _HayChatStartupSplashState();
}

class _HayChatStartupSplashState extends State<HayChatStartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _wordmarkOpacity;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2300),
    );
    _logoOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.48, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.82, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _wordmarkOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.42, 0.82, curve: Curves.easeOut),
    );

    if (widget.enabled) {
      _controller.forward();
      unawaited(_dismissAfterAnimation());
    } else {
      _visible = false;
    }
  }

  Future<void> _dismissAfterAnimation() async {
    await Future<void>.delayed(const Duration(milliseconds: 2450));
    if (mounted) setState(() => _visible = false);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (widget.enabled)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeInOut,
              child: ColoredBox(
                color: const Color(0xFF00102B),
                child: SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Spacer(flex: 3),
                        FadeTransition(
                          opacity: _logoOpacity,
                          child: ScaleTransition(
                            scale: _logoScale,
                            child: Image.asset(
                              'assets/logo/mini/logo_mini.png',
                              width: 148,
                              height: 148,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                    Icons.forum_rounded,
                                    color: Color(0xFF00BFEF),
                                    size: 112,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        FadeTransition(
                          opacity: _wordmarkOpacity,
                          child: const Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'HAY',
                                  style: TextStyle(color: Colors.white),
                                ),
                                TextSpan(
                                  text: 'CHAT',
                                  style: TextStyle(
                                    color: Color(0xFF00BFEF),
                                  ),
                                ),
                              ],
                            ),
                            style: TextStyle(
                              fontSize: 29,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 5.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _BrandDot(animation: _controller, begin: 0.54, end: 0.68),
                            const SizedBox(width: 9),
                            _BrandDot(animation: _controller, begin: 0.64, end: 0.78),
                            const SizedBox(width: 9),
                            _BrandDot(animation: _controller, begin: 0.74, end: 0.88),
                          ],
                        ),
                        const Spacer(flex: 4),
                        FadeTransition(
                          opacity: _wordmarkOpacity,
                          child: const Padding(
                            padding: EdgeInsets.only(bottom: 28),
                            child: Text(
                              'Güvenle bağlan. Özgürce paylaş.',
                              style: TextStyle(
                                color: Color(0xFFB8C5D8),
                                fontSize: 13,
                                letterSpacing: 0.35,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BrandDot extends StatelessWidget {
  final Animation<double> animation;
  final double begin;
  final double end;

  const _BrandDot({
    required this.animation,
    required this.begin,
    required this.end,
  });

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: Interval(begin, end, curve: Curves.easeOut),
      ),
      child: Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(
          color: Color(0xFF00BFEF),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

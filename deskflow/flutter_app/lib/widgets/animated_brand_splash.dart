import 'package:flutter/material.dart';
import '../core/theme.dart';

class AnimatedBrandSplash extends StatefulWidget {
  const AnimatedBrandSplash({super.key});
  @override
  State<AnimatedBrandSplash> createState() => _AnimatedBrandSplashState();
}

class _AnimatedBrandSplashState extends State<AnimatedBrandSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 1050),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller, curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, .12), end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76, height: 76,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(
                      color: AppTheme.primary.withValues(alpha: .24),
                      blurRadius: 28, offset: const Offset(0, 12),
                    )],
                  ),
                  child: const Icon(Icons.dashboard_customize_rounded,
                      color: Colors.white, size: 38),
                ),
                const SizedBox(height: 20),
                Text('DeskFlow', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text('Work smarter. Together.',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 28),
                const SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

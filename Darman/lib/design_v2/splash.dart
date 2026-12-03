import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'foundation.dart';
import 'splash_shapes.dart';

/// Independent from authentication. The caller provides the already resolved
/// destination and decides when a cold launch warrants this transition.
class V2SplashReveal extends StatefulWidget {
  const V2SplashReveal({super.key, required this.child, this.onFinished});

  final Widget child;
  final VoidCallback? onFinished;

  static const delay = Duration(milliseconds: 210);
  static const reveal = Duration(milliseconds: 890);
  static const easing = Cubic(.42, 0, .23, 1);

  @override
  State<V2SplashReveal> createState() => _V2SplashRevealState();
}

class _V2SplashRevealState extends State<V2SplashReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: V2SplashReveal.delay + V2SplashReveal.reveal,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onFinished?.call();
            });
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: RepaintBoundary(child: widget.child),
    builder: (context, child) {
      final elapsed =
          _controller.value *
          (V2SplashReveal.delay + V2SplashReveal.reveal).inMilliseconds;
      final linear =
          ((elapsed - V2SplashReveal.delay.inMilliseconds) /
                  V2SplashReveal.reveal.inMilliseconds)
              .clamp(0.0, 1.0);
      return V2SplashFrame(
        progress: V2SplashReveal.easing.transform(linear),
        child: child!,
      );
    },
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class V2SplashFrame extends StatelessWidget {
  const V2SplashFrame({
    super.key,
    required this.progress,
    required this.child,
    this.authoredMidpoint = false,
  });

  final double progress;
  final Widget child;

  /// Dedicated comparison with the independent Figma mid-motion frame.
  final bool authoredMidpoint;

  @override
  Widget build(BuildContext context) {
    final active = progress < 1 || authoredMidpoint;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: active ? Brightness.light : Brightness.dark,
        statusBarBrightness: active ? Brightness.dark : Brightness.light,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: active,
            child: IgnorePointer(ignoring: active, child: child),
          ),
          if (active)
            CustomPaint(
              painter: _Aperture(
                progress: progress,
                authoredMidpoint: authoredMidpoint,
              ),
            ),
          if (active)
            Align(
              // Figma center of the wordmark is at (196.4998245, 424.8686695).
              alignment: const Alignment(-.0000008934, -.0027779174),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Opacity(
                  opacity: authoredMidpoint ? 0.5699999928474426 : 1 - progress,
                  child: const V2Artwork(
                    'splash_wordmark',
                    width: 193.99832153320312,
                    height: 37.73733901977539,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Aperture extends CustomPainter {
  const _Aperture({required this.progress, required this.authoredMidpoint});
  final double progress;
  final bool authoredMidpoint;

  @override
  void paint(Canvas canvas, Size size) {
    final from = splashAperture[authoredMidpoint ? 1 : 0];
    final to = splashAperture[authoredMidpoint ? 1 : 2];
    final scale = math.max(size.width / 393, size.height / 852);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - 393 * scale) / 2,
      (size.height - 852 * scale) / 2,
    );
    canvas.scale(scale);
    final line = Path()..fillType = PathFillType.evenOdd;
    for (var i = 0; i < from.length; i++) {
      final values = from[i];
      double p(int j) => ui.lerpDouble(values[j], to[i][j], progress)!;
      if (values.isEmpty) {
        line.close();
      } else if (values.length == 6) {
        line.cubicTo(p(0), p(1), p(2), p(3), p(4), p(5));
      } else if (i == 0 || from[i - 1].isEmpty) {
        line.moveTo(p(0), p(1));
      } else {
        line.lineTo(p(0), p(1));
      }
    }
    canvas.drawPath(line, Paint()..color = V2Colors.brand);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Aperture oldDelegate) =>
      progress != oldDelegate.progress ||
      authoredMidpoint != oldDelegate.authoredMidpoint;
}

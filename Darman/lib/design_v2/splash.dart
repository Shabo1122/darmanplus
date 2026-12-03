import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
  late final Ticker _ticker;
  Duration _previousTick = Duration.zero;
  Duration _playbackTime = Duration.zero;
  double _progress = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_advance);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress = 1;
      _notifyFinished();
    } else {
      // Keep the destination's initial layout out of the reveal clock.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ticker.start();
      });
    }
  }

  void _advance(Duration elapsed) {
    final step = elapsed - _previousTick;
    _previousTick = elapsed;
    // A stalled startup frame should delay the reveal instead of skipping it.
    const maxStep = Duration(milliseconds: 48);
    _playbackTime += step > maxStep ? maxStep : step;
    final linear =
        ((_playbackTime - V2SplashReveal.delay).inMicroseconds /
                V2SplashReveal.reveal.inMicroseconds)
            .clamp(0.0, 1.0);
    final progress = V2SplashReveal.easing.transform(linear);
    if (progress != _progress) setState(() => _progress = progress);
    if (linear == 1) {
      _ticker.stop();
      _notifyFinished();
    }
  }

  void _notifyFinished() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFinished?.call();
    });
  }

  @override
  Widget build(BuildContext context) => V2SplashFrame(
    progress: _progress,
    child: RepaintBoundary(child: widget.child),
  );

  @override
  void dispose() {
    _ticker.dispose();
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
    final dx = (size.width - 393 * scale) / 2;
    final dy = (size.height - 852 * scale) / 2;
    canvas.translate(dx, dy);
    canvas.scale(scale);
    // The source's outer contour covers the frame. Limit it to the
    // visible viewport and interpolate only the authored D opening.
    final line = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(
        Rect.fromLTWH(
          -dx / scale,
          -dy / scale,
          size.width / scale,
          size.height / scale,
        ),
      );
    for (var i = 6; i < from.length; i++) {
      final values = from[i];
      double p(int j) => ui.lerpDouble(values[j], to[i][j], progress)!;
      if (values.isEmpty) {
        line.close();
      } else if (values.length == 6) {
        line.cubicTo(p(0), p(1), p(2), p(3), p(4), p(5));
      } else if (from[i - 1].isEmpty) {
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

import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class ChatVoiceHoldButton extends StatefulWidget {
  const ChatVoiceHoldButton({
    super.key,
    required this.holding,
    required this.onStart,
    required this.onRelease,
    required this.onLock,
    required this.onTapRecord,
    this.onPrepare,
  });

  final bool holding;
  final VoidCallback onStart;
  final ValueChanged<bool> onRelease;
  final VoidCallback onLock;
  final VoidCallback onTapRecord;
  final VoidCallback? onPrepare;

  @override
  State<ChatVoiceHoldButton> createState() => _ChatVoiceHoldButtonState();
}

class _ChatVoiceHoldButtonState extends State<ChatVoiceHoldButton> {
  static const _holdDelay = Duration(milliseconds: 240);
  static const _cancelDistance = 72.0;
  static const _lockDistance = 62.0;

  int? _pointer;
  bool _tracking = false;
  Offset _drag = Offset.zero;

  @override
  void didUpdateWidget(ChatVoiceHoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holding && !widget.holding) {
      _tracking = false;
      _pointer = null;
      _drag = Offset.zero;
    }
  }

  void _release(bool send) {
    if (!_tracking) return;
    setState(() {
      _tracking = false;
      _pointer = null;
      _drag = Offset.zero;
    });
    widget.onRelease(send);
  }

  void _move(Offset offset, bool rtl) {
    if (!_tracking) return;
    final cancel = rtl ? offset.dx : -offset.dx;
    if (cancel >= _cancelDistance) {
      _release(false);
    } else if (offset.dy <= -_lockDistance) {
      setState(() {
        _tracking = false;
        _pointer = null;
        _drag = Offset.zero;
      });
      widget.onLock();
    } else {
      setState(() {
        _drag = Offset(
          cancel.clamp(0.0, _cancelDistance) / _cancelDistance,
          (-offset.dy).clamp(0.0, _lockDistance) / _lockDistance,
        );
      });
    }
  }

  void _endPointer(PointerEvent event) {
    if (_pointer != event.pointer) return;
    setState(() => _pointer = null);
    if (event is PointerCancelEvent) _release(false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final holding = widget.holding;
    final expansion = holding ? 1.0 : (_pointer != null ? .28 : 0.0);
    final reveal = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Semantics(
      button: true,
      label: strings['voice'],
      hint: strings['voiceGestureHint'],
      excludeSemantics: true,
      onTap: widget.onTapRecord,
      onLongPress: widget.onTapRecord,
      child: Listener(
        onPointerDown: (event) {
          if (_pointer != null || event.buttons != kPrimaryButton) return;
          setState(() => _pointer = event.pointer);
          widget.onPrepare?.call();
        },
        onPointerUp: _endPointer,
        onPointerCancel: _endPointer,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: {
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (recognizer) => recognizer.onTap = widget.onTapRecord,
                ),
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(() => LongPressGestureRecognizer(duration: _holdDelay), (
                  recognizer,
                ) {
                  recognizer.onLongPressStart = (_) {
                    _tracking = true;
                    widget.onStart();
                  };
                  recognizer.onLongPressMoveUpdate = (details) =>
                      _move(details.offsetFromOrigin, rtl);
                  recognizer.onLongPressEnd = (_) => _release(true);
                  recognizer.onLongPressCancel = () => _release(false);
                }),
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                bottom: 74,
                end: 9,
                child: IgnorePointer(
                  child: AnimatedSlide(
                    offset: holding ? Offset.zero : const Offset(0, .2),
                    duration: reveal,
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: holding ? 1 : 0,
                      duration: reveal,
                      child: Transform.translate(
                        offset: Offset(0, reduceMotion ? 0 : -8 * _drag.dy),
                        child: Container(
                          width: 38,
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              V2Colors.surface,
                              V2Colors.brand.withValues(alpha: .16),
                              _drag.dy,
                            ),
                            borderRadius: BorderRadius.circular(V2Metrics.pill),
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                            color: Color.lerp(
                              V2Colors.detail,
                              V2Colors.brand,
                              _drag.dy,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(end: expansion),
                duration: reveal,
                curve: Curves.easeOutCubic,
                child: const Center(child: V2Artwork('voice', width: 21)),
                builder: (context, progress, icon) {
                  final lift = reduceMotion ? 0.0 : progress * 9;
                  final drag = reduceMotion ? Offset.zero : _drag;
                  final inward = reduceMotion
                      ? 0.0
                      : progress * 4 + drag.dx * 13;
                  return Transform.translate(
                    offset: Offset(
                      rtl ? inward : -inward,
                      -lift - drag.dy * 10,
                    ),
                    transformHitTests: false,
                    child: Transform.scale(
                      scale: 1 + progress * .44,
                      transformHitTests: false,
                      child: SizedBox.square(
                        key: const ValueKey('voice-mic-circle'),
                        dimension: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: V2Colors.brand,
                            boxShadow: [
                              BoxShadow(
                                color: V2Colors.brand.withValues(
                                  alpha: .16 * progress,
                                ),
                                spreadRadius: 5 * progress,
                              ),
                              BoxShadow(
                                color: V2Colors.brand.withValues(
                                  alpha: .11 * progress,
                                ),
                                blurRadius: 13 * progress,
                                offset: Offset(0, 3 * progress),
                              ),
                            ],
                          ),
                          child: icon,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _stamp(Duration elapsed) {
  final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
  final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

class ChatHeldVoiceInfo extends StatelessWidget {
  const ChatHeldVoiceInfo({
    super.key,
    required this.elapsed,
    required this.waveform,
    required this.recording,
  });

  final Duration elapsed;
  final List<double> waveform;
  final bool recording;

  @override
  Widget build(BuildContext context) {
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 8,
          children: [
            AnimatedContainer(
              duration: fade,
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: recording
                    ? Theme.of(context).colorScheme.error
                    : V2Colors.muted,
              ),
            ),
            Text(
              _stamp(elapsed),
              textDirection: TextDirection.ltr,
              style: v2Type(14, 19, weight: FontWeight.w500),
            ),
            if (constraints.maxWidth >= 204 &&
                MediaQuery.textScalerOf(context).scale(13) <= 16)
              SizedBox(
                width: 35,
                height: 22,
                child: CustomPaint(
                  painter: _RecordingWaveform(
                    waveform,
                    V2Colors.brand.withValues(alpha: .72),
                    showLatest: true,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                V2Strings.of(context)['slideToCancelVoice'],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: v2Type(13, 18, color: V2Colors.detail),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatLockedVoiceControls extends StatelessWidget {
  const ChatLockedVoiceControls({
    super.key,
    required this.elapsed,
    required this.paused,
    required this.recording,
    required this.waveform,
    required this.onDelete,
    required this.onPause,
    required this.onSend,
  });

  final Duration elapsed;
  final bool paused;
  final bool recording;
  final List<double> waveform;
  final VoidCallback? onDelete;
  final VoidCallback? onPause;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final color = paused ? V2Colors.muted : V2Colors.brand;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion,
      curve: Curves.easeOutCubic,
      builder: (context, progress, panel) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 7 * (1 - progress)),
          child: panel,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: V2Colors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              AnimatedContainer(
                duration: motion,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: paused ? V2Colors.field : V2Colors.paleBlue,
                  borderRadius: BorderRadius.circular(V2Metrics.pill),
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    AnimatedContainer(
                      duration: motion,
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: recording && !paused
                            ? Theme.of(context).colorScheme.error
                            : V2Colors.muted,
                      ),
                    ),
                    Text(
                      _stamp(elapsed),
                      textDirection: TextDirection.ltr,
                      style: v2Type(14, 19, weight: FontWeight.w500),
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 22,
                        child: CustomPaint(
                          painter: _RecordingWaveform(waveform, color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  V2IconAction(
                    label: strings['discardVoice'],
                    onPressed: onDelete,
                    art: V2Artwork(
                      'profile_delete',
                      width: 18,
                      tint: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  V2IconAction(
                    label: strings[paused ? 'resumeVoice' : 'pauseVoice'],
                    onPressed: onPause,
                    fill: V2Colors.field,
                    visualSize: 38,
                    art: AnimatedSwitcher(
                      duration: motion,
                      child: Icon(
                        paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                        key: ValueKey(paused),
                        size: 22,
                        color: V2Colors.ink,
                      ),
                    ),
                  ),
                  V2IconAction(
                    label: strings['send'],
                    onPressed: onSend,
                    fill: onSend == null ? V2Colors.muted : V2Colors.brand,
                    visualSize: 44,
                    art: const V2Artwork('chat_send', width: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordingWaveform extends CustomPainter {
  const _RecordingWaveform(this.samples, this.color, {this.showLatest = false});

  final List<double> samples;
  final Color color;
  final bool showLatest;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0) return;
    final count = (size.width / 5).floor();
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final index = showLatest
          ? (samples.length - count + i).clamp(0, samples.length - 1)
          : i * samples.length ~/ count;
      final sample = samples[index];
      final half = 1 + sample * 8;
      final x = (i + .5) * size.width / count;
      canvas.drawLine(
        Offset(x, size.height / 2 - half),
        Offset(x, size.height / 2 + half),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RecordingWaveform oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.color != color ||
      oldDelegate.showLatest != showLatest;
}

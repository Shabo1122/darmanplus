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
    required this.onHint,
    required this.onAccessibleRecord,
    this.onPrepare,
  });

  final bool holding;
  final VoidCallback onStart;
  final ValueChanged<bool> onRelease;
  final VoidCallback onLock;
  final VoidCallback onHint;
  final VoidCallback onAccessibleRecord;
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
      _drag = Offset.zero;
    }
  }

  void _release(bool send) {
    if (!_tracking) return;
    setState(() {
      _tracking = false;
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
    final press = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 110);
    final reveal = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final holding = widget.holding;
    final pointerDown = _pointer != null;
    return Semantics(
      button: true,
      label: strings['voice'],
      hint: strings['holdToRecord'],
      excludeSemantics: true,
      onTap: widget.onAccessibleRecord,
      onLongPress: widget.onAccessibleRecord,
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
                  (recognizer) => recognizer.onTap = widget.onHint,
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
                bottom: 56,
                end: 5,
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
              Transform.translate(
                offset: reduceMotion
                    ? Offset.zero
                    : Offset((rtl ? 1 : -1) * 13 * _drag.dx, -10 * _drag.dy),
                transformHitTests: false,
                child: AnimatedScale(
                  scale: holding ? 1.14 : (pointerDown ? .92 : 1),
                  duration: holding ? reveal : press,
                  curve: holding ? Curves.easeOutBack : Curves.easeOutCubic,
                  child: AnimatedContainer(
                    duration: reveal,
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: V2Colors.brand,
                      boxShadow: [
                        BoxShadow(
                          color: V2Colors.brand.withValues(
                            alpha: holding ? .18 : 0,
                          ),
                          spreadRadius: holding ? 6 : 0,
                        ),
                        BoxShadow(
                          color: V2Colors.brand.withValues(
                            alpha: holding ? .08 : 0,
                          ),
                          spreadRadius: holding ? 11 : 0,
                        ),
                      ],
                    ),
                    child: const Center(child: V2Artwork('voice', width: 21)),
                  ),
                ),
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
    required this.waveform,
    required this.onDelete,
    required this.onPause,
    required this.onSend,
  });

  final Duration elapsed;
  final bool paused;
  final List<double> waveform;
  final VoidCallback? onDelete;
  final VoidCallback? onPause;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final color = paused ? V2Colors.muted : V2Colors.brand;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: V2Colors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              spacing: 10,
              children: [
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
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 150),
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
                  visualSize: 42,
                  art: const V2Artwork('chat_send', width: 20),
                ),
              ],
            ),
          ],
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

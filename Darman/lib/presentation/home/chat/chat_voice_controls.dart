import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/foundation.dart';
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
    this.onCancelProgress,
  });

  final bool holding;
  final VoidCallback onStart;
  final ValueChanged<bool> onRelease;
  final VoidCallback onLock;
  final VoidCallback onTapRecord;
  final VoidCallback? onPrepare;
  final ValueChanged<double>? onCancelProgress;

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
    }
  }

  void _release(bool send) {
    if (!_tracking) return;
    setState(() {
      _tracking = false;
      _pointer = null;
    });
    widget.onRelease(send);
  }

  void _move(Offset offset, bool rtl) {
    if (!_tracking) return;
    final cancel = (rtl ? offset.dx : -offset.dx) / _cancelDistance;
    final lock = -offset.dy / _lockDistance;
    if (cancel >= 1 && cancel >= lock) {
      _release(false);
    } else if (lock >= 1) {
      setState(() {
        _tracking = false;
        _pointer = null;
      });
      widget.onLock();
    } else {
      final cancelProgress = cancel.clamp(0.0, 1.0);
      setState(() => _drag = Offset(cancelProgress, lock.clamp(0.0, 1.0)));
      widget.onCancelProgress?.call(cancelProgress);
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
          setState(() {
            _pointer = event.pointer;
            _drag = Offset.zero;
          });
          widget.onCancelProgress?.call(0);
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
                bottom: 69,
                end: 8,
                child: IgnorePointer(
                  child: AnimatedSlide(
                    offset: holding ? Offset.zero : const Offset(0, .15),
                    duration: reveal,
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: holding ? 1 : 0,
                      duration: reveal,
                      child: _VoiceLockGuide(progress: _drag.dy),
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
                  final drag = reduceMotion ? Offset.zero : _drag * progress;
                  final inward = reduceMotion
                      ? 0.0
                      : progress * 4 + drag.dx * 24;
                  return Transform.translate(
                    offset: Offset(
                      rtl ? inward : -inward,
                      -lift - drag.dy * 35,
                    ),
                    transformHitTests: false,
                    child: Transform.scale(
                      scale: 1 + progress * .44 - drag.dy * .19,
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

class _VoiceLockGuide extends StatelessWidget {
  const _VoiceLockGuide({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('voice-lock-guide'),
    width: 40,
    height: 82,
    padding: const EdgeInsets.symmetric(vertical: 7),
    decoration: BoxDecoration(
      color: V2Colors.surface,
      borderRadius: BorderRadius.circular(V2Metrics.pill),
      boxShadow: [
        BoxShadow(
          color: V2Colors.ink.withValues(alpha: .07),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox.square(
          dimension: 28,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.lerp(V2Colors.field, V2Colors.paleBlue, progress),
            ),
            child: Center(
              child: V2Artwork(
                progress >= .72 ? 'consult_lock' : 'chat_unlocked',
                width: 17,
                tint: Color.lerp(V2Colors.detail, V2Colors.brand, progress),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: RotatedBox(
            quarterTurns: -1,
            child: V2Artwork(
              'discovery_next',
              width: 15,
              tint: Color.lerp(V2Colors.muted, V2Colors.brand, progress),
            ),
          ),
        ),
      ],
    ),
  );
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
    required this.cancelProgress,
  });

  final Duration elapsed;
  final List<double> waveform;
  final bool recording;
  final ValueListenable<double> cancelProgress;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(13, 9, 22, 9),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 6,
          children: [
            V2Artwork(
              'voice',
              width: 17,
              tint: recording
                  ? Theme.of(context).colorScheme.error
                  : V2Colors.muted,
            ),
            Text(
              _stamp(elapsed),
              textDirection: TextDirection.ltr,
              style: v2Type(14, 19, weight: FontWeight.w500),
            ),
            if (constraints.maxWidth >= 214 &&
                MediaQuery.textScalerOf(context).scale(13) <= 16)
              SizedBox(
                width: 30,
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
              child: ValueListenableBuilder<double>(
                valueListenable: cancelProgress,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 3,
                  children: [
                    RotatedBox(
                      quarterTurns: rtl ? 0 : 2,
                      child: const V2Artwork(
                        'discovery_next',
                        width: 13,
                        tint: V2Colors.detail,
                      ),
                    ),
                    Flexible(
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
                builder: (context, progress, hint) => ClipRect(
                  child: Transform.translate(
                    offset: Offset(
                      reduceMotion ? 0 : (rtl ? 1 : -1) * progress * 19,
                      0,
                    ),
                    child: Opacity(
                      opacity: reduceMotion ? 1 : 1 - progress * .35,
                      child: hint,
                    ),
                  ),
                ),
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
                      child: V2Artwork(
                        paused ? 'play_incoming' : 'chat_pause',
                        key: ValueKey(paused),
                        width: 21,
                        tint: V2Colors.ink,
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

import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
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
  });

  final bool holding;
  final VoidCallback onStart;
  final ValueChanged<bool> onRelease;
  final VoidCallback onLock;
  final VoidCallback onHint;
  final VoidCallback onAccessibleRecord;

  @override
  State<ChatVoiceHoldButton> createState() => _ChatVoiceHoldButtonState();
}

class _ChatVoiceHoldButtonState extends State<ChatVoiceHoldButton> {
  bool _tracking = false;

  void _release(bool send) {
    if (!_tracking) return;
    _tracking = false;
    widget.onRelease(send);
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: strings['voice'],
      hint: strings['holdToRecord'],
      excludeSemantics: true,
      onTap: widget.onAccessibleRecord,
      onLongPress: widget.onAccessibleRecord,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onHint,
        onLongPressStart: (_) {
          _tracking = true;
          widget.onStart();
        },
        onLongPressMoveUpdate: (details) {
          if (!_tracking) return;
          final offset = details.localOffsetFromOrigin;
          if ((rtl ? offset.dx : -offset.dx) > 72) {
            _release(false);
          } else if (offset.dy < -62) {
            _tracking = false;
            widget.onLock();
          }
        },
        onLongPressEnd: (_) => _release(true),
        onLongPressCancel: () => _release(false),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            PositionedDirectional(
              bottom: 54,
              end: 5,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: widget.holding ? 1 : 0,
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  child: Container(
                    width: 38,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: V2Colors.surface,
                      borderRadius: BorderRadius.circular(V2Metrics.pill),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 19,
                          color: V2Colors.detail,
                        ),
                        Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 17,
                          color: V2Colors.detail,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedScale(
              scale: widget.holding ? 1.13 : 1,
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: const SizedBox.square(
                dimension: 48,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: V2Colors.brand,
                  ),
                  child: Center(child: V2Artwork('voice', width: 21)),
                ),
              ),
            ),
          ],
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
  const ChatHeldVoiceInfo({super.key, required this.elapsed});

  final Duration elapsed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
    child: Row(
      spacing: 8,
      children: [
        Icon(Icons.circle, size: 8, color: Theme.of(context).colorScheme.error),
        Text(
          _stamp(elapsed),
          textDirection: TextDirection.ltr,
          style: v2Type(14, 19, weight: FontWeight.w500),
        ),
        Expanded(
          child: Text(
            V2Strings.of(context)['slideToCancelVoice'],
            textAlign: TextAlign.end,
            style: v2Type(13, 18, color: V2Colors.detail),
          ),
        ),
      ],
    ),
  );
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
  const _RecordingWaveform(this.samples, this.color);

  final List<double> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0) return;
    final count = (size.width / 5).floor();
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final sample = samples[i * samples.length ~/ count];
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
      oldDelegate.samples != samples || oldDelegate.color != color;
}

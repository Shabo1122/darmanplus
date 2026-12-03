import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'foundation.dart';
import 'localization.dart';

enum V2WallpaperState {
  draft('draft'),
  conversation('conversation'),
  attachments('attachments'),
  request('request'),
  waitingFull('waiting_full'),
  waitingPartial('waiting_partial'),
  medicines('medicines'),
  connected('connected');

  const V2WallpaperState(this.asset);
  final String asset;
  int get designHeight => switch (this) {
    request || waitingFull || waitingPartial => 690,
    _ => 722,
  };
}

class V2AttachmentSheet extends StatelessWidget {
  const V2AttachmentSheet({
    super.key,
    required this.onCamera,
    required this.onGallery,
    required this.onDocument,
    this.gallery,
  });

  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onDocument;
  final Widget? gallery;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final actions = Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        spacing: 9,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, action) in [
            ('camera', onCamera),
            ('gallery', onGallery),
            ('document', onDocument),
          ])
            Expanded(
              child: V2Tap(
                label: strings[label],
                onTap: action,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: V2Colors.neutral,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 44,
                          child: Center(
                            child: V2Artwork('attachment_$label', width: 23),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings[label],
                        textAlign: TextAlign.center,
                        style: v2Type(
                          14,
                          19,
                          weight: FontWeight.w500,
                          tracking: -3,
                          percent: true,
                          color: V2Colors.strongInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Material(
      color: V2Colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        top: false,
        bottom: gallery == null,
        child: gallery == null
            ? actions
            : LayoutBuilder(
                builder: (context, box) => Column(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: box.maxHeight * .75,
                      ),
                      child: SingleChildScrollView(child: actions),
                    ),
                    Expanded(child: gallery!),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Keeps the native artwork size on smaller widths. Wider viewports scale
/// uniformly. A taller viewport repeats the whole authored field vertically.
class V2ChatWallpaper extends StatelessWidget {
  const V2ChatWallpaper({
    super.key,
    this.state = V2WallpaperState.conversation,
    required this.child,
  });

  final V2WallpaperState state;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: V2Colors.chatBacking,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRect(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = math.max(box.maxWidth, 393.0);
                  final height = state.designHeight * width / 393;
                  final count = (box.maxHeight / height).ceil();
                  return OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: width,
                    maxWidth: width,
                    minHeight: count * height,
                    maxHeight: count * height,
                    child: Column(
                      children: [
                        for (var i = 0; i < count; i++)
                          SvgPicture.asset(
                            'assets/v2/wallpaper/${state.asset}.svg',
                            width: width,
                            height: height,
                            excludeFromSemantics: true,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

class V2ChatHeader extends StatelessWidget {
  const V2ChatHeader({
    super.key,
    required this.name,
    required this.specialty,
    required this.backLabel,
    required this.videoLabel,
    required this.verifiedLabel,
    required this.onBack,
    required this.onVideo,
    this.verified = true,
    this.avatar,
    this.avatarFallback,
    this.onPeerTap,
    this.showVideo = true,
    this.online = false,
    this.subtitleAccent = false,
    this.trailing,
    this.actionsMenu,
  });

  final String name;
  final String specialty;
  final String backLabel;
  final String videoLabel;
  final String verifiedLabel;
  final VoidCallback onBack;
  final VoidCallback? onVideo;
  final bool verified;
  final ImageProvider? avatar;
  final Widget? avatarFallback;
  final VoidCallback? onPeerTap;
  final bool showVideo;
  final bool online;
  final bool subtitleAccent;
  final Widget? trailing;
  final Widget? actionsMenu;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          V2IconAction(
            label: backLabel,
            onPressed: onBack,
            art: const Padding(
              padding: EdgeInsetsDirectional.only(end: 4),
              child: V2Artwork('chat_back', width: 24, directional: true),
            ),
          ),
          const SizedBox(width: 2),
          V2Tap(
            onTap: onPeerTap,
            child: V2Avatar(
              diameter: 44,
              image: avatar,
              available: online,
              fallback: avatarFallback,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: V2Tap(
              onTap: onPeerTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: v2Type(
                            16,
                            20,
                            weight: FontWeight.w500,
                            tracking: -3,
                            percent: true,
                            color: V2Colors.strongInk,
                          ),
                        ),
                      ),
                      if (verified) ...[
                        const SizedBox(width: 4),
                        V2VerificationBadge(label: verifiedLabel),
                      ],
                    ],
                  ),
                  Text(
                    specialty,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: v2Type(
                      13,
                      17,
                      tracking: .25,
                      color: subtitleAccent
                          ? V2Colors.brand
                          : V2Colors.secondaryInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (trailing case final control?)
            control
          else if (showVideo)
            V2IconAction(
              label: videoLabel,
              onPressed: onVideo,
              fill: V2Colors.paleBlue,
              art: const V2Artwork('video', width: 23),
            ),
          if (actionsMenu case final menu?) menu,
        ],
      ),
    ),
  );
}

/// Expands from the top edge and keeps the outgoing surface in layout until
/// the reverse animation settles.
class V2ChatReveal extends StatelessWidget {
  const V2ChatReveal({super.key, required this.child});

  final Widget? child;
  static const duration = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : duration,
    switchInCurve: Curves.easeInOutCubic,
    switchOutCurve: Curves.easeInOutCubic,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final outgoing in previous)
          IgnorePointer(child: ExcludeSemantics(child: outgoing)),
        if (current != null) current,
      ],
    ),
    transitionBuilder: (child, progress) => SizeTransition(
      sizeFactor: progress,
      axisAlignment: -1,
      child: FadeTransition(opacity: progress, child: child),
    ),
    child: child == null
        ? const SizedBox.shrink(key: ValueKey(false))
        : KeyedSubtree(key: const ValueKey(true), child: child!),
  );
}

class V2ChatFinishPanel extends StatelessWidget {
  const V2ChatFinishPanel({
    super.key,
    this.onEndConsultation,
    this.onEndFollowUp,
    this.ending = false,
  });

  final VoidCallback? onEndConsultation;
  final VoidCallback? onEndFollowUp;
  final bool ending;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    return ColoredBox(
      color: V2Colors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            for (final (label, busyLabel, action) in [
              ('endConsultation', 'endingConsultation', onEndConsultation),
              ('endFollowUp', 'endingFollowUp', onEndFollowUp),
            ])
              if (action != null)
                V2PrimaryButton(
                  label: strings[ending ? busyLabel : label],
                  labelStyle: v2Type(14, 19, weight: FontWeight.w500),
                  fill: errorColor.withValues(alpha: .08),
                  foreground: errorColor,
                  onPressed: ending ? null : action,
                  leading: ending
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.stop_circle_outlined,
                          color: errorColor,
                          size: 20,
                        ),
                ),
          ],
        ),
      ),
    );
  }
}

class V2LockedVideoAction extends StatelessWidget {
  const V2LockedVideoAction({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => V2IconAction(
    label: label,
    onPressed: onPressed,
    fill: V2Colors.neutral,
    art: const SizedBox.square(
      dimension: 44,
      child: Stack(
        children: [
          Center(child: V2Artwork('consult_video_disabled', width: 23)),
          PositionedDirectional(
            bottom: 1,
            end: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: V2Colors.surface,
              ),
              child: SizedBox.square(
                dimension: 15,
                child: Center(
                  child: V2Artwork('consult_video_lock', width: 10),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class V2DateMarker extends StatelessWidget {
  const V2DateMarker(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(minWidth: 58, minHeight: 27),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: V2Colors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: v2Type(12, 17, color: V2Colors.strongInk),
      ),
    ),
  );
}

/// Sender ownership is supplied by the caller. The same layout supports both
/// patient and doctor views and preserves LTR timestamps inside RTL messages.
class V2MessageBubble extends StatelessWidget {
  const V2MessageBubble({
    super.key,
    required this.mine,
    required this.content,
    this.avatar,
    this.avatarFallback,
    this.avatarBackground = V2Colors.neutral,
    this.width = 255,
    this.padding = const EdgeInsetsDirectional.fromSTEB(11, 9, 11, 8),
  });

  final bool mine;
  final Widget content;
  final ImageProvider? avatar;
  final Widget? avatarFallback;
  final Color avatarBackground;
  final double width;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final sender = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: V2Colors.surface),
      ),
      child: V2Avatar(
        diameter: 30,
        image: avatar,
        background: avatarBackground,
        fallback: avatarFallback,
      ),
    );
    const normal = Radius.circular(17);
    const tail = Radius.circular(6);
    final bubble = Flexible(
      child: Container(
        width: width,
        padding: padding,
        decoration: BoxDecoration(
          color: mine ? V2Colors.brand : V2Colors.surface,
          borderRadius: BorderRadiusDirectional.only(
            topStart: normal,
            topEnd: normal,
            bottomStart: mine ? normal : tail,
            bottomEnd: mine ? tail : normal,
          ),
        ),
        child: content,
      ),
    );
    return Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: mine
          ? [bubble, const SizedBox(width: 8), sender]
          : [sender, const SizedBox(width: 8), bubble],
    );
  }
}

class V2SwipeToReply extends StatefulWidget {
  const V2SwipeToReply({
    super.key,
    required this.mine,
    required this.onReply,
    required this.child,
  });

  final bool mine;
  final VoidCallback? onReply;
  final Widget child;

  @override
  State<V2SwipeToReply> createState() => _V2SwipeToReplyState();
}

class _V2SwipeToReplyState extends State<V2SwipeToReply>
    with SingleTickerProviderStateMixin {
  static const _replyThreshold = 36.0;
  static const _maxDistance = 44.0;
  static const _badgeSize = 28.0;

  late final _distance = AnimationController.unbounded(vsync: this);
  double _dragDistance = 0;
  bool _didReachThreshold = false;

  @override
  void didUpdateWidget(V2SwipeToReply oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onReply == null || oldWidget.mine != widget.mine) {
      _distance.value = 0;
    }
  }

  void _start() {
    _distance.stop();
    _dragDistance = 0;
    _didReachThreshold = false;
  }

  void _drag(double delta) {
    _dragDistance += delta;
    _distance.value = (_dragDistance * .85).clamp(0.0, _maxDistance);
    if (delta > 0 &&
        _distance.value >= _replyThreshold &&
        !_didReachThreshold) {
      _didReachThreshold = true;
      HapticFeedback.selectionClick();
    }
  }

  void _settle() {
    if (_distance.value == 0 || MediaQuery.disableAnimationsOf(context)) {
      _distance.value = 0;
      return;
    }
    _distance.animateBack(
      0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    final reply = _didReachThreshold && _distance.value >= _replyThreshold;
    _settle();
    if (reply) widget.onReply?.call();
  }

  @override
  void dispose() {
    _distance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left =
        widget.mine == (Directionality.of(context) == TextDirection.ltr);
    final direction = left ? -1.0 : 1.0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onReply != null;

    return Listener(
      // Flutter ends an accepted drag even if its pointer was cancelled.
      onPointerCancel: enabled ? (_) => _didReachThreshold = false : null,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: enabled ? (_) => _start() : null,
        onHorizontalDragUpdate: enabled
            ? (details) => _drag(details.delta.dx * direction)
            : null,
        onHorizontalDragEnd: enabled ? (_) => _finish() : null,
        onHorizontalDragCancel: enabled ? _settle : null,
        child: AnimatedBuilder(
          animation: _distance,
          child: widget.child,
          builder: (context, message) {
            final distance = _distance.value;
            final reveal = ((distance - 14) / (_replyThreshold - 14)).clamp(
              0.0,
              1.0,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (reveal > 0)
                  Positioned(
                    left: left ? null : 7,
                    right: left ? 7 : null,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Opacity(
                          opacity: reveal,
                          child: Transform.scale(
                            scale: reduceMotion ? 1 : .85 + reveal * .15,
                            child: const SizedBox.square(
                              key: ValueKey('swipe-reply-badge'),
                              dimension: _badgeSize,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: V2Colors.paleBlue,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: V2Artwork(
                                    'chat_reply',
                                    width: 17,
                                    directional: true,
                                    tint: V2Colors.brand,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(direction * distance, 0),
                  child: message,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class V2MessageText extends StatelessWidget {
  const V2MessageText(this.text, this.time, {super.key, required this.mine});
  final String text;
  final String time;
  final bool mine;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: v2Type(
            14,
            20,
            tracking: .10000000149011612,
            color: mine ? V2Colors.surface : V2Colors.strongInk,
          ),
        ),
      ),
      const SizedBox(height: 5),
      V2MessageTime(time, mine: mine),
    ],
  );
}

class V2MessageTime extends StatelessWidget {
  const V2MessageTime(
    this.time, {
    super.key,
    required this.mine,
    this.line = 14,
  });
  final String time;
  final bool mine;
  final double line;

  @override
  Widget build(BuildContext context) => Text(
    time,
    textDirection: TextDirection.ltr,
    style: v2Type(
      11,
      line,
      tracking: .10000000149011612,
      color: mine
          ? V2Colors.surface.withValues(alpha: .9098039269447327)
          : V2Colors.secondaryInk,
    ),
  );
}

class V2VoiceMessage extends StatelessWidget {
  const V2VoiceMessage({
    super.key,
    required this.mine,
    required this.duration,
    required this.metadata,
    required this.waveform,
    required this.playLabel,
    required this.onPlay,
    this.playing = false,
    this.loading = false,
    this.playExtent = 34,
  });

  final bool mine;
  final String duration;
  final Widget metadata;
  final Widget waveform;
  final String playLabel;
  final VoidCallback? onPlay;
  final bool playing;
  final bool loading;
  final double playExtent;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      V2IconAction(
        label: playLabel,
        onPressed: loading ? null : onPlay,
        extent: playExtent,
        visualSize: 34,
        fill: mine ? V2Colors.surface : V2Colors.paleBlue,
        art: loading
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: V2Colors.brand,
                ),
              )
            : V2Artwork(
                playing
                    ? 'chat_pause'
                    : (mine ? 'play_outgoing' : 'play_incoming'),
                width: 19,
                tint: playing ? V2Colors.brand : null,
              ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          children: [
            const SizedBox(height: 4),
            Align(alignment: AlignmentDirectional.centerStart, child: waveform),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  duration,
                  textDirection: TextDirection.ltr,
                  style: v2Type(
                    12,
                    16,
                    weight: FontWeight.w500,
                    tracking: -3,
                    percent: true,
                    color: mine ? V2Colors.surface : V2Colors.detail,
                  ),
                ),
                Flexible(child: metadata),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class V2VoiceWaveform extends StatelessWidget {
  const V2VoiceWaveform({super.key, required this.mine, this.progress = 0});

  final bool mine;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final asset = mine ? 'wave_outgoing' : 'wave_incoming';
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = math.min(bounds.maxWidth, 170.0);
        return SizedBox(
          width: width,
          height: 26,
          child: Stack(
            fit: StackFit.expand,
            children: [
              V2Artwork(asset, width: width, height: 26),
              if (progress > 0)
                ClipRect(
                  clipper: _VoiceProgressClip(progress),
                  child: V2Artwork(
                    asset,
                    width: width,
                    height: 26,
                    tint: mine ? V2Colors.surface : V2Colors.brand,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VoiceProgressClip extends CustomClipper<Rect> {
  const _VoiceProgressClip(this.progress);

  final double progress;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(_VoiceProgressClip oldClipper) =>
      oldClipper.progress != progress;
}

class V2ReplyPreview extends StatelessWidget {
  const V2ReplyPreview({
    super.key,
    required this.title,
    required this.snippet,
    required this.dismissLabel,
    required this.onDismiss,
  });

  final String title;
  final String snippet;
  final String dismissLabel;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: V2Colors.surface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 3, 3, 3),
      child: Row(
        spacing: 9,
        children: [
          const SizedBox.square(
            dimension: 32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: V2Colors.paleBlue,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: V2Artwork(
                  'chat_reply',
                  width: 17,
                  directional: true,
                  tint: V2Colors.brand,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: v2Type(13, 17, weight: FontWeight.w500),
                ),
                Text(
                  snippet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: v2Type(12, 17, color: V2Colors.detail),
                ),
              ],
            ),
          ),
          V2IconAction(
            label: dismissLabel,
            onPressed: onDismiss,
            visualSize: 32,
            fill: V2Colors.field,
            art: const V2Artwork(
              'auth_close',
              width: 16,
              tint: V2Colors.detail,
            ),
          ),
        ],
      ),
    ),
  );
}

class V2MessageComposer extends StatelessWidget {
  const V2MessageComposer({
    super.key,
    required this.hint,
    required this.attachLabel,
    required this.voiceLabel,
    required this.onAttach,
    required this.onVoice,
    this.controller,
    this.onChanged,
    this.maxLines = 1,
    this.actionArt = const V2Artwork('voice', width: 21),
    this.focusNode,
    this.onFieldTap,
    this.attachOpen = false,
    this.inputContent,
    this.action,
  });

  final String hint;
  final String attachLabel;
  final String voiceLabel;
  final VoidCallback? onAttach;
  final VoidCallback? onVoice;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final Widget actionArt;
  final FocusNode? focusNode;
  final VoidCallback? onFieldTap;
  final bool attachOpen;
  final Widget? inputContent;
  final Widget? action;

  static void requestKeyboard(FocusNode focusNode) {
    final editor = focusNode.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (editor != null) {
      editor.requestKeyboard();
    } else {
      focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 8,
    children: [
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: V2Colors.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .07999999821186066),
                blurRadius: 15,
              ),
            ],
          ),
          child:
              inputContent ??
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: V2Field(
                      controller: controller,
                      focusNode: focusNode,
                      onTap: onFieldTap,
                      onChanged: onChanged,
                      maxLines: maxLines,
                      keyboardType: maxLines > 1
                          ? TextInputType.multiline
                          : null,
                      action: maxLines > 1 ? TextInputAction.newline : null,
                      capitalization: TextCapitalization.sentences,
                      hint: hint,
                      semanticLabel: hint,
                      style: v2Type(14, 19, tracking: .10000000149011612),
                      placeholderStyle: v2Type(
                        14,
                        19,
                        tracking: .10000000149011612,
                        color: V2Colors.secondaryInk,
                      ),
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        15,
                        10,
                        4,
                        10,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: V2IconAction(
                      label: attachLabel,
                      onPressed: onAttach,
                      fill: attachOpen ? V2Colors.field : null,
                      extent: 44,
                      art: const V2Artwork('attach', width: 20),
                    ),
                  ),
                ],
              ),
        ),
      ),
      action ??
          V2IconAction(
            label: voiceLabel,
            onPressed: onVoice,
            fill: V2Colors.brand,
            visualSize: 48,
            art: actionArt,
          ),
    ],
  );
}

/// Presentation only. Remaining time and the label come from the existing
/// consultation state machine when this is adopted by the application.
class V2ConsultationCountdown extends StatelessWidget {
  const V2ConsultationCountdown({
    super.key,
    required this.label,
    required this.remaining,
    required this.total,
  });

  final String label;
  final Duration? remaining;
  final Duration total;

  @override
  Widget build(BuildContext context) {
    final milliseconds = math.max(0, remaining?.inMilliseconds ?? 0);
    final seconds = (milliseconds + 999) ~/ 1000;
    final stamp = remaining == null
        ? '--:--'
        : '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    final fraction =
        (remaining == null
                ? 1.0
                : milliseconds / math.max(1, total.inMilliseconds))
            .clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 156,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (fraction == 1)
                const V2Artwork('waiting_track', width: 156)
              else
                Positioned.fill(
                  child: CustomPaint(painter: _CountdownRing(fraction)),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    stamp,
                    textDirection: TextDirection.ltr,
                    style: v2Type(
                      38,
                      46,
                      weight: FontWeight.w500,
                      tracking: -4,
                      percent: true,
                      color: V2Colors.strongInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Text(
          label,
          textAlign: TextAlign.center,
          style: v2Type(
            20,
            27,
            weight: FontWeight.w500,
            tracking: -4,
            percent: true,
          ),
        ),
      ],
    );
  }
}

class _CountdownRing extends CustomPainter {
  const _CountdownRing(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 71,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(circle, stroke..color = const Color(0xffb2d1ef));
    if (fraction > 0) {
      canvas.drawArc(
        circle,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        stroke..color = V2Colors.brand,
      );
    }
  }

  @override
  bool shouldRepaint(_CountdownRing oldDelegate) =>
      fraction != oldDelegate.fraction;
}

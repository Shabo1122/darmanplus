import 'dart:async';
import 'package:darmaan/core/models/video_call_invite.dart';
import 'package:darmaan/presentation/home/video_call/video_call_invite_repository.dart';
import 'package:darmaan/presentation/home/video_call/video_call_screen.dart';
import 'package:darmaan/design_v2/call.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter/material.dart';

class OutgoingVideoCallScreen extends StatefulWidget {
  const OutgoingVideoCallScreen({
    super.key,
    required this.invite,
    required this.isDoctor,
    this.peerDisplayName,
    this.peerAvatarUrl,
    this.peerSubtitle = '',
    this.peerVerified = false,
  });
  final VideoCallInvite invite;
  final bool isDoctor;
  final String? peerDisplayName;
  final String? peerAvatarUrl;
  final String peerSubtitle;
  final bool peerVerified;
  @override
  State<OutgoingVideoCallScreen> createState() =>
      _OutgoingVideoCallScreenState();
}

class _OutgoingVideoCallScreenState extends State<OutgoingVideoCallScreen> {
  final _repository = VideoCallInviteRepository();
  StreamSubscription<VideoCallInvite>? _subscription;
  Timer? _timeout;
  Timer? _watchRetryTimer;
  bool _finished = false;
  bool _signalReconnecting = false;

  String get _peerName {
    final profileName = widget.peerDisplayName?.trim();
    return profileName?.isNotEmpty == true
        ? profileName!
        : widget.invite.calleeName;
  }

  @override
  void initState() {
    super.initState();
    _subscribeToInvite();
    final remaining = widget.invite.expiresAt.difference(
      DateTime.now().toUtc(),
    );
    _timeout = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => _cancel(timedOut: true),
    );
  }

  void _subscribeToInvite() {
    if (_finished || !mounted) return;
    _watchRetryTimer?.cancel();
    _subscription?.cancel();
    _subscription = _repository
        .watchInvite(widget.invite.id)
        .listen(
          (invite) {
            if (mounted && _signalReconnecting) {
              setState(() => _signalReconnecting = false);
            }
            _changed(invite);
          },
          onError: (_) {
            if (_finished || !mounted) return;
            setState(() => _signalReconnecting = true);
            _watchRetryTimer = Timer(
              const Duration(seconds: 2),
              _subscribeToInvite,
            );
          },
        );
  }

  Future<void> _changed(VideoCallInvite invite) async {
    if (_finished || !mounted) return;
    if (invite.status == VideoCallInviteStatus.accepted) {
      _finished = true;
      _timeout?.cancel();
      _watchRetryTimer?.cancel();
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            bookingId: invite.bookingId,
            peerName: _peerName,
            isDoctor: widget.isDoctor,
            peerAvatarUrl: widget.peerAvatarUrl,
            peerSubtitle: widget.peerSubtitle,
            peerVerified: widget.peerVerified,
          ),
        ),
      );
    } else if (invite.status != VideoCallInviteStatus.ringing) {
      _finished = true;
      _timeout?.cancel();
      _watchRetryTimer?.cancel();
      final key = switch (invite.status) {
        VideoCallInviteStatus.declined => 'callDeclinedByPeer',
        VideoCallInviteStatus.expired => 'callTimedOut',
        VideoCallInviteStatus.cancelled => 'callCancelledNotice',
        _ => 'callEndedBeforeConnection',
      };
      _closeWithMessage(key);
    }
  }

  Future<void> _cancel({bool timedOut = false}) async {
    if (_finished) return;
    _finished = true;
    _timeout?.cancel();
    _watchRetryTimer?.cancel();
    _subscription?.cancel();
    unawaited(_repository.cancel(widget.invite.id).catchError((_) {}));
    if (mounted) {
      _closeWithMessage(timedOut ? 'callTimedOut' : 'callCancelledNotice');
    }
  }

  void _closeWithMessage(String key) {
    final locale = V2LocaleHost.of(context)?.value;
    final strings = V2Strings.forLocale(locale);
    Navigator.pop(context, strings[key].replaceFirst('{name}', _peerName));
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _timeout?.cancel();
    _watchRetryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: V2CallInvitation(
      name: _peerName,
      avatarUrl: widget.peerAvatarUrl,
      verified: widget.peerVerified,
      incoming: false,
      reconnecting: _signalReconnecting,
      onDismiss: _cancel,
    ),
  );
}

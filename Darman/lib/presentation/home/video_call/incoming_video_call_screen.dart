import 'dart:async';

import 'package:darmaan/core/models/video_call_invite.dart';
import 'package:darmaan/core/helpers/push_notification_service.dart';
import 'package:darmaan/presentation/home/video_call/video_call_invite_repository.dart';
import 'package:darmaan/presentation/home/video_call/video_call_screen.dart';
import 'package:darmaan/design_v2/call.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:permission_handler/permission_handler.dart';

class IncomingVideoCallScreen extends StatefulWidget {
  const IncomingVideoCallScreen({
    super.key,
    required this.invite,
    this.initialNativeAction,
  });
  final VideoCallInvite invite;
  final NativeIncomingCallAction? initialNativeAction;
  @override
  State<IncomingVideoCallScreen> createState() =>
      _IncomingVideoCallScreenState();
}

class _IncomingVideoCallScreenState extends State<IncomingVideoCallScreen> {
  final _repository = VideoCallInviteRepository();
  StreamSubscription<VideoCallInvite>? _subscription;
  StreamSubscription<NativeIncomingCallEvent>? _nativeActionSubscription;
  Timer? _timeout;
  Timer? _watchRetryTimer;
  bool _busy = false;
  late bool _joiningFromNativeAccept;
  bool _signalReconnecting = false;
  CallParticipantProfile? _callerProfile;

  String get _callerName {
    final currentName = _callerProfile?.name?.trim();
    return currentName?.isNotEmpty == true
        ? currentName!
        : widget.invite.callerName;
  }

  @override
  void initState() {
    super.initState();
    _joiningFromNativeAccept =
        widget.initialNativeAction == NativeIncomingCallAction.accept;
    _loadCallerProfile();
    _subscribeToInvite();
    _nativeActionSubscription = PushNotificationService
        .instance
        .nativeIncomingCallActions
        .listen(_handleNativeCallAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final action =
          widget.initialNativeAction ??
          PushNotificationService.instance.takePendingNativeCallAction(
            widget.invite.id,
          );
      if (action != null) {
        unawaited(_applyNativeCallAction(action));
      }
    });
    final remaining = widget.invite.expiresAt.difference(
      DateTime.now().toUtc(),
    );
    _timeout = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      if (mounted && !_busy) {
        unawaited(
          PushNotificationService.instance.cancelIncomingCall(widget.invite.id),
        );
        Navigator.pop(context);
      }
    });
  }

  void _handleNativeCallAction(NativeIncomingCallEvent event) {
    if (event.inviteId != widget.invite.id) return;
    PushNotificationService.instance.takePendingNativeCallAction(
      event.inviteId,
    );
    unawaited(_applyNativeCallAction(event.action));
  }

  Future<void> _applyNativeCallAction(NativeIncomingCallAction action) async {
    if (!mounted || _busy) return;
    if (action == NativeIncomingCallAction.accept) {
      if (!_joiningFromNativeAccept) {
        setState(() => _joiningFromNativeAccept = true);
      }
      await _accept();
    } else {
      await _decline();
    }
  }

  void _subscribeToInvite() {
    if (!mounted || _busy) return;
    _watchRetryTimer?.cancel();
    _subscription?.cancel();
    _subscription = _repository
        .watchInvite(widget.invite.id)
        .listen(
          (invite) {
            if (!mounted || _busy) return;
            if (_signalReconnecting) {
              setState(() => _signalReconnecting = false);
            }
            if (invite.status != VideoCallInviteStatus.ringing) {
              unawaited(
                PushNotificationService.instance.cancelIncomingCall(invite.id),
              );
              Navigator.pop(context);
            }
          },
          onError: (_) {
            if (!mounted || _busy) return;
            setState(() => _signalReconnecting = true);
            _watchRetryTimer = Timer(
              const Duration(seconds: 2),
              _subscribeToInvite,
            );
          },
        );
  }

  Future<void> _loadCallerProfile() async {
    try {
      final profile = await _repository.getParticipantProfile(
        widget.invite.callerId,
      );
      if (mounted) setState(() => _callerProfile = profile);
    } catch (_) {
      // The invite name remains a safe fallback if profile loading fails.
    }
  }

  Future<void> _decline() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _repository.respond(widget.invite.id, false);
      await PushNotificationService.instance.cancelIncomingCall(
        widget.invite.id,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppErrorMessage.from(e))));
      }
    }
  }

  @override
  void dispose() {
    unawaited(
      PushNotificationService.instance.cancelIncomingCall(widget.invite.id),
    );
    _subscription?.cancel();
    _nativeActionSubscription?.cancel();
    _timeout?.cancel();
    _watchRetryTimer?.cancel();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_busy) return;
    setState(() => _busy = true);
    final permissions = await [
      Permission.camera,
      Permission.microphone,
    ].request();
    if (permissions.values.any((s) => !s.isGranted)) {
      if (mounted) {
        setState(() {
          _busy = false;
          _joiningFromNativeAccept = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera and microphone permissions are required.'),
          ),
        );
      }
      return;
    }
    try {
      await _repository.respond(widget.invite.id, true);
      await PushNotificationService.instance.cancelIncomingCall(
        widget.invite.id,
      );
      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VideoCallScreen(
            bookingId: widget.invite.bookingId,
            peerName: _callerName,
            isDoctor: widget.invite.calleeIsDoctor,
            peerAvatarUrl: _callerProfile?.photoUrl,
            peerSubtitle: _callerProfile?.subtitle.isNotEmpty == true
                ? _callerProfile!.subtitle
                : (widget.invite.callerIsDoctor ? 'Doctor' : 'Patient'),
            peerVerified: _callerProfile?.verified == true,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _joiningFromNativeAccept = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppErrorMessage.from(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !_busy) _decline();
    },
    child: V2CallInvitation(
      name: _callerName,
      avatarUrl: _callerProfile?.photoUrl,
      verified: _callerProfile?.verified == true,
      incoming: true,
      reconnecting: _signalReconnecting,
      joining: _joiningFromNativeAccept,
      onDismiss: _busy ? null : _decline,
      onAccept: _busy ? null : _accept,
    ),
  );
}

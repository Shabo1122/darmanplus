import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'dart:async';

import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/presentation/home/chat/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FollowUpEndCoordinator extends StatefulWidget {
  const FollowUpEndCoordinator({super.key, required this.child});

  final Widget child;

  @override
  State<FollowUpEndCoordinator> createState() => _FollowUpEndCoordinatorState();
}

class _FollowUpEndCoordinatorState extends State<FollowUpEndCoordinator> {
  final _repository = ChatRepository();
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  String? _showingBookingId;
  Map<String, dynamic>? _queuedBooking;

  @override
  void initState() {
    super.initState();
    _subscription = _repository.watchUnseenFollowUpEnds().listen((bookings) {
      if (bookings.isNotEmpty) _show(bookings.first);
    }, onError: (_, _) {});
  }

  Future<void> _show(Map<String, dynamic> booking) async {
    if (!mounted) return;
    if (_showingBookingId != null) {
      _queuedBooking = booking;
      return;
    }

    final bookingId = booking['id']?.toString() ?? '';
    if (bookingId.isEmpty) return;
    _showingBookingId = bookingId;

    try {
      final currentUserId = Supabase.instance.client.auth.currentUser?.id;
      final isDoctor = booking['doctor_id']?.toString() == currentUserId;
      final peerName = await _repository.getFollowUpPeerName(
        booking,
        languageCode: v2LanguageCode(context),
      );
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.50),
        builder: (dialogContext) => V2Localized(
          child: V2Surface(
            child: Builder(
              builder: (context) {
                final strings = V2Strings.of(context);
                return Dialog(
                  insetPadding: const EdgeInsets.symmetric(horizontal: 24),
                  backgroundColor: V2Colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        const CircleAvatar(
                          radius: 30,
                          backgroundColor: V2Colors.paleBlue,
                          child: AppIcon(
                            Icons.check_rounded,
                            color: V2Colors.brand,
                            size: 30,
                          ),
                        ),
                        Text(
                          strings['followUpComplete'],
                          textAlign: TextAlign.center,
                          style: v2Type(
                            20,
                            27,
                            tracking: -4,
                            percent: true,
                            weight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          strings['followUpEndedWith'].replaceFirst(
                            '{name}',
                            peerName,
                          ),
                          textAlign: TextAlign.center,
                          style: v2Type(14, 21, color: V2Colors.detail),
                        ),
                        Text(
                          strings[isDoctor
                              ? 'followUpPatientNotified'
                              : 'followUpDoctorClosed'],
                          textAlign: TextAlign.center,
                          style: v2Type(13, 19, color: V2Colors.detail),
                        ),
                        Text(
                          strings['followUpChatClosed'],
                          textAlign: TextAlign.center,
                          style: v2Type(13, 19, color: V2Colors.detail),
                        ),
                        V2PrimaryButton(
                          label: strings['done'],
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await _repository.acknowledgeConsultationFollowUpEnd(bookingId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppErrorMessage.from(error))));
      }
    } finally {
      _showingBookingId = null;
      final queued = _queuedBooking;
      _queuedBooking = null;
      if (queued != null && mounted) {
        unawaited(_show(queued));
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

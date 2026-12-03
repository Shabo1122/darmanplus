import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'dart:async';

import 'package:darmaan/presentation/home/chat/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/core/utils/app_error_message.dart';

class PatientSessionStartCoordinator extends StatefulWidget {
  const PatientSessionStartCoordinator({super.key, required this.child});

  final Widget child;

  @override
  State<PatientSessionStartCoordinator> createState() =>
      _PatientSessionStartCoordinatorState();
}

class _PatientSessionStartCoordinatorState
    extends State<PatientSessionStartCoordinator> {
  final ChatRepository _repository = ChatRepository();
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  String? _showingBookingId;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _retryTimer?.cancel();
    _subscription?.cancel();
    _subscription = _repository.watchPendingPatientSessionStarts().listen(
      (requests) {
        _retryAttempt = 0;
        if (requests.isNotEmpty) _show(requests.first);
      },
      onError: (_, _) => _scheduleRetry(),
      cancelOnError: true,
    );
  }

  void _scheduleRetry() {
    if (!mounted || _retryTimer?.isActive == true) return;
    _retryAttempt = (_retryAttempt + 1).clamp(1, 5);
    _retryTimer = Timer(Duration(seconds: 1 << _retryAttempt), _subscribe);
  }

  Future<void> _show(Map<String, dynamic> request) async {
    final bookingId = request['id']?.toString();
    if (!mounted || bookingId == null || _showingBookingId != null) return;
    _showingBookingId = bookingId;

    try {
      final doctorName = await _repository.getBookingDoctorName(
        request,
        languageCode: v2LanguageCode(context),
      );
      if (!mounted) return;

      final accepted = await showModalBottomSheet<bool>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: V2AuthSheet.scrim,
        builder: (_) => V2Localized(
          child: V2Surface(
            child: Builder(
              builder: (sheetContext) {
                final strings = V2Strings.of(sheetContext);
                return V2ConfirmationSheet(
                  title: strings['startConsultationQuestion'],
                  description: strings['startConsultationNotice'].replaceFirst(
                    '{name}',
                    doctorName,
                  ),
                  cancelLabel: strings['notNow'],
                  confirmLabel: strings['consult'],
                  onCancel: () => Navigator.pop(sheetContext, false),
                  onConfirm: () => Navigator.pop(sheetContext, true),
                  icon: const V2Artwork(
                    'video',
                    width: 23,
                    tint: V2Colors.brand,
                  ),
                );
              },
            ),
          ),
        ),
      );

      if (accepted == null || !mounted) return;
      await _repository.respondToSessionStart(
        bookingId: bookingId,
        accept: accepted,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppErrorMessage.from(error))));
      }
    } finally {
      _showingBookingId = null;
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

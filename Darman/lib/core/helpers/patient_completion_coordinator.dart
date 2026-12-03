import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/design_v2/rating.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'dart:async';

import 'package:darmaan/core/models/consultation_completion_model.dart';
import 'package:darmaan/presentation/home/chat/chat_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/core/utils/app_error_message.dart';

class PatientCompletionCoordinator extends StatefulWidget {
  const PatientCompletionCoordinator({super.key, required this.child});
  final Widget child;

  @override
  State<PatientCompletionCoordinator> createState() =>
      _PatientCompletionCoordinatorState();
}

class _PatientCompletionCoordinatorState
    extends State<PatientCompletionCoordinator> {
  final _repository = ChatRepository();
  StreamSubscription<List<String>>? _subscription;
  StreamSubscription<List<Map<String, dynamic>>>? _followUpSubscription;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  String? _showingBookingId;
  String? _queuedCompletionBookingId;
  Map<String, dynamic>? _queuedFollowUp;

  @override
  void initState() {
    super.initState();
    _subscribe();
    _subscribeToFollowUps();
  }

  void _subscribe() {
    _retryTimer?.cancel();
    _subscription?.cancel();
    _subscription = _repository.watchUnseenPatientCompletions().listen(
      (bookingIds) {
        _retryAttempt = 0;
        if (bookingIds.isNotEmpty) _show(bookingIds.first);
      },
      onError: (_, _) => _scheduleRetry(),
      cancelOnError: true,
    );
  }

  void _subscribeToFollowUps() {
    _followUpSubscription?.cancel();
    _followUpSubscription = _repository.watchUnseenPatientFollowUps().listen((
      bookings,
    ) {
      if (bookings.isNotEmpty) _showFollowUp(bookings.first);
    }, onError: (_, _) {});
  }

  void _scheduleRetry() {
    if (!mounted || _retryTimer?.isActive == true) return;
    _retryAttempt = (_retryAttempt + 1).clamp(1, 5);
    _retryTimer = Timer(Duration(seconds: 1 << _retryAttempt), _subscribe);
  }

  Future<void> _show(String bookingId) async {
    if (!mounted) return;
    if (_showingBookingId != null) {
      _queuedCompletionBookingId = bookingId;
      return;
    }
    _showingBookingId = bookingId;
    try {
      final receipt = await _repository.getConsultationCompletion(bookingId);
      if (!mounted || !receipt.shouldShow || receipt.isDoctor) return;
      final localizedName = usesPersian(context)
          ? await _repository.getPersianDoctorNameForReceipt(bookingId)
          : null;
      if (!mounted) return;
      final doctorName = localizedName ?? receipt.doctorName;
      await _showReceipt(receipt, doctorName);
      if (!mounted) return;
      if (!receipt.alreadyRated) await _showRating(receipt, doctorName);
      await _repository.acknowledgeConsultationCompletion(bookingId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      _showingBookingId = null;
      final queuedCompletion = _queuedCompletionBookingId;
      _queuedCompletionBookingId = null;
      if (queuedCompletion != null && mounted) {
        unawaited(_show(queuedCompletion));
        return;
      }
      final queued = _queuedFollowUp;
      _queuedFollowUp = null;
      if (queued != null && mounted) {
        unawaited(_showFollowUp(queued));
      }
    }
  }

  Future<void> _showFollowUp(Map<String, dynamic> booking) async {
    if (!mounted) return;
    if (_showingBookingId != null) {
      _queuedFollowUp = booking;
      return;
    }

    final bookingId = booking['id']?.toString() ?? '';
    final rawDate = booking['follow_up_date']?.toString() ?? '';
    final followUpDate = DateTime.tryParse(rawDate);
    if (bookingId.isEmpty || followUpDate == null) return;

    _showingBookingId = bookingId;
    try {
      final doctorName = await _repository.getBookingDoctorName(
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
              builder: (context) => _AppDialog(
                icon: Icons.event_repeat_rounded,
                iconBackgroundColor: const Color(0xFFEAF3FF),
                iconColor: const Color(0xFF1570EF),
                title: V2Strings.of(context)['patientFollowUpScheduled'],
                body: Column(
                  children: [
                    Text(
                      V2Strings.of(context)['patientFollowUpDate']
                          .replaceFirst('{name}', doctorName)
                          .replaceFirst(
                            '{date}',
                            MaterialLocalizations.of(
                              context,
                            ).formatFullDate(followUpDate.toLocal()),
                          ),
                      textAlign: TextAlign.center,
                      style: v2Type(13, 20, color: V2Colors.detail),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F7F9),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          const AppIcon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: Color(0xFF1570EF),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              V2Strings.of(context)['patientFollowUpFree'],
                              style: v2Type(12, 17, color: V2Colors.detail),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                primaryLabel: V2Strings.of(context)['done'],
                onPrimary: () => Navigator.pop(dialogContext),
              ),
            ),
          ),
        ),
      );
      await _repository.acknowledgeConsultationFollowUp(bookingId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      _showingBookingId = null;
      final queuedCompletion = _queuedCompletionBookingId;
      _queuedCompletionBookingId = null;
      if (queuedCompletion != null && mounted) {
        unawaited(_show(queuedCompletion));
        return;
      }
      final queuedFollowUp = _queuedFollowUp;
      _queuedFollowUp = null;
      if (queuedFollowUp != null && mounted) {
        unawaited(_showFollowUp(queuedFollowUp));
      }
    }
  }

  // ---------------------------------------------------------------------
  // Receipt dialog
  // ---------------------------------------------------------------------

  Future<void> _showReceipt(
    ConsultationCompletionModel receipt,
    String doctorName,
  ) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.50),
      builder: (dialogContext) => V2Localized(
        child: V2Surface(
          child: Builder(
            builder: (context) => _AppDialog(
              icon: Icons.check_rounded,
              iconBackgroundColor: const Color(0xFFEDFAF1),
              iconColor: const Color(0xFF18A957),
              title: V2Strings.of(context)['consultationComplete'],
              body: Column(
                children: [
                  Text(
                    V2Strings.of(context)['consultationEndedWith'].replaceFirst(
                      '{name}',
                      doctorName,
                    ),
                    textAlign: TextAlign.center,
                    style: v2Type(13, 20, color: V2Colors.detail),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: V2Colors.field,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            V2Strings.of(context)['consultationAmountPaid'],
                            style: v2Type(
                              13,
                              18,
                              weight: FontWeight.w500,
                              color: V2Colors.detail,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatPkr(context, receipt.grossFee),
                          textDirection: TextDirection.ltr,
                          style: v2Type(
                            15,
                            20,
                            weight: FontWeight.w500,
                            color: V2Colors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              primaryLabel: V2Strings.of(context)['continue'],
              onPrimary: () => Navigator.pop(dialogContext),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Rating dialog
  // ---------------------------------------------------------------------

  Future<void> _showRating(
    ConsultationCompletionModel receipt,
    String doctorName,
  ) => V2ConsultationRating.show(
    context,
    doctorName: doctorName,
    onSubmit: (rating, review) => _repository.submitConsultationRating(
      bookingId: receipt.bookingId,
      rating: rating,
      review: review,
    ),
  );

  String _message(Object error) => AppErrorMessage.from(error);

  @override
  void dispose() {
    _retryTimer?.cancel();
    _subscription?.cancel();
    _followUpSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shared dialog shell — matches the styling used elsewhere in the app
/// (icon badge, bold title, single primary action) instead of the default
/// [AlertDialog] chrome.
class _AppDialog extends StatelessWidget {
  const _AppDialog({
    required this.icon,
    required this.iconBackgroundColor,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final IconData icon;
  final Color iconBackgroundColor;
  final Color iconColor;
  final String title;
  final Widget body;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: iconBackgroundColor,
                child: AppIcon(icon, color: iconColor, size: 30),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: v2Type(
                  20,
                  27,
                  weight: FontWeight.w500,
                  tracking: -0.35,
                  color: V2Colors.ink,
                ),
              ),
              const SizedBox(height: 10),
              body,
              const SizedBox(height: 22),
              V2PrimaryButton(label: primaryLabel, onPressed: onPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/widgets/unread_message_badge.dart';
import 'package:flutter/material.dart';

import 'foundation.dart';
import 'localization.dart';
import 'money.dart';

class V2ConsultationHistoryCard extends StatelessWidget {
  const V2ConsultationHistoryCard({
    super.key,
    required this.booking,
    required this.person,
    required this.rating,
    required this.isDoctor,
    required this.expanded,
    required this.onToggle,
    required this.onOpenChat,
    this.onOpenProfile,
  });

  final BookingModel booking;
  final UserModel? person;
  final int? rating;
  final bool isDoctor;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onOpenChat;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final material = MaterialLocalizations.of(context);
    final completed = booking.status == BookingStatus.completed;
    final date =
        (booking.completedAt ?? booking.cancelledAt ?? booking.updatedAt)
            .toLocal();
    final dateLabel = material.formatShortDate(date);
    final followUp = completed ? booking.followUpDate : null;
    final reason = booking.cancellationReason?.trim() ?? '';
    final photo = person?.profileImage?.trim() ?? '';
    final name =
        person?.displayName(v2LanguageCode(context)) ??
        strings[isDoctor ? 'patientUnavailable' : 'unavailable'];
    final subtitleParts = isDoctor
        ? [person?.phone]
        : [person?.specialization, person?.title];
    final subtitle = subtitleParts
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' | ');
    final avatar = SizedBox.square(
      dimension: V2Metrics.touch,
      child: Center(
        child: V2Avatar(
          diameter: 44,
          image: photo.isEmpty ? null : CachedNetworkImageProvider(photo),
          background: V2Colors.surface,
          fallback: V2Artwork(
            isDoctor ? 'profile' : 'history_doctor',
            width: 21,
            tint: isDoctor ? V2Colors.detail : null,
          ),
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(13, 14, 12, 14),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              if (onOpenProfile != null)
                V2Tap(
                  label: strings['doctorProfile'],
                  onTap: onOpenProfile,
                  child: avatar,
                ),
              Expanded(
                child: V2Tap(
                  onTap: onToggle,
                  radius: 13,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 62),
                    child: Row(
                      spacing: 10,
                      children: [
                        if (onOpenProfile == null) avatar,
                        Expanded(
                          flex: 2,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: v2Type(
                                  16,
                                  22,
                                  weight: FontWeight.w500,
                                  tracking: -2.6,
                                  percent: true,
                                ),
                              ),
                              Text(
                                subtitle.isEmpty
                                    ? strings[isDoctor
                                          ? 'historyPatientConsultation'
                                          : 'historyConsultation']
                                    : subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: isDoctor && subtitle.isNotEmpty
                                    ? TextDirection.ltr
                                    : null,
                                style: v2Type(13, 18, color: V2Colors.detail),
                              ),
                            ],
                          ),
                        ),
                        Flexible(
                          flex: 2,
                          child: _HistoryStatus(completed: completed),
                        ),
                        RotatedBox(
                          quarterTurns: expanded ? 2 : 0,
                          child: const V2Artwork(
                            'country_expand',
                            width: 14,
                            tint: V2Colors.detail,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isDoctor || followUp != null || rating != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (isDoctor)
                  _HistoryPill(icon: 'profile_history', label: dateLabel),
                if (followUp != null)
                  _HistoryPill(
                    icon: 'pending_schedule',
                    label: strings['historyFollowUpOn'].replaceFirst(
                      '{date}',
                      material.formatShortDate(followUp),
                    ),
                  ),
                if (rating case final score?)
                  _HistoryPill(
                    icon: 'review_star',
                    label: material.formatDecimal(score),
                    tint: null,
                  ),
              ],
            ),
          ],
          if (expanded) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: V2Colors.surface,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                spacing: 10,
                children: [
                  _HistoryDetail(
                    label:
                        strings[completed
                            ? 'historyCompletedOn'
                            : 'historyCancelledOn'],
                    value:
                        '${material.formatShortDate(date)} · '
                        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                  ),
                  _HistoryDetail(
                    label: strings['walletConsultationFee'],
                    value: formatPkr(context, booking.consultationFee),
                  ),
                  if (!completed && reason.isNotEmpty)
                    _HistoryDetail(
                      label: strings['historyReason'],
                      value: reason,
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: UnreadMessageBadge(
                      bookingId: booking.id,
                      isDoctor: isDoctor,
                      child: V2Tap(
                        label: strings['historyViewChat'],
                        onTap: onOpenChat,
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: V2Metrics.touch,
                          ),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            13,
                            6,
                            13,
                            6,
                          ),
                          decoration: BoxDecoration(
                            color: V2Colors.field,
                            borderRadius: BorderRadius.circular(V2Metrics.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 7,
                            children: [
                              const V2Artwork(
                                'connected_chat',
                                width: 16,
                                tint: V2Colors.ink,
                              ),
                              Flexible(
                                child: Text(
                                  strings['historyViewChat'],
                                  style: v2Type(
                                    13,
                                    17,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryStatus extends StatelessWidget {
  const _HistoryStatus({required this.completed});

  final bool completed;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 29, minWidth: 94),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: completed
          ? const Color(0xff14a250).withValues(alpha: .09)
          : V2Colors.surface,
      borderRadius: BorderRadius.circular(14.5),
    ),
    child: Text(
      V2Strings.of(context)[completed ? 'completed' : 'cancelled'],
      textAlign: TextAlign.center,
      style: v2Type(
        12,
        16,
        weight: FontWeight.w500,
        color: completed ? const Color(0xff0d6833) : V2Colors.detail,
      ),
    ),
  );
}

class _HistoryPill extends StatelessWidget {
  const _HistoryPill({
    required this.icon,
    required this.label,
    this.tint = V2Colors.detail,
  });

  final String icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: V2Colors.surface,
      borderRadius: BorderRadius.circular(V2Metrics.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        V2Artwork(icon, width: 14, tint: tint),
        Flexible(
          child: Text(label, style: v2Type(12, 16, color: V2Colors.detail)),
        ),
      ],
    ),
  );
}

class _HistoryDetail extends StatelessWidget {
  const _HistoryDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      Expanded(
        child: Text(label, style: v2Type(12, 16, color: V2Colors.detail)),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: v2Type(13, 17, weight: FontWeight.w500),
        ),
      ),
    ],
  );
}

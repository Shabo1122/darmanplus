import 'package:cached_network_image/cached_network_image.dart';
import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_appointments_repository.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:darmaan/widgets/unread_message_badge.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:darmaan/design_v2/localization.dart';

class DoctorFollowUpsScreen extends StatefulWidget {
  const DoctorFollowUpsScreen({super.key, this.refreshToken = 0});

  final int refreshToken;

  @override
  State<DoctorFollowUpsScreen> createState() => _DoctorFollowUpsScreenState();
}

class _DoctorFollowUpsScreenState extends State<DoctorFollowUpsScreen> {
  final _repository = DoctorAppoinmentsRepository();
  bool _loading = true;
  bool _failed = false;
  List<BookingModel> _followUps = const [];
  Map<String, UserModel> _patients = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DoctorFollowUpsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final bookings = await _repository.getDoctorBookings();
      final followUps =
          bookings
              .where(
                (booking) =>
                    booking.hasScheduledFollowUp &&
                    booking.followUpEndedAt == null,
              )
              .toList()
            ..sort(_sortFollowUps);
      final patients = await _repository.getPatientsByIds(
        followUps.map((booking) => booking.patientId).toSet().toList(),
      );
      if (!mounted) return;
      setState(() {
        _followUps = followUps;
        _patients = patients;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  int _sortFollowUps(BookingModel a, BookingModel b) {
    final aRank = _rank(a);
    final bRank = _rank(b);
    if (aRank != bRank) return aRank.compareTo(bRank);
    return a.followUpDate!.compareTo(b.followUpDate!);
  }

  int _rank(BookingModel booking) {
    if (booking.isFollowUpOpen) return 0;
    return 1;
  }

  void _openChat(BuildContext context, BookingModel booking) {
    final patient = _patients[booking.patientId];
    if (patient == null) return;
    final strings = V2Strings.of(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          bookingId: booking.id,
          peerName: patient.name,
          peerAvatarUrl: patient.profileImage,
          peerSubtitle: strings['patientRole'],
        ),
      ),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _screen)),
  );

  Widget _screen(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            children: [
              Text(
                strings['followUps'],
                style: v2Type(
                  20,
                  26,
                  weight: FontWeight.w500,
                  tracking: -4,
                  percent: true,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings['doctorFollowUpsDetail'],
                style: v2Type(13, 17, color: V2Colors.secondaryInk),
              ),
              const SizedBox(height: 24),
              if (_loading)
                const AppListShimmer(itemCount: 3, horizontalPadding: 0)
              else if (_failed) ...[
                Text(
                  strings['followUpsError'],
                  textAlign: TextAlign.center,
                  style: v2Type(15, 21),
                ),
                const SizedBox(height: 16),
                V2PrimaryButton(label: strings['retry'], onPressed: _load),
              ] else ...[
                Text(
                  strings['upcomingCount'].replaceAll(
                    '{count}',
                    '${_followUps.length}',
                  ),
                  style: v2Type(14, 19, weight: FontWeight.w500),
                ),
                const SizedBox(height: 12),
                if (_followUps.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(
                      spacing: 8,
                      children: [
                        const V2Artwork('history_doctor', width: 32),
                        Text(
                          strings['noFollowUps'],
                          style: v2Type(16, 21, weight: FontWeight.w500),
                        ),
                        Text(
                          strings['doctorFollowUpsEmpty'],
                          textAlign: TextAlign.center,
                          style: v2Type(13, 18, color: V2Colors.secondaryInk),
                        ),
                      ],
                    ),
                  ),
                for (final booking in _followUps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _FollowUpCard(
                      booking: booking,
                      patient: _patients[booking.patientId],
                      onMessage: () => _openChat(context, booking),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({
    required this.booking,
    required this.patient,
    required this.onMessage,
  });
  final BookingModel booking;
  final UserModel? patient;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final image = patient?.profileImage?.trim();
    final suppliedName = patient?.name.trim() ?? '';
    final name = suppliedName.isEmpty ? strings['patientRole'] : suppliedName;
    final status =
        strings[booking.isFollowUpOpen ? 'followUpOpen' : 'upcoming'];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              V2Avatar(
                diameter: 44,
                background: V2Colors.paleBlue,
                image: image != null && image.isNotEmpty
                    ? CachedNetworkImageProvider(image)
                    : null,
                fallback: Text(
                  name.characters.first,
                  style: v2Type(
                    18,
                    23,
                    weight: FontWeight.w500,
                    color: V2Colors.brand,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  spacing: 4,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: v2Type(
                        16,
                        21,
                        weight: FontWeight.w500,
                        tracking: -3,
                        percent: true,
                      ),
                    ),
                    Text(
                      DateFormat(
                        'd MMMM yyyy',
                        locale,
                      ).format(booking.followUpDate!),
                      style: v2Type(13, 17, color: V2Colors.secondaryInk),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: booking.isFollowUpOpen
                    ? V2Colors.paleBlue
                    : V2Colors.surface,
                borderRadius: BorderRadius.circular(V2Metrics.pill),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  status,
                  style: v2Type(
                    13,
                    17,
                    weight: FontWeight.w500,
                    color: booking.isFollowUpOpen
                        ? V2Colors.brand
                        : V2Colors.strongInk,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: V2Colors.sheetSeparator),
          const SizedBox(height: 12),
          V2PrimaryButton(
            label: strings['openConversation'],
            leading: UnreadMessageBadge(
              bookingId: booking.id,
              isDoctor: true,
              child: const V2Artwork('portrait_chat', width: 21),
            ),
            onPressed: onMessage,
          ),
        ],
      ),
    );
  }
}

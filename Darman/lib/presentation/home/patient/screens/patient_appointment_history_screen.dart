import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:darmaan/widgets/unread_message_badge.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

enum _HistoryPeriod { allDates, day, week, month }

class PatientAppointmentHistoryScreen extends StatefulWidget {
  const PatientAppointmentHistoryScreen({
    super.key,
    this.refreshToken = 0,
    this.repository,
  });

  final int refreshToken;
  final PatientRepository? repository;

  @override
  State<PatientAppointmentHistoryScreen> createState() =>
      _PatientAppointmentHistoryScreenState();
}

class _PatientAppointmentHistoryScreenState
    extends State<PatientAppointmentHistoryScreen> {
  late final PatientRepository _repository =
      widget.repository ?? PatientRepository();
  bool _isLoading = true;
  String? _error;
  List<BookingModel> _bookings = [];
  Map<String, UserModel> _doctors = {};
  Map<String, int> _ratingsByBookingId = {};
  _HistoryPeriod _period = _HistoryPeriod.allDates;
  BookingStatus? _status;
  DateTime _selectedDate = DateTime.now();
  String? _expandedBookingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PatientAppointmentHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    if (mounted)
      setState(() {
        _isLoading = true;
        _error = null;
      });
    try {
      final bookings = await _repository.getPatientBookings();
      final doctors = await _repository.getDoctorsByIds(
        bookings.map((booking) => booking.doctorId).toSet().toList(),
      );
      final ratings = await _repository.getRatingsByBookingIds(
        bookings.map((booking) => booking.id).toList(),
      );
      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _doctors = doctors;
        _ratingsByBookingId = ratings;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = AppErrorMessage.from(error);
        _isLoading = false;
      });
    }
  }

  DateTime _historyDate(BookingModel booking) =>
      (booking.completedAt ?? booking.cancelledAt ?? booking.updatedAt)
          .toLocal();

  DateTimeRange? get _dateRange {
    final year = _selectedDate.year;
    final month = _selectedDate.month;
    final day = _selectedDate.day;
    switch (_period) {
      case _HistoryPeriod.allDates:
        return null;
      case _HistoryPeriod.day:
        return DateTimeRange(
          start: DateTime(year, month, day),
          end: DateTime(year, month, day + 1),
        );
      case _HistoryPeriod.week:
        final monday = day - _selectedDate.weekday + DateTime.monday;
        return DateTimeRange(
          start: DateTime(year, month, monday),
          end: DateTime(year, month, monday + 7),
        );
      case _HistoryPeriod.month:
        return DateTimeRange(
          start: DateTime(year, month),
          end: DateTime(year, month + 1),
        );
    }
  }

  bool _isClosed(BookingModel booking) =>
      booking.status == BookingStatus.completed ||
      booking.status == BookingStatus.cancelled;

  List<BookingModel> get _history {
    final range = _dateRange;
    final result = _bookings.where((booking) {
      if (!_isClosed(booking)) return false;
      if (_status != null && booking.status != _status) return false;
      if (range == null) return true;
      final date = _historyDate(booking);
      return !date.isBefore(range.start) && date.isBefore(range.end);
    }).toList();
    result.sort((a, b) => _historyDate(b).compareTo(_historyDate(a)));
    return result;
  }

  String _selectorLabel(V2Strings strings) {
    switch (_period) {
      case _HistoryPeriod.allDates:
        return strings['allDates'];
      case _HistoryPeriod.day:
        return DateFormat('dd MMM yyyy').format(_selectedDate);
      case _HistoryPeriod.week:
        final range = _dateRange!;
        final end = DateTime(
          range.end.year,
          range.end.month,
          range.end.day - 1,
        );
        return '${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM yyyy').format(end)}';
      case _HistoryPeriod.month:
        return DateFormat('MMMM yyyy').format(_selectedDate);
    }
  }

  Future<DateTime?> _pickDate(BuildContext context, _HistoryPeriod period) =>
      showDatePicker(
        context: context,
        builder: (context, child) {
          final theme = Theme.of(context);
          return Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                primary: AppColors.brand,
                onPrimary: Colors.white,
                onSurface: Colors.black,
              ),
            ),
            child: child!,
          );
        },
        initialDate: _period == period ? _selectedDate : DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        helpText: period == _HistoryPeriod.day
            ? 'SELECT DAY'
            : period == _HistoryPeriod.week
            ? 'SELECT ANY DAY IN THE WEEK'
            : 'SELECT ANY DAY IN THE MONTH',
      );

  void _openDoctor(BookingModel booking) {
    final doctor = _doctors[booking.doctorId];
    if (doctor == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorDetailsScreen(doctor: doctor)),
    );
  }

  void _openChat(BookingModel booking) {
    final doctor = _doctors[booking.doctorId];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          bookingId: booking.id,
          peerName: doctor?.name ?? 'Your doctor',
          peerAvatarUrl: doctor?.profileImage,
          peerSubtitle: doctor?.specialization ?? 'Doctor',
          peerVerified: doctor?.isDoctorVerified == true,
          onPeerTap: doctor == null ? null : () => _openDoctor(booking),
          openFromHistory: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildHistory)),
  );

  Widget _buildHistory(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: SafeArea(
        child: Column(
          children: [
            V2AccountBar(
              title: strings['consultationHistory'],
              backLabel: strings['back'],
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 23, 24, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: V2Colors.neutral,
                  borderRadius: BorderRadius.circular(23),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      for (final (status, label) in [
                        (null, strings['all']),
                        (BookingStatus.completed, strings['completed']),
                        (BookingStatus.cancelled, strings['cancelled']),
                      ])
                        Expanded(
                          child: V2Tap(
                            label: label,
                            selected: _status == status,
                            onTap: () => setState(() {
                              _status = status;
                              _expandedBookingId = null;
                            }),
                            radius: 20,
                            child: Container(
                              alignment: Alignment.center,
                              constraints: const BoxConstraints(minHeight: 40),
                              decoration: BoxDecoration(
                                color: _status == status
                                    ? V2Colors.surface
                                    : null,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: v2Type(
                                  14,
                                  20,
                                  weight: FontWeight.w500,
                                  tracking: -2.5999999046325684,
                                  percent: true,
                                  color: _status == status
                                      ? const Color(0xff0061c4)
                                      : V2Colors.ink.withValues(alpha: .69),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 24, top: 12),
                child: TextButton(
                  onPressed: () => _openDateRange(context),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(
                    _selectorLabel(strings),
                    style: v2Type(
                      14,
                      20,
                      weight: FontWeight.w500,
                      tracking: -2.5999999046325684,
                      percent: true,
                      color: V2Colors.ink.withValues(alpha: .69),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: _content(context)),
          ],
        ),
      ),
    );
  }

  Future<void> _openDateRange(BuildContext context) async {
    final strings = V2Strings.of(context);
    final period = await showModalBottomSheet<_HistoryPeriod>(
      context: context,
      useSafeArea: true,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: V2SheetSurface(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in _HistoryPeriod.values)
                    ListTile(
                      title: Text(strings[item.name]),
                      selected: item == _period,
                      onTap: () => Navigator.of(context).pop(item),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (period == null || !context.mounted) return;
    final picked = period == _HistoryPeriod.allDates
        ? _selectedDate
        : await _pickDate(context, period);
    if (picked == null || !context.mounted) return;
    setState(() {
      _selectedDate = picked;
      _period = period;
      _expandedBookingId = null;
    });
  }

  Widget _content(BuildContext context) {
    final strings = V2Strings.of(context);
    if (_isLoading) {
      return const AppListShimmer(
        itemCount: 5,
        showAvatar: false,
        horizontalPadding: 16,
      );
    }
    if (_error != null) {
      return _MessageState(
        icon: Icons.error_outline_rounded,
        title: strings['historyError'],
        message: _error!,
        actionLabel: strings['retry'],
        onAction: _load,
      );
    }
    final history = _history;
    if (history.isEmpty) {
      final hasHistory = _bookings.any(_isClosed);
      return _MessageState(
        icon: Icons.history_rounded,
        title: strings[hasHistory ? 'historyNoMatches' : 'historyEmpty'],
        message:
            strings[hasHistory
                ? 'historyNoMatchesDescription'
                : 'historyEmptyDescription'],
        onRefresh: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.brand,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        itemCount: history.length,
        itemBuilder: (context, index) {
          final booking = history[index];
          return _HistoryCard(
            booking: booking,
            doctor: _doctors[booking.doctorId],
            rating: _ratingsByBookingId[booking.id],
            expanded: _expandedBookingId == booking.id,
            onTap: () => setState(() {
              _expandedBookingId = _expandedBookingId == booking.id
                  ? null
                  : booking.id;
            }),
            onDoctorTap: () => _openDoctor(booking),
            onChatTap: () => _openChat(booking),
          );
        },
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.booking,
    required this.doctor,
    required this.rating,
    required this.expanded,
    required this.onTap,
    required this.onDoctorTap,
    required this.onChatTap,
  });

  final BookingModel booking;
  final UserModel? doctor;
  final int? rating;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback onDoctorTap;
  final VoidCallback onChatTap;

  DateTime get _date =>
      (booking.completedAt ?? booking.cancelledAt ?? booking.updatedAt)
          .toLocal();

  String get _doctorSubtitle {
    final specialization = doctor?.specialization?.trim() ?? '';
    final title = doctor?.title?.trim() ?? '';

    if (specialization.isNotEmpty && title.isNotEmpty) {
      return '$specialization | $title';
    }
    if (specialization.isNotEmpty) return specialization;
    if (title.isNotEmpty) return title;
    return 'Consultation';
  }

  @override
  Widget build(BuildContext context) {
    final completed = booking.status == BookingStatus.completed;
    final strings = V2Strings.of(context);
    final hasImage = doctor?.profileImage?.trim().isNotEmpty == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(17),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(13, 14, 12, 14),
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 62),
                  child: Row(
                    spacing: 12,
                    children: [
                      V2Tap(
                        label: strings['doctorProfile'],
                        onTap: doctor == null ? null : onDoctorTap,
                        child: SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: V2Avatar(
                              diameter: 44,
                              image: hasImage
                                  ? CachedNetworkImageProvider(
                                      doctor!.profileImage!,
                                    )
                                  : null,
                              background: V2Colors.surface,
                              fallback: const V2Artwork(
                                'history_doctor',
                                width: 21,
                              ),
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
                              doctor?.name ?? strings['unavailable'],
                              style: v2Type(
                                16,
                                22,
                                weight: FontWeight.w500,
                                tracking: -2.5999999046325684,
                                percent: true,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _doctorSubtitle,
                              style: v2Type(
                                13,
                                18,
                                tracking: -.6499999761581421,
                                percent: true,
                                color: V2Colors.ink.withValues(alpha: .69),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 29,
                            minWidth: 94,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: completed
                                ? const Color(0xff14a250).withValues(alpha: .09)
                                : V2Colors.surface,
                            borderRadius: BorderRadius.circular(14.5),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            strings[completed ? 'completed' : 'cancelled'],
                            textAlign: TextAlign.center,
                            style: v2Type(
                              12,
                              16,
                              weight: FontWeight.w500,
                              tracking: -2.5999999046325684,
                              percent: true,
                              color: completed
                                  ? const Color(0xff0d6833)
                                  : V2Colors.ink.withValues(alpha: .69),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if ((completed && booking.followUpDate != null) ||
                    rating != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 7,
                      children: [
                        if (completed && booking.followUpDate != null)
                          _HistoryMetaPill(
                            icon: Icons.event_repeat_rounded,
                            text:
                                'Follow-up on ${DateFormat('dd MMM yyyy').format(booking.followUpDate!)}',
                            color: const Color(0xFF175CD3),
                            background: const Color(0xFFEAF3FF),
                          ),
                        if (rating != null)
                          _HistoryMetaPill(
                            icon: Icons.star_rounded,
                            text: '$rating',
                            color: const Color(0xFF9A6700),
                            background: const Color(0xFFFFF4D6),
                          ),
                      ],
                    ),
                  ),
                ],
                if (expanded) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F8FA),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        _DetailRow(
                          label: completed ? 'Completed on' : 'Cancelled on',
                          value: DateFormat(
                            'dd MMM yyyy • hh:mm a',
                          ).format(_date),
                        ),
                        const SizedBox(height: 10),
                        _DetailRow(
                          label: 'Consultation fee',
                          value:
                              'Rs. ${NumberFormat('#,##0').format(booking.consultationFee)}',
                        ),
                        if (!completed &&
                            booking.cancellationReason?.trim().isNotEmpty ==
                                true) ...[
                          const SizedBox(height: 10),
                          _DetailRow(
                            label: 'Reason',
                            value: booking.cancellationReason!.trim(),
                          ),
                        ],
                        const SizedBox(height: 13),
                        Align(
                          alignment: Alignment.centerRight,
                          child: UnreadMessageBadge(
                            bookingId: booking.id,
                            isDoctor: false,
                            child: OutlinedButton.icon(
                              onPressed: onChatTap,
                              icon: const AppIcon(
                                Icons.chat_bubble_outline_rounded,
                                size: 17,
                              ),
                              label: Text(
                                'View chat',
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.brand,
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: AppColors.brand.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryMetaPill extends StatelessWidget {
  const _HistoryMetaPill({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          text,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    ),
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onRefresh,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.16),
        AppIcon(icon, size: 54, color: Colors.grey.shade300),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        if (onAction != null) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: onAction,
              child: Text(actionLabel ?? 'Retry'),
            ),
          ),
        ],
      ],
    );
    return onRefresh == null
        ? content
        : RefreshIndicator(onRefresh: onRefresh!, child: content);
  }
}

import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/calendar.dart';
import 'package:darmaan/design_v2/consultation_history.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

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
      showV2DatePicker(
        context: context,
        initialDate: _period == period ? _selectedDate : DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        purpose: switch (period) {
          _HistoryPeriod.allDates => V2CalendarPurpose.date,
          _HistoryPeriod.day => V2CalendarPurpose.date,
          _HistoryPeriod.week => V2CalendarPurpose.week,
          _HistoryPeriod.month => V2CalendarPurpose.month,
        },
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
          peerName:
              doctor?.displayName(v2LanguageCode(context)) ?? 'Your doctor',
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
          final doctor = _doctors[booking.doctorId];
          return V2ConsultationHistoryCard(
            key: ValueKey(booking.id),
            booking: booking,
            person: doctor,
            isDoctor: false,
            rating: _ratingsByBookingId[booking.id],
            expanded: _expandedBookingId == booking.id,
            onToggle: () => setState(() {
              _expandedBookingId = _expandedBookingId == booking.id
                  ? null
                  : booking.id;
            }),
            onOpenProfile: doctor == null ? null : () => _openDoctor(booking),
            onOpenChat: () => _openChat(booking),
          );
        },
      ),
    );
  }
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

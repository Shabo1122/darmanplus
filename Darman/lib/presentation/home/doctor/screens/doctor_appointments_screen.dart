import 'package:darmaan/design_v2/auth.dart';
import 'dart:async';

import 'package:darmaan/core/constants/images.dart';
import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_appointments_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:darmaan/widgets/unread_message_badge.dart';
import 'package:darmaan/widgets/app_icon.dart';

/// Lists every appointment request/booking made with the signed-in doctor,
/// split into "Upcoming" (pending/accepted/in progress) and "History"
/// (completed/cancelled). Pending requests show an Accept button.
class DoctorAppointmentsScreen extends StatefulWidget {
  const DoctorAppointmentsScreen({
    super.key,
    this.historyOnly = false,
    this.showBackButton = false,
    this.homeOnly = false,
    this.refreshToken = 0,
    this.isOnline = false,
    this.isUpdatingAvailability = false,
    this.onAvailabilityChanged,
  });

  final bool historyOnly;
  final bool showBackButton;
  final bool homeOnly;
  final int refreshToken;
  final bool isOnline;
  final bool isUpdatingAvailability;
  final ValueChanged<bool>? onAvailabilityChanged;

  @override
  State<DoctorAppointmentsScreen> createState() =>
      _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState extends State<DoctorAppointmentsScreen>
    with SingleTickerProviderStateMixin {
  final DoctorAppoinmentsRepository _doctorRepository =
      DoctorAppoinmentsRepository();
  late final TabController _tabController;

  bool _isLoading = true;
  String? _error;
  List<BookingModel> _bookings = [];
  Map<String, UserModel> _patientsById = {};
  Map<String, int> _ratingsByBookingId = {};
  final Set<String> _acceptingIds = {};
  final Set<String> _cancellingIds = {};
  Timer? _autoRefreshTimer;
  bool _silentRefreshing = false;
  int _historyPeriod = 0;
  DateTime _historyDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
    if (widget.homeOnly) {
      _autoRefreshTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshSilently(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant DoctorAppointmentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refreshSilently() async {
    if (_silentRefreshing || !mounted) return;
    _silentRefreshing = true;
    try {
      final bookings = await _doctorRepository.getDoctorBookings();
      final patientIds = bookings
          .map((item) => item.patientId)
          .toSet()
          .toList();
      final patients = await _doctorRepository.getPatientsByIds(patientIds);
      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _patientsById = patients;
      });
    } catch (_) {
      // Keep the last successful data on screen. Pull-to-refresh still exposes
      // persistent connectivity errors to the doctor.
    } finally {
      _silentRefreshing = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final bookings = await _doctorRepository.getDoctorBookings();
      final patientIds = bookings.map((b) => b.patientId).toSet().toList();
      final patients = await _doctorRepository.getPatientsByIds(patientIds);
      final ratings = await _doctorRepository.getRatingsByBookingIds(
        bookings.map((booking) => booking.id).toList(),
      );

      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _patientsById = patients;
        _ratingsByBookingId = ratings;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _readableError(e);
        _isLoading = false;
      });
    }
  }

  List<BookingModel> get _upcoming => _bookings
      .where(
        (b) =>
            b.status == BookingStatus.pending ||
            b.status == BookingStatus.accepted ||
            b.status == BookingStatus.inProgress ||
            b.hasUpcomingFollowUp,
      )
      .toList();

  List<BookingModel> get _homeAppointments => _bookings
      .where(
        (booking) =>
            booking.status == BookingStatus.pending ||
            booking.status == BookingStatus.accepted ||
            booking.status == BookingStatus.inProgress,
      )
      .toList();

  List<BookingModel> get _history => _bookings
      .where(
        (b) =>
            b.status == BookingStatus.completed ||
            b.status == BookingStatus.cancelled,
      )
      .toList();

  List<BookingModel> get _filteredHistory {
    final selected = DateTime(
      _historyDate.year,
      _historyDate.month,
      _historyDate.day,
    );
    final start = switch (_historyPeriod) {
      0 => selected,
      1 => selected.subtract(
        Duration(days: selected.weekday - DateTime.monday),
      ),
      _ => DateTime(selected.year, selected.month),
    };
    final end = switch (_historyPeriod) {
      0 => start.add(const Duration(days: 1)),
      1 => start.add(const Duration(days: 7)),
      _ => DateTime(selected.year, selected.month + 1),
    };
    final result = _history.where((booking) {
      final date =
          (booking.completedAt ?? booking.cancelledAt ?? booking.updatedAt)
              .toLocal();
      return !date.isBefore(start) && date.isBefore(end);
    }).toList();
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  String get _historyDateLabel {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String date(DateTime value, {bool year = true}) =>
        '${value.day.toString().padLeft(2, '0')} ${months[value.month - 1]}${year ? ' ${value.year}' : ''}';
    if (_historyPeriod == 0) return date(_historyDate);
    if (_historyPeriod == 1) {
      final selected = DateTime(
        _historyDate.year,
        _historyDate.month,
        _historyDate.day,
      );
      final start = selected.subtract(Duration(days: selected.weekday - 1));
      return '${date(start, year: false)} - ${date(start.add(const Duration(days: 6)))}';
    }
    return '${months[_historyDate.month - 1]} ${_historyDate.year}';
  }

  Future<void> _pickHistoryDate() async {
    final picked = await showDatePicker(
      context: context,
      builder: _blackDatePickerTheme,
      initialDate: _historyDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: _historyPeriod == 0
          ? 'SELECT DAY'
          : _historyPeriod == 1
          ? 'SELECT ANY DAY IN THE WEEK'
          : 'SELECT ANY DAY IN THE MONTH',
    );
    if (picked != null && mounted) setState(() => _historyDate = picked);
  }

  Widget _blackDatePickerTheme(BuildContext context, Widget? child) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: AppColors.brand,
          onPrimary: Colors.white,
          onSurface: Colors.black,
        ),
        datePickerTheme: const DatePickerThemeData(
          headerForegroundColor: Colors.black,
          weekdayStyle: TextStyle(color: Colors.black),
          dayStyle: TextStyle(color: Colors.black),
          yearStyle: TextStyle(color: Colors.black),
        ),
      ),
      child: child!,
    );
  }

  Future<void> _acceptBooking(
    BuildContext localized,
    BookingModel booking,
  ) async {
    final strings = V2Strings.of(localized);
    final patient = _patientsById[booking.patientId];

    setState(() => _acceptingIds.add(booking.id));

    try {
      await _doctorRepository.acceptBooking(booking.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              strings['acceptedAppointmentNotice'].replaceFirst(
                '{name}',
                patient?.name ?? strings['patientRole'],
              ),
            ),
          ),
        );

      await _load();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
            content: Text(strings['appointmentActionError']),
          ),
        );

      // The list may be stale (e.g. patient cancelled meanwhile) — refresh
      // so the tile reflects reality instead of still offering Accept.
      await _load();
    } finally {
      if (mounted) setState(() => _acceptingIds.remove(booking.id));
    }
  }

  Future<void> _cancelBooking(
    BuildContext localized,
    BookingModel booking,
  ) async {
    final strings = V2Strings.of(localized);
    final patient = _patientsById[booking.patientId];
    final descriptionKey = booking.status == BookingStatus.inProgress
        ? 'cancelActiveAppointmentNotice'
        : 'cancelAppointmentNotice';
    final confirmed = await showModalBottomSheet<bool>(
      context: localized,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (sheetContext) => V2Localized(
        child: V2Surface(
          child: V2ConfirmationSheet(
            title: strings['cancelAppointmentQuestion'],
            description: strings[descriptionKey].replaceFirst(
              '{name}',
              patient?.name ?? strings['patientRole'],
            ),
            cancelLabel: strings['keepAppointment'],
            confirmLabel: strings['cancelAppointmentConfirm'],
            onCancel: () => Navigator.pop(sheetContext, false),
            onConfirm: () => Navigator.pop(sheetContext, true),
            icon: const V2Artwork('pending_schedule', width: 26),
            destructive: true,
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancellingIds.add(booking.id));
    try {
      await _doctorRepository.cancelBooking(booking.id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.black87,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings['cancelledAppointmentNotice'].replaceFirst(
                      '{name}',
                      patient?.name ?? strings['patientRole'],
                    ),
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings['appointmentActionError']),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _cancellingIds.remove(booking.id));
    }
  }

  void _openChat(BuildContext localized, BookingModel booking) {
    final strings = V2Strings.of(localized);
    final patient = _patientsById[booking.patientId];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          bookingId: booking.id,
          peerName: patient?.name ?? strings['patientRole'],
          peerAvatarUrl: patient?.profileImage,
          peerSubtitle: strings['patientRole'],
          openFromHistory:
              booking.status == BookingStatus.completed ||
              booking.status == BookingStatus.cancelled,
        ),
      ),
    );
  }

  String _readableError(Object e) {
    return AppErrorMessage.from(e);
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _build)),
  );

  Widget _build(BuildContext context) {
    final strings = V2Strings.of(context);
    if (widget.homeOnly) return _buildHome(context);
    if (widget.historyOnly) return _buildHistoryScreen(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: Column(
        children: [
          _Header(),
          _TabBarSection(controller: _tabController),
          Expanded(
            child: _isLoading
                ? const AppListShimmer(itemCount: 5, horizontalPadding: 16)
                : _error != null
                ? _ErrorState(
                    message: strings['appointmentLoadError'],
                    onRetry: _load,
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _AppointmentList(
                        bookings: _upcoming,
                        patientsById: _patientsById,
                        acceptingIds: _acceptingIds,
                        cancellingIds: _cancellingIds,
                        emptyIcon: Icons.event_available_outlined,
                        emptyMessage: strings['noAppointmentRequests'],
                        onRefresh: _load,
                        onAcceptBooking: (booking) =>
                            _acceptBooking(context, booking),
                        onCancelBooking: (booking) =>
                            _cancelBooking(context, booking),
                        onOpenChat: (booking) => _openChat(context, booking),
                      ),
                      _AppointmentList(
                        bookings: _history,
                        patientsById: _patientsById,
                        ratingsByBookingId: _ratingsByBookingId,
                        acceptingIds: _acceptingIds,
                        cancellingIds: _cancellingIds,
                        emptyIcon: Icons.history_rounded,
                        emptyMessage: strings['noAppointmentHistory'],
                        onRefresh: _load,
                        onAcceptBooking: (booking) =>
                            _acceptBooking(context, booking),
                        onCancelBooking: (booking) =>
                            _cancelBooking(context, booking),
                        onOpenChat: (booking) => _openChat(context, booking),
                        historyStyle: true,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Flexible(
                  child: Image.asset(
                    logoHome,
                    width: 125,
                    height: 34,
                    fit: BoxFit.contain,
                    alignment: AlignmentDirectional.centerStart,
                  ),
                ),
                const SizedBox(width: 12),
                const Spacer(),
                Flexible(
                  child: _OnlineStatusButton(
                    isOnline: widget.isOnline,
                    isUpdating: widget.isUpdatingAvailability,
                    onTap: widget.onAvailabilityChanged == null
                        ? null
                        : () => widget.onAvailabilityChanged!(!widget.isOnline),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AppListShimmer(itemCount: 5, horizontalPadding: 16)
                : _error != null
                ? _ErrorState(
                    message: strings['appointmentLoadError'],
                    onRetry: _load,
                  )
                : _AppointmentList(
                    bookings: _homeAppointments,
                    patientsById: _patientsById,
                    acceptingIds: _acceptingIds,
                    cancellingIds: _cancellingIds,
                    emptyIcon: Icons.event_available_outlined,
                    emptyMessage: strings['noActiveAppointments'],
                    onRefresh: _load,
                    onAcceptBooking: (booking) =>
                        _acceptBooking(context, booking),
                    onCancelBooking: (booking) =>
                        _cancelBooking(context, booking),
                    onOpenChat: (booking) => _openChat(context, booking),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryScreen(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: strings['consultationHistory'],
              showBackButton: widget.showBackButton,
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              child: Column(
                children: [
                  Row(
                    children: List.generate(3, (index) {
                      final selected = _historyPeriod == index;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Material(
                            color: selected
                                ? AppColors.brand
                                : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: () => setState(() {
                                _historyPeriod = index;
                                _historyDate = DateTime.now();
                              }),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                child: Text(
                                  strings[const [
                                    'historyDay',
                                    'historyWeek',
                                    'historyMonth',
                                  ][index]],
                                  textAlign: TextAlign.center,
                                  style: v2Type(
                                    13,
                                    17,
                                    weight: FontWeight.w500,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: _pickHistoryDate,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_month_outlined,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                _historyDateLabel,
                                style: v2Type(
                                  13,
                                  17,
                                  weight: FontWeight.w500,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.expand_more_rounded,
                              color: Colors.black,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const AppListShimmer(itemCount: 5, horizontalPadding: 16)
                  : _error != null
                  ? _ErrorState(
                      message: strings['appointmentLoadError'],
                      onRetry: _load,
                    )
                  : _AppointmentList(
                      bookings: _filteredHistory,
                      patientsById: _patientsById,
                      ratingsByBookingId: _ratingsByBookingId,
                      acceptingIds: _acceptingIds,
                      cancellingIds: _cancellingIds,
                      emptyIcon: Icons.history_rounded,
                      emptyMessage: strings['noHistoryPeriod'],
                      onRefresh: _load,
                      onAcceptBooking: (booking) =>
                          _acceptBooking(context, booking),
                      onCancelBooking: (booking) =>
                          _cancelBooking(context, booking),
                      onOpenChat: (booking) => _openChat(context, booking),
                      historyStyle: true,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineStatusButton extends StatelessWidget {
  const _OnlineStatusButton({
    required this.isOnline,
    required this.isUpdating,
    required this.onTap,
  });

  final bool isOnline;
  final bool isUpdating;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final label = strings[isOnline ? 'onlineStatus' : 'offlineStatus'];
    final foreground = isOnline ? V2Colors.brand : V2Colors.detail;
    return V2Tap(
      label: label,
      selected: isOnline,
      onTap: isUpdating ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(minHeight: V2Metrics.touch),
        decoration: BoxDecoration(
          color: isOnline ? V2Colors.paleBlue : V2Colors.neutral,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (isUpdating)
              SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: foreground,
                ),
              )
            else
              Icon(
                Icons.circle,
                size: 9,
                color: isOnline ? V2Colors.available : V2Colors.muted,
              ),
            Flexible(
              child: Text(label, style: v2Type(14, 19, color: foreground)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header + tab bar
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({this.title, this.showBackButton = false});
  final String? title;
  final bool showBackButton;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (showBackButton) ...[
            IconButton(
              onPressed: () => Navigator.pop(context),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 38, height: 38),
              icon: const V2Artwork(
                'header_back',
                width: 22,
                directional: true,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title ?? V2Strings.of(context)['appointments'],
              style: v2Type(
                20,
                26,
                weight: FontWeight.w500,
                tracking: -4,
                percent: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBarSection extends StatelessWidget {
  final TabController controller;

  const _TabBarSection({required this.controller});

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: TabBar(
        controller: controller,
        isScrollable: false,
        labelColor: V2Colors.brand,
        unselectedLabelColor: V2Colors.detail,
        indicatorColor: V2Colors.brand,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: v2Type(14, 19, weight: FontWeight.w500),
        unselectedLabelStyle: v2Type(14, 19, weight: FontWeight.w500),
        tabs: [
          Tab(
            child: Text(
              strings['appointmentUpcoming'],
              textAlign: TextAlign.center,
            ),
          ),
          Tab(
            child: Text(
              strings['consultationHistory'],
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// List + states
// ---------------------------------------------------------------------------

class _AppointmentList extends StatelessWidget {
  final List<BookingModel> bookings;
  final Map<String, UserModel> patientsById;
  final Map<String, int> ratingsByBookingId;
  final Set<String> acceptingIds;
  final Set<String> cancellingIds;
  final IconData emptyIcon;
  final String emptyMessage;
  final Future<void> Function() onRefresh;
  final ValueChanged<BookingModel> onAcceptBooking;
  final ValueChanged<BookingModel> onCancelBooking;
  final ValueChanged<BookingModel> onOpenChat;
  final bool historyStyle;

  const _AppointmentList({
    required this.bookings,
    required this.patientsById,
    this.ratingsByBookingId = const {},
    required this.acceptingIds,
    required this.cancellingIds,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.onRefresh,
    required this.onAcceptBooking,
    required this.onCancelBooking,
    required this.onOpenChat,
    this.historyStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.14),
            _EmptyState(icon: emptyIcon, message: emptyMessage),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: historyStyle
            ? const EdgeInsets.all(16)
            : const EdgeInsets.fromLTRB(16, 10, 16, 24),
        itemCount: bookings.length,
        itemBuilder: (context, index) {
          final booking = bookings[index];
          if (historyStyle) {
            return _DoctorHistoryCard(
              booking: booking,
              patient: patientsById[booking.patientId],
              rating: ratingsByBookingId[booking.id],
              onOpenChat: () => onOpenChat(booking),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _AppointmentTile(
              booking: booking,
              patient: patientsById[booking.patientId],
              isAccepting: acceptingIds.contains(booking.id),
              isCancelling: cancellingIds.contains(booking.id),
              onAccept: () => onAcceptBooking(booking),
              onCancel: () => onCancelBooking(booking),
              onOpenChat: () => onOpenChat(booking),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: v2Type(
              13.5,
              18,
              weight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: v2Type(
                13.5,
                18,
                weight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Try again',
                style: v2Type(14, 19, weight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Appointment tile
// ---------------------------------------------------------------------------

class _DoctorHistoryCard extends StatefulWidget {
  const _DoctorHistoryCard({
    required this.booking,
    required this.patient,
    required this.rating,
    required this.onOpenChat,
  });
  final BookingModel booking;
  final UserModel? patient;
  final int? rating;
  final VoidCallback onOpenChat;

  @override
  State<_DoctorHistoryCard> createState() => _DoctorHistoryCardState();
}

class _DoctorHistoryCardState extends State<_DoctorHistoryCard> {
  bool _expanded = false;

  BookingModel get booking => widget.booking;
  UserModel? get patient => widget.patient;
  DateTime get date =>
      (booking.completedAt ?? booking.cancelledAt ?? booking.updatedAt)
          .toLocal();

  String _formatDate(DateTime value, {bool time = false}) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final base =
        '${value.day.toString().padLeft(2, '0')} '
        '${months[value.month - 1]} ${value.year}';
    if (!time) return base;
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return '$base • $hour:$minute ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final completed = booking.status == BookingStatus.completed;
    final statusColor = completed
        ? const Color(0xFF16834A)
        : const Color(0xFFB42318);
    final hasImage = patient?.profileImage?.trim().isNotEmpty == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: const Color(0xFFF1F3F5),
                      backgroundImage: hasImage
                          ? CachedNetworkImageProvider(patient!.profileImage!)
                          : null,
                      child: hasImage
                          ? null
                          : Icon(
                              Icons.person_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patient?.name ?? 'Patient unavailable',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: v2Type(
                              15.5,
                              20,
                              weight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            patient?.phone?.trim().isNotEmpty == true
                                ? patient!.phone!
                                : 'Patient consultation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: v2Type(
                              12,
                              16,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        completed ? 'Completed' : 'Cancelled',
                        style: v2Type(
                          11.5,
                          15,
                          weight: FontWeight.w500,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _formatDate(date),
                      style: v2Type(12, 16, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 21,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
                if ((completed && booking.followUpDate != null) ||
                    widget.rating != null) ...[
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
                                'Follow-up on ${_formatDate(booking.followUpDate!)}',
                            color: const Color(0xFF175CD3),
                            background: const Color(0xFFEAF3FF),
                          ),
                        if (widget.rating != null)
                          _HistoryMetaPill(
                            icon: Icons.star_rounded,
                            text: '${widget.rating}',
                            color: const Color(0xFF9A6700),
                            background: const Color(0xFFFFF4D6),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_expanded) ...[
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
                        _HistoryDetailRow(
                          label: completed ? 'Completed on' : 'Cancelled on',
                          value: _formatDate(date, time: true),
                        ),
                        const SizedBox(height: 10),
                        _HistoryDetailRow(
                          label: 'Consultation fee',
                          value:
                              'Rs. ${booking.consultationFee.toStringAsFixed(0)}',
                        ),
                        if (!completed &&
                            booking.cancellationReason?.trim().isNotEmpty ==
                                true) ...[
                          const SizedBox(height: 10),
                          _HistoryDetailRow(
                            label: 'Reason',
                            value: booking.cancellationReason!.trim(),
                          ),
                        ],
                        const SizedBox(height: 13),
                        Align(
                          alignment: Alignment.centerRight,
                          child: UnreadMessageBadge(
                            bookingId: booking.id,
                            isDoctor: true,
                            child: OutlinedButton.icon(
                              onPressed: widget.onOpenChat,
                              icon: const AppIcon(
                                Icons.chat_bubble_outline_rounded,
                                size: 17,
                              ),
                              label: Text(
                                'View chat',
                                style: v2Type(
                                  12.5,
                                  16,
                                  weight: FontWeight.w500,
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

class _HistoryDetailRow extends StatelessWidget {
  const _HistoryDetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: v2Type(12, 16, color: AppColors.textSecondary),
        ),
      ),
      const SizedBox(width: 16),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: v2Type(
            12.5,
            16,
            weight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ],
  );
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
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          text,
          style: v2Type(11, 15, weight: FontWeight.w500, color: color),
        ),
      ],
    ),
  );
}

class _AppointmentTile extends StatelessWidget {
  final BookingModel booking;
  final UserModel? patient;
  final bool isAccepting;
  final bool isCancelling;
  final VoidCallback onAccept;
  final VoidCallback onCancel;
  final VoidCallback onOpenChat;

  const _AppointmentTile({
    required this.booking,
    required this.patient,
    required this.isAccepting,
    required this.isCancelling,
    required this.onAccept,
    required this.onCancel,
    required this.onOpenChat,
  });

  bool get _hasImage =>
      patient?.profileImage != null && patient!.profileImage!.trim().isNotEmpty;

  bool get _canAccept => booking.status == BookingStatus.pending;

  bool get _canCancel =>
      booking.status == BookingStatus.pending ||
      booking.status == BookingStatus.accepted ||
      booking.status == BookingStatus.inProgress;

  bool get _canChat =>
      booking.status == BookingStatus.accepted ||
      booking.status == BookingStatus.inProgress ||
      booking.isFollowUpOpen;

  ({String label, Color color, Color bg}) _pill(V2Strings strings) {
    if (booking.hasScheduledFollowUp) {
      return (
        label: strings['followUp'],
        color: const Color(0xFF175CD3),
        bg: const Color(0xFFEAF3FF),
      );
    }
    switch (booking.status) {
      case BookingStatus.pending:
        return (
          label: strings['appointmentNew'],
          color: const Color(0xFFB54708),
          bg: const Color(0xFFFEF0E1),
        );
      case BookingStatus.accepted:
        return (
          label: strings['inConsultation'],
          color: const Color(0xFF16834A),
          bg: const Color(0xFFE7F6EC),
        );
      case BookingStatus.inProgress:
        return (
          label: strings['inProgress'],
          color: const Color(0xFF16834A),
          bg: const Color(0xFFE7F6EC),
        );
      case BookingStatus.completed:
      case BookingStatus.cancelled:
        return (
          label: booking.status == BookingStatus.completed
              ? strings['completed']
              : strings['cancelled'],
          color: AppColors.textSecondary,
          bg: const Color(0xFFF1F3F5),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final pill = _pill(strings);
    final date = booking.hasScheduledFollowUp
        ? booking.followUpDate!
        : booking.createdAt;
    final local = date.toLocal();
    final material = MaterialLocalizations.of(context);
    final time = TimeOfDay.fromDateTime(local);
    final timeLabel =
        '${material.formatShortDate(local)} · ${material.formatTimeOfDay(time)}';

    final showSecondary = _canCancel;
    final secondaryLabel = booking.status == BookingStatus.pending
        ? strings['declineRequest']
        : strings['cancel'];

    final showPrimary = _canAccept || _canChat;
    final primaryLabel = _canAccept
        ? strings['acceptRequest']
        : strings['message'];
    final primaryIcon = _canAccept
        ? Icons.check_rounded
        : Icons.chat_bubble_outline_rounded;
    final primaryBusy = _canAccept ? isAccepting : false;
    final primaryOnTap = _canAccept ? onAccept : onOpenChat;

    return Container(
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              V2Avatar(
                diameter: 44,
                background: V2Colors.surface,
                image: _hasImage
                    ? CachedNetworkImageProvider(patient!.profileImage!)
                    : null,
                fallback: const V2Artwork(
                  'profile',
                  width: 21,
                  tint: V2Colors.detail,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            patient?.name ?? strings['patientUnavailable'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: v2Type(
                              15.5,
                              20,
                              weight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: pill.bg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            pill.label,
                            style: v2Type(
                              10,
                              13,
                              weight: FontWeight.w500,
                              color: pill.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),

                    Row(
                      children: [
                        AppIcon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            timeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: v2Type(
                              11.5,
                              15,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showSecondary || showPrimary) ...[
            const SizedBox(height: 11),
            const Divider(height: 1, color: Color(0xFFE9EBEE)),
            const SizedBox(height: 10),
            Row(
              children: [
                if (showSecondary)
                  Expanded(
                    child: _PillActionButton(
                      label: secondaryLabel,
                      filled: false,
                      busy: isCancelling,
                      onTap: isCancelling ? null : onCancel,
                    ),
                  ),
                if (showSecondary && showPrimary) const SizedBox(width: 9),
                if (showPrimary)
                  Expanded(
                    child: _PillActionButton(
                      label: primaryLabel,
                      icon: primaryIcon,
                      filled: true,
                      busy: primaryBusy,
                      onTap: primaryBusy ? null : primaryOnTap,
                      iconWidget: _canAccept
                          ? null
                          : UnreadMessageBadge(
                              bookingId: booking.id,
                              isDoctor: true,
                              child: AppIcon(
                                primaryIcon,
                                size: 14,
                                color: AppColors.brand,
                              ),
                            ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PillActionButton extends StatelessWidget {
  const _PillActionButton({
    required this.label,
    required this.filled,
    required this.onTap,
    this.icon,
    this.iconWidget,
    this.busy = false,
  });

  final String label;
  final bool filled;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? iconWidget;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: V2Metrics.touch),
      child: TextButton(
        onPressed: busy ? null : onTap,
        style: TextButton.styleFrom(
          textStyle: v2Type(14, 19, weight: FontWeight.w500),
          backgroundColor: filled ? V2Colors.brand : V2Colors.surface,
          foregroundColor: filled ? Colors.white : V2Colors.ink,
          disabledBackgroundColor: filled
              ? AppColors.brand.withValues(alpha: .6)
              : Colors.transparent,
          disabledForegroundColor: filled
              ? Colors.white
              : const Color(0xFF9CA3AF),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
            side: filled
                ? BorderSide.none
                : const BorderSide(color: Color(0xFFE9EBEE), width: 1),
          ),
        ),
        child: busy
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: filled ? Colors.white : const Color(0xFF9CA3AF),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (filled) ...[
                    Container(
                      width: 19,
                      height: 19,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      // Explicit color overrides the white foregroundColor
                      // this button would otherwise pass down via IconTheme.
                      child:
                          iconWidget ??
                          (icon != null
                              ? AppIcon(icon, size: 13, color: AppColors.brand)
                              : const SizedBox.shrink()),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
  }
}

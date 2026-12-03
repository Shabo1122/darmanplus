import 'package:darmaan/design_v2/auth.dart';
import 'dart:async';

import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/chat.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/manual_transfer_payment_screen.dart';
import 'package:darmaan/widgets/guest_access.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';

class PatientConsultationRequestScreen extends StatefulWidget {
  const PatientConsultationRequestScreen({
    super.key,
    required this.doctor,
    this.startNewConsultation = false,
    this.initialBooking,
  });

  final UserModel doctor;
  final bool startNewConsultation;
  final BookingModel? initialBooking;

  @override
  State<PatientConsultationRequestScreen> createState() =>
      _PatientConsultationRequestScreenState();
}

class _PatientConsultationRequestScreenState
    extends State<PatientConsultationRequestScreen>
    with WidgetsBindingObserver {
  static const _patientCancellationDelay = Duration(minutes: 30);

  final PatientRepository _repository = PatientRepository();
  StreamSubscription<BookingModel>? _bookingSubscription;
  Timer? _countdownTimer;
  DateTime? _serverTimeAtSync;
  final Stopwatch _timeSinceServerSync = Stopwatch();
  int _serverClockSyncGeneration = 0;

  BookingModel? _booking;
  String? _enteredChatFor;
  UserModel? _patient;
  bool _loading = true;
  bool _requesting = false;
  bool _cancelling = false;
  String? _error;

  UserModel get doctor => widget.doctor;
  bool get _isGuest => Supabase.instance.client.auth.currentUser == null;
  bool get _isPending => _booking?.status == BookingStatus.pending;
  bool get _chatUnlocked =>
      _booking?.status == BookingStatus.accepted ||
      _booking?.status == BookingStatus.inProgress ||
      _booking?.isFollowUpOpen == true ||
      (_booking?.status == BookingStatus.completed &&
          _enteredChatFor == _booking?.id);

  void _setBooking(BookingModel? booking) {
    _booking = booking;
    if (_chatUnlocked) _enteredChatFor = booking?.id;
  }

  String get _subtitle {
    final values = [doctor.specialization, doctor.title]
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    return values.isEmpty ? 'Doctor' : values.join(' | ');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isPending) return;

    if (state == AppLifecycleState.resumed) {
      if (_serverTimeAtSync != null && mounted) setState(() {});
      _startCountdown();
      unawaited(_syncServerClock());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _serverClockSyncGeneration++;
      _countdownTimer?.cancel();
    }
  }

  DateTime? get _estimatedServerNow {
    return _serverTimeAtSync?.add(_timeSinceServerSync.elapsed);
  }

  Duration? get _cancellationRemaining {
    final booking = _booking;
    final serverNow = _estimatedServerNow;
    if (booking == null || !_isPending || serverNow == null) return null;
    final remaining = booking.createdAt
        .add(_patientCancellationDelay)
        .difference(serverNow);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get _canCancelPendingRequest =>
      _isPending && _cancellationRemaining == Duration.zero;

  Future<void> _syncServerClock() async {
    final syncGeneration = ++_serverClockSyncGeneration;
    final roundTrip = Stopwatch()..start();
    try {
      final serverNow = await _repository.getConsultationServerTime();
      roundTrip.stop();
      if (!mounted ||
          !_isPending ||
          syncGeneration != _serverClockSyncGeneration) {
        return;
      }
      final midpointOffset = Duration(
        microseconds: roundTrip.elapsedMicroseconds ~/ 2,
      );
      _serverTimeAtSync = serverNow.add(midpointOffset);
      _timeSinceServerSync
        ..reset()
        ..start();
      _startCountdown();
      setState(() {});
    } catch (error) {
      if (mounted &&
          _isPending &&
          syncGeneration == _serverClockSyncGeneration) {
        _show(_message(error));
      }
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    if (!_isPending) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_isPending) {
        timer.cancel();
        return;
      }
      setState(() {});
      if (timer.tick % 60 == 0) unawaited(_syncServerClock());
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final initialBooking = widget.initialBooking;
      final booking =
          (initialBooking?.doctorId == doctor.uid ? initialBooking : null) ??
          (widget.startNewConsultation
              ? null
              : await _repository.getActiveBooking(doctorId: doctor.uid));
      UserModel? patient;
      if (!_isGuest) patient = await _repository.getPatientProfile();
      if (!mounted) return;
      setState(() {
        _setBooking(booking);
        _patient = patient;
      });
      if (booking != null) {
        _watch(booking.id);
        if (booking.status == BookingStatus.pending) await _syncServerClock();
      }
      if (mounted) setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(error);
      });
    }
  }

  void _watch(String bookingId) {
    _bookingSubscription?.cancel();
    _bookingSubscription = _repository
        .watchBooking(bookingId)
        .listen(
          (booking) {
            if (!mounted) return;
            final wasPending = _isPending;
            setState(() => _setBooking(booking));
            if (booking.status != BookingStatus.pending) {
              _serverClockSyncGeneration++;
              _countdownTimer?.cancel();
              _timeSinceServerSync.stop();
            } else if (!wasPending) {
              unawaited(_syncServerClock());
            }
          },
          onError: (Object error) {
            if (mounted) _show(_message(error));
          },
        );
  }

  Future<void> _requestConsultation() async {
    if (_requesting) return;
    if (_isGuest) {
      final signIn = await showModalBottomSheet<bool>(
        context: context,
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
                  title: strings['consultLoginTitle'],
                  description: strings['consultLoginDescription'].replaceFirst(
                    '{name}',
                    doctor.displayName(v2LanguageCode(context)),
                  ),
                  cancelLabel: strings['notNow'],
                  confirmLabel: strings['signIn'],
                  onCancel: () => Navigator.pop(sheetContext, false),
                  onConfirm: () => Navigator.pop(sheetContext, true),
                  icon: const V2Artwork(
                    'guest_profile',
                    width: 23,
                    tint: V2Colors.brand,
                  ),
                );
              },
            ),
          ),
        ),
      );
      if (signIn == true && mounted) openLogin(context, useV2: true);
      return;
    }

    final displayedFee = doctor.consultationFee ?? 0;
    final displayedBalance = _patient?.walletBalance;
    if (displayedBalance != null && displayedBalance < displayedFee) {
      await _showLowBalanceDialog(
        requiredAmount: displayedFee,
        availableBalance: displayedBalance,
        shortfall: displayedFee - displayedBalance,
      );
      return;
    }

    setState(() => _requesting = true);
    try {
      final booking = await _repository.createBooking(doctorId: doctor.uid);
      if (!mounted) return;
      setState(() => _setBooking(booking));
      _watch(booking.id);
      await _syncServerClock();
      unawaited(_refreshPatientProfile());
    } catch (error) {
      if (!mounted) return;
      if (error is InsufficientWalletBalanceException) {
        setState(() => _requesting = false);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
        await _showLowBalanceDialog(
          requiredAmount: error.requiredAmount,
          availableBalance: error.availableBalance,
          shortfall: error.shortfall,
        );
      } else {
        _show(_message(error));
      }
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _refreshPatientProfile() async {
    if (_isGuest) return;
    try {
      final patient = await _repository.getPatientProfile();
      if (mounted) setState(() => _patient = patient);
    } catch (_) {
      // The booking stream remains authoritative if wallet refresh is delayed.
    }
  }

  Future<void> _openAddMoney() async {
    if (_isGuest) {
      final signIn = await V2ConfirmationSheet.show(
        context,
        titleKey: 'walletLoginToAdd',
        descriptionKey: 'walletLoginToAddDescription',
        confirmKey: 'signIn',
        cancelKey: 'notNow',
        icon: const V2Artwork(
          'consult_wallet',
          width: 23,
          tint: V2Colors.ink,
        ),
      );
      if (signIn == true && mounted) openLogin(context, useV2: true);
      return;
    }

    final balance = _patient?.walletBalance;
    if (balance == null) {
      _show('Your wallet is still loading. Please try again.');
      return;
    }

    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const ManualTransferPaymentScreen()),
    );
    if (added == true && mounted) await _refreshPatientProfile();
  }

  Future<void> _showLowBalanceDialog({
    required double requiredAmount,
    required double availableBalance,
    required double shortfall,
  }) async {
    if (!mounted) return;
    final safeRequired = requiredAmount.isFinite ? requiredAmount : 0.0;
    final safeAvailable = availableBalance.isFinite ? availableBalance : 0.0;
    final safeShortfall = shortfall.isFinite && shortfall > 0
        ? shortfall
        : (safeRequired - safeAvailable).clamp(0.0, double.infinity).toDouble();

    final add = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierColor: Colors.black.withValues(alpha: .48),
      builder: (dialogContext) => V2Localized(
        child: V2Surface(
          child: Builder(
            builder: (context) {
              final strings = V2Strings.of(context);
              return Dialog(
                backgroundColor: V2Colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                insetPadding: const EdgeInsets.symmetric(horizontal: 24),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      const V2Artwork('consult_wallet', width: 28),
                      Text(
                        strings['consultInsufficient'],
                        textAlign: TextAlign.center,
                        style: v2Type(20, 26, weight: FontWeight.w500),
                      ),
                      Text(
                        strings['consultInsufficientDetail'],
                        textAlign: TextAlign.center,
                        style: v2Type(14, 20, color: V2Colors.detail),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: V2Colors.neutral,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            spacing: 8,
                            children: [
                              _BalanceDialogRow(
                                label: strings['doctorConsultationFee'],
                                value: formatPkr(context, safeRequired),
                              ),
                              _BalanceDialogRow(
                                label: strings['consultWalletBalance'],
                                value: formatPkr(context, safeAvailable),
                              ),
                              _BalanceDialogRow(
                                label: strings['consultAmountNeeded'],
                                value: formatPkr(context, safeShortfall),
                              ),
                            ],
                          ),
                        ),
                      ),
                      V2PrimaryButton(
                        label: strings['consultWalletAdd'],
                        onPressed: () => Navigator.pop(dialogContext, true),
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
    if (add == true && mounted) await _openAddMoney();
  }

  Future<void> _cancelRequest() async {
    final locale = V2LocaleHost.of(context)?.value;
    final strings = V2Strings.forLocale(locale);
    final booking = _booking;
    if (booking == null || _cancelling) return;
    if (!_canCancelPendingRequest) {
      _show(strings['consultCancellationDelay']);
      return;
    }

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => V2Localized(
        child: V2Surface(
          child: Builder(
            builder: (context) {
              final strings = V2Strings.of(context);
              return V2ConfirmationSheet(
                title: strings['consultCancelQuestion'],
                description: strings['consultCancelDetail'].replaceFirst(
                  '{name}',
                  doctor.displayName(v2LanguageCode(context)),
                ),
                cancelLabel: strings['consultKeepRequest'],
                confirmLabel: strings['cancelRequest'],
                icon: const V2Artwork('pending_schedule', width: 24),
                destructive: true,
                onCancel: () => Navigator.pop(context, false),
                onConfirm: () => Navigator.pop(context, true),
              );
            },
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await _repository.cancelPendingBooking(booking.id);
      await _bookingSubscription?.cancel();
      if (!mounted) return;
      setState(() => _setBooking(null));
      unawaited(_refreshPatientProfile());
      _show(strings['consultRequestCancelled']);
    } catch (error) {
      if (mounted) _show(_message(error));
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _openDoctorProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorDetailsScreen(doctor: doctor)),
    );
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.black87,
        ),
      );
  }

  String _message(Object error) {
    return AppErrorMessage.from(error);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _timeSinceServerSync.stop();
    _bookingSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildRequest)),
  );

  Widget _buildRequest(BuildContext context) {
    if (_chatUnlocked) {
      return ChatRoomScreen(
        bookingId: _booking!.id,
        peerName: doctor.displayName(v2LanguageCode(context)),
        peerAvatarUrl: doctor.profileImage,
        peerSubtitle: _subtitle,
        peerVerified: doctor.isDoctorVerified,
        onPeerTap: _openDoctorProfile,
      );
    }

    final strings = V2Strings.of(context);
    final photo = doctor.profileImage?.trim();
    return Scaffold(
      backgroundColor: V2Colors.chatBacking,
      body: Column(
        children: [
          ColoredBox(
            color: V2Colors.surface,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 11, bottom: 15),
                child: V2ChatHeader(
                  name: doctor.displayName(v2LanguageCode(context)),
                  specialty: _subtitle,
                  backLabel: strings['back'],
                  videoLabel: strings['callLocked'],
                  verifiedLabel: strings['verified'],
                  onBack: () => Navigator.maybePop(context),
                  onVideo: null,
                  verified: doctor.isDoctorVerified,
                  avatar: photo == null || photo.isEmpty
                      ? null
                      : CachedNetworkImageProvider(photo),
                  avatarFallback: const V2Artwork('profile', width: 23),
                  onPeerTap: _openDoctorProfile,
                  trailing: V2LockedVideoAction(label: strings['callLocked']),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const AppProfileShimmer()
                : _error != null
                ? _ErrorState(message: _error!, retry: _load)
                : _ConversationPrelude(
                    pending: _isPending,
                    requesting: _requesting,
                    doctorAvailable: doctor.isAvailable,
                    cancellationRemaining: _cancellationRemaining,
                    canCancel: _canCancelPendingRequest,
                    cancelling: _cancelling,
                    onRequest: _requestConsultation,
                    onCancel: _cancelRequest,
                    wallet: _isPending
                        ? null
                        : _WalletFeeBar(
                            balance: _patient?.walletBalance,
                            fee: doctor.consultationFee ?? 0,
                            onAdd: _openAddMoney,
                          ),
                  ),
          ),
          if (!_loading && _error == null) const _LockedComposer(),
        ],
      ),
    );
  }
}

class _BalanceDialogRow extends StatelessWidget {
  const _BalanceDialogRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: Text(label, style: v2Type(13, 18, color: V2Colors.detail)),
      ),
      Flexible(
        child: Text(
          value,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.end,
          style: v2Type(15, 20, weight: FontWeight.w500),
        ),
      ),
    ],
  );
}

class _ConversationPrelude extends StatelessWidget {
  const _ConversationPrelude({
    required this.pending,
    required this.requesting,
    required this.doctorAvailable,
    required this.cancellationRemaining,
    required this.canCancel,
    required this.cancelling,
    required this.onRequest,
    required this.onCancel,
    this.wallet,
  });

  final bool pending;
  final bool requesting;
  final bool doctorAvailable;
  final Duration? cancellationRemaining;
  final bool canCancel;
  final bool cancelling;
  final VoidCallback onRequest;
  final VoidCallback onCancel;
  final Widget? wallet;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final state = !pending
        ? V2WallpaperState.request
        : cancellationRemaining == null ||
              (cancellationRemaining!.inMilliseconds + 999) ~/ 1000 >= 1800
        ? V2WallpaperState.waitingFull
        : V2WallpaperState.waitingPartial;
    return V2ChatWallpaper(
      state: state,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final statusTop =
              (bounds.maxHeight * (pending ? 212 / 613 : 218 / 613)).clamp(
                68.0,
                pending ? 212.0 : 218.0,
              );
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                  child: Column(
                    children: [
                      V2DateMarker(strings['today']),
                      SizedBox(height: statusTop - 45),
                      if (pending)
                        _PendingRequestStatus(
                          remaining: cancellationRemaining,
                          canCancel: canCancel,
                          cancelling: cancelling,
                          onCancel: onCancel,
                        )
                      else
                        _RequestPrompt(
                          available: doctorAvailable,
                          requesting: requesting,
                          onRequest: onRequest,
                        ),
                    ],
                  ),
                ),
              ),
              if (wallet case final panel?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 13),
                  child: panel,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RequestPrompt extends StatefulWidget {
  const _RequestPrompt({
    required this.available,
    required this.requesting,
    required this.onRequest,
  });
  final bool available;
  final bool requesting;
  final VoidCallback onRequest;

  @override
  State<_RequestPrompt> createState() => _RequestPromptState();
}

class _RequestPromptState extends State<_RequestPrompt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  void _syncPulse() {
    final animate =
        widget.available &&
        !widget.requesting &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!animate && _pulse.isAnimating) {
      _pulse.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _RequestPrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return V2Tap(
      label: strings['consultSend'],
      onTap: widget.available && !widget.requesting ? widget.onRequest : null,
      radius: 18,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 247),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 106,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (_pulse.isAnimating)
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _pulse,
                        builder: (_, child) {
                          final progress = _pulse.value;
                          return Transform.scale(
                            scale:
                                1 +
                                .32 * Curves.easeOutCubic.transform(progress),
                            child: Opacity(
                              opacity: .17 * (1 - progress),
                              child: child,
                            ),
                          );
                        },
                        child: const SizedBox.expand(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: V2Colors.brand,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: Color(0xffcadced),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.expand(
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.available
                                ? V2Colors.brand
                                : V2Colors.muted,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox.square(
                            dimension: 72,
                            child: Center(
                              child: widget.requesting
                                  ? const SizedBox.square(
                                      dimension: 24,
                                      child: CircularProgressIndicator(
                                        color: V2Colors.surface,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const V2Artwork(
                                      'consult_request_send',
                                      width: 31,
                                      directional: true,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              strings['consultSend'],
              textAlign: TextAlign.center,
              style: v2Type(
                22,
                28,
                weight: FontWeight.w500,
                tracking: -4,
                percent: true,
              ),
            ),
            const SizedBox(height: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 231),
              child: Text(
                strings[widget.available
                    ? 'consultSendDetail'
                    : 'doctorOffline'],
                textAlign: TextAlign.center,
                style: v2Type(
                  15,
                  21,
                  tracking: -2.8,
                  percent: true,
                  color: V2Colors.ink.withValues(alpha: .72),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingRequestStatus extends StatelessWidget {
  const _PendingRequestStatus({
    required this.remaining,
    required this.canCancel,
    required this.cancelling,
    required this.onCancel,
  });

  final Duration? remaining;
  final bool canCancel;
  final bool cancelling;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          V2ConsultationCountdown(
            label: strings['waiting'],
            remaining: remaining,
            total: _PatientConsultationRequestScreenState
                ._patientCancellationDelay,
          ),
          if (canCancel) ...[
            const SizedBox(height: 13),
            TextButton(
              onPressed: cancelling ? null : onCancel,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFA75048),
                minimumSize: const Size(44, 42),
              ),
              child: Text(
                strings[cancelling ? 'cancelling' : 'cancelRequest'],
                style: v2Type(14, 19, weight: FontWeight.w500),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WalletFeeBar extends StatelessWidget {
  const _WalletFeeBar({
    required this.fee,
    required this.balance,
    required this.onAdd,
  });

  final double fee;
  final double? balance;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: V2Colors.surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 159,
              child: V2Tap(
                label: strings['consultWalletAdd'],
                onTap: onAdd,
                radius: 15,
                child: Row(
                  children: [
                    Expanded(
                      child: _WalletMetric(
                        asset: 'consult_wallet',
                        label: strings['wallet'],
                        value: balance == null
                            ? strings['signIn']
                            : formatPkr(context, balance!),
                        numeric: balance != null,
                      ),
                    ),
                    const SizedBox(
                      width: 36,
                      height: 44,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xffebf4ff),
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox.square(
                            dimension: 23,
                            child: Center(
                              child: V2Artwork('consult_add', width: 14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(width: 1, height: 33, color: const Color(0xffeeedeb)),
            const SizedBox(width: 12),
            Expanded(
              flex: 147,
              child: _WalletMetric(
                asset: 'consult_fee',
                label: strings['consultFee'],
                value: formatPkr(context, fee),
                numeric: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletMetric extends StatelessWidget {
  const _WalletMetric({
    required this.asset,
    required this.label,
    required this.value,
    required this.numeric,
  });

  final String asset;
  final String label;
  final String value;
  final bool numeric;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 9,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xffebf4ff),
          borderRadius: BorderRadius.circular(10),
        ),
        child: SizedBox.square(
          dimension: 31,
          child: Center(child: V2Artwork(asset, width: 17)),
        ),
      ),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: v2Type(
                11,
                15,
                tracking: .1,
                color: const Color(0xff5f6368),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                maxLines: 1,
                textDirection: numeric && !usesPersian(context) ? TextDirection.ltr : null,
                style: v2Type(
                  15,
                  19,
                  weight: FontWeight.w500,
                  tracking: -3,
                  percent: true,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _LockedComposer extends StatelessWidget {
  const _LockedComposer();

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: V2Colors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(35)),
      ),
      child: SafeArea(
        top: false,
        child: Semantics(
          enabled: false,
          label: strings['consultMessageLocked'],
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 11, 11, 18),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 11, 6),
                    decoration: BoxDecoration(
                      color: V2Colors.field,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      spacing: 6,
                      children: [
                        const V2Artwork('consult_lock', width: 19),
                        Expanded(
                          child: Text(
                            strings['message'],
                            style: v2Type(
                              14,
                              19,
                              tracking: .1,
                              color: const Color(0xff595959),
                            ),
                          ),
                        ),
                        const V2Artwork('consult_attach_disabled', width: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox.square(
                  dimension: 48,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: V2Colors.field,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.expand(
                          child: Center(
                            child: V2Artwork(
                              'consult_voice_disabled',
                              width: 21,
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: -2,
                        bottom: -1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xffe7e7e7),
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox.square(
                            dimension: 18,
                            child: Center(
                              child: V2Artwork('consult_voice_lock', width: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppIcon(Icons.error_outline_rounded, size: 36),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          TextButton(onPressed: retry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

import 'dart:async';
import 'package:darmaan/core/models/booking_model.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/discovery.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/presentation/auth/repository/login/auth_repository.dart';
import 'package:darmaan/presentation/auth/screens/login/splash_screen.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/repository/doctor_discovery_filter.dart';
import 'package:darmaan/presentation/home/patient/screens/medicines_announcement_screen.dart';
import 'package:darmaan/presentation/auth/screens/login/login_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/patinet_profile_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_consultation_request_screen.dart';
import 'package:darmaan/presentation/home/wallet/screens/wallet_transactions_screen.dart';
import 'package:darmaan/widgets/guest_access.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:darmaan/presentation/home/chat/chat_room.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:darmaan/core/services/public_directory_development.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({
    super.key,
    this.loadGuestCatalogue,
    this.openStore = false,
  });

  final bool openStore;

  /// An isolated guest catalogue can use the real route without auth services.
  final Future<List<UserModel>> Function()? loadGuestCatalogue;

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AuthRepository _loginRepository = AuthRepository();
  late final PatientRepository _patientRepository = PatientRepository();
  static const _doctorsTab = 0;
  static const _walletTab = 1;
  static const _profileTab = 2;
  static const _storeTab = 3;

  bool isLoggingOut = false;

  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _searchMotion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _searchProgress = _searchMotion.drive(
    CurveTween(curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _discoveryProgress = ReverseAnimation(
    _searchProgress,
  );
  late Future<List<UserModel>> _doctorsFuture;
  StreamSubscription<List<BookingModel>>? _activeBookingsSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  RealtimeChannel? _doctorChangesChannel;
  Timer? _doctorRefreshDebounce;
  List<UserModel> _lastDoctors = const [];
  Map<String, BookingModel> _activeBookingByDoctor = const {};
  bool _isRefreshingDoctors = false;
  DoctorSpecialtyOption? _specialty;
  String? _language;
  bool _offline = false;
  bool _catalogueLoadFailed = false;
  bool _showSearch = false;

  int _currentTabIndex = 0;
  int _walletRefreshToken = 0;
  int _profileRefreshToken = 0;
  ({String owner, String url})? _profilePhoto;

  bool get _isGuest =>
      widget.loadGuestCatalogue != null ||
      Supabase.instance.client.auth.currentUser == null;
  Future<List<UserModel>> _fetchDoctors() =>
      widget.loadGuestCatalogue?.call() ?? _patientRepository.getAllDoctors();

  void _onProfileLoaded(UserModel patient) {
    if (_isGuest ||
        patient.uid != Supabase.instance.client.auth.currentUser?.id) {
      return;
    }
    final url = patient.profileImage?.trim();
    final photo = url == null || url.isEmpty
        ? null
        : (owner: patient.uid, url: url);
    if (photo != _profilePhoto) setState(() => _profilePhoto = photo);
  }

  @override
  void initState() {
    super.initState();
    if (widget.openStore) _currentTabIndex = _storeTab;
    WidgetsBinding.instance.addObserver(this);
    _doctorsFuture = _loadInitialDoctors();
    if (widget.loadGuestCatalogue == null) {
      unawaited(_watchConnectivity());
      if (!publicDirectoryDevelopment) _watchDoctorChanges();
    }
    if (!_isGuest) {
      _activeBookingsSubscription = _patientRepository
          .watchActivePatientBookings()
          .listen(
            (bookings) {
              if (!mounted) return;
              final priorityByDoctor = <String, BookingModel>{};
              for (final booking in bookings) {
                final existing = priorityByDoctor[booking.doctorId];
                if (existing == null ||
                    (booking.hasUpcomingFollowUp &&
                        !existing.hasUpcomingFollowUp) ||
                    (booking.hasUpcomingFollowUp &&
                        existing.hasUpcomingFollowUp &&
                        booking.followUpDate!.isBefore(
                          existing.followUpDate!,
                        ))) {
                  priorityByDoctor[booking.doctorId] = booking;
                }
              }
              setState(() {
                _activeBookingByDoctor = priorityByDoctor;
              });
            },
            onError: (_) {
              // Doctor discovery remains available if realtime reconnects slowly.
            },
          );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activeBookingsSubscription?.cancel();
    _connectivitySubscription?.cancel();
    _doctorChangesChannel?.unsubscribe();
    _doctorRefreshDebounce?.cancel();
    _searchMotion.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _watchConnectivity() async {
    var hadConnection = true;

    void update(List<ConnectivityResult> results) {
      final connected =
          results.isNotEmpty &&
          results.any((result) => result != ConnectivityResult.none);
      final reconnected = connected && !hadConnection;
      hadConnection = connected;
      if (!mounted) return;
      if (_offline == connected) setState(() => _offline = !connected);
      if (!reconnected) return;
      _refreshDoctors();
      setState(() {
        _walletRefreshToken++;
        _profileRefreshToken++;
      });
    }

    try {
      update(await Connectivity().checkConnectivity());
      if (!mounted) return;
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        update,
      );
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentTabIndex == 0) {
      _refreshDoctors();
    }
  }

  void _watchDoctorChanges() {
    _doctorChangesChannel = Supabase.instance.client
        .channel('patient-home-doctor-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          filter: const PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'role',
            value: 'doctor',
          ),
          callback: (_) {
            _doctorRefreshDebounce?.cancel();
            _doctorRefreshDebounce = Timer(
              const Duration(milliseconds: 350),
              () {
                if (mounted && _currentTabIndex == 0) {
                  unawaited(_refreshDoctors());
                }
              },
            );
          },
        )
        .subscribe();
  }

  Future<List<UserModel>> _loadInitialDoctors() async {
    try {
      final doctors = await _fetchDoctors();
      _lastDoctors = doctors;
      return doctors;
    } catch (_) {
      _catalogueLoadFailed = true;
      rethrow;
    }
  }

  Future<void> _refreshDoctors() async {
    if (_isRefreshingDoctors) return;
    _isRefreshingDoctors = true;
    try {
      final doctors = await _fetchDoctors();
      if (!mounted) return;
      if (!_catalogueLoadFailed &&
          _sameDoctorCatalogue(_lastDoctors, doctors)) {
        return;
      }
      _catalogueLoadFailed = false;
      _lastDoctors = doctors;
      setState(() {
        _doctorsFuture = Future.value(doctors);
      });
    } catch (error) {
      debugPrint('Patient doctor refresh failed: $error');
    } finally {
      _isRefreshingDoctors = false;
    }
  }

  static bool _sameDoctorCatalogue(
    List<UserModel> previous,
    List<UserModel> current,
  ) {
    if (identical(previous, current)) return true;
    if (previous.length != current.length) return false;
    for (var index = 0; index < previous.length; index++) {
      final a = previous[index];
      final b = current[index];
      if (a.uid != b.uid ||
          a.name != b.name ||
          a.persianName != b.persianName ||
          a.profileImage != b.profileImage ||
          a.isProfileCompleted != b.isProfileCompleted ||
          a.gender != b.gender ||
          a.title != b.title ||
          a.specialization != b.specialization ||
          a.qualification != b.qualification ||
          a.experienceYears != b.experienceYears ||
          a.consultationFee != b.consultationFee ||
          a.bio != b.bio ||
          a.introVideoUrl != b.introVideoUrl ||
          !listEquals(a.spokenLanguageCodes, b.spokenLanguageCodes) ||
          a.isDoctorVerified != b.isDoctorVerified ||
          a.isAvailable != b.isAvailable ||
          a.doctorRating != b.doctorRating ||
          a.doctorReviewCount != b.doctorReviewCount ||
          a.doctorCompletedConsultationCount !=
              b.doctorCompletedConsultationCount) {
        return false;
      }
    }
    return true;
  }

  Future<void> _logout() async {
    if (isLoggingOut) return;

    final confirmed = await V2ConfirmationSheet.show(
      context,
      titleKey: 'signOutQuestion',
      descriptionKey: 'signOutWarning',
      confirmKey: 'signOut',
      icon: const V2Artwork('profile_logout', width: 21),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      isLoggingOut = true;
    });

    try {
      await _loginRepository.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoggingOut = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.black87,
          content: Text(AppErrorMessage.from(e)),
        ),
      );
    }
  }

  void _openDoctorDetails(UserModel doctor) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorDetailsScreen(doctor: doctor)),
    );
  }

  void _openConsultation(UserModel doctor, {BookingModel? booking}) {
    if (booking != null &&
        (booking.status == BookingStatus.accepted ||
            booking.status == BookingStatus.inProgress)) {
      final subtitle = [doctor.specialization, doctor.title]
          .whereType<String>()
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .join(' | ');
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            bookingId: booking.id,
            peerName: doctor.displayName(v2LanguageCode(context)),
            peerAvatarUrl: doctor.profileImage,
            peerSubtitle: subtitle.isEmpty ? 'Doctor' : subtitle,
            peerVerified: doctor.isDoctorVerified,
            onPeerTap: () => _openDoctorDetails(doctor),
          ),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => booking?.hasScheduledFollowUp == true
            ? DoctorDetailsScreen(doctor: doctor)
            : PatientConsultationRequestScreen(doctor: doctor),
      ),
    );
  }

  void _selectTab(int index) {
    final changingTab = _currentTabIndex != index;
    final returningHome = index == _doctorsTab && changingTab;
    if (_showSearch) _closeSearch();
    setState(() {
      _currentTabIndex = index;
      if (index == _walletTab && changingTab) _walletRefreshToken++;
      if (index == _profileTab) _profileRefreshToken++;
    });
    if (returningHome) unawaited(_refreshDoctors());
  }

  void _closeSearch() => _setSearchExpanded(false);

  void _setSearchExpanded(bool expanded) {
    if (expanded && widget.loadGuestCatalogue == null) {
      unawaited(_refreshDoctors());
    }
    if (!expanded) {
      FocusManager.instance.primaryFocus?.unfocus();
      _searchController.clear();
    }
    setState(() {
      _showSearch = expanded;
      if (!expanded) {
        _specialty = null;
        _language = null;
      }
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _searchMotion.value = expanded ? 1 : 0;
    } else if (expanded) {
      _searchMotion.forward();
    } else {
      _searchMotion.reverse();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_showSearch,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _showSearch) _closeSearch();
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _currentTabIndex,
          children: [
            V2Localized(
              child: V2Surface(child: Builder(builder: _discovery)),
            ),
            _isGuest
                ? _currentTabIndex != _walletTab
                      ? const SizedBox.shrink()
                      : V2Localized(
                          child: V2Surface(
                            child: V2GuestWallet(
                              onLogin: () => openLogin(context, useV2: true),
                            ),
                          ),
                        )
                : WalletTransactionsScreen(
                    refreshToken: _walletRefreshToken,
                    embedded: true,
                  ),
            _isGuest
                ? V2Localized(
                    child: V2Surface(child: Builder(builder: _guestProfile)),
                  )
                : PatientProfileScreen(
                    refreshToken: _profileRefreshToken,
                    onProfileLoaded: _onProfileLoaded,
                    onLogout: _logout,
                    isLoggingOut: isLoggingOut,
                    onBack: () => _selectTab(_doctorsTab),
                  ),
            V2Localized(
              child: V2Surface(
                child: StoreScreen(
                  active: _currentTabIndex == _storeTab,
                  patientId: _isGuest
                      ? null
                      : Supabase.instance.client.auth.currentUser?.id,
                  onLogin: () => LoginScreen.showV2(context, openStore: true),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: SizeTransition(
          sizeFactor: _discoveryProgress,
          axisAlignment: 1,
          child: FadeTransition(
            opacity: _discoveryProgress,
            child: IgnorePointer(
              ignoring: _showSearch,
              child: V2Localized(
                child: Builder(
                  builder: (context) {
                    final strings = V2Strings.of(context);
                    return V2NavigationBar(
                      destinations: [
                        V2NavDestination(strings['doctors'], 'doctors'),
                        V2NavDestination.material(
                          strings['storeNav'],
                          Icons.storefront_rounded,
                        ),
                        V2NavDestination(strings['wallet'], 'wallet'),
                      ],
                      selected: switch (_currentTabIndex) {
                        _doctorsTab => 0,
                        _storeTab => 1,
                        _walletTab => 2,
                        _ => -1,
                      },
                      onSelected: (index) => _selectTab(
                        const [_doctorsTab, _storeTab, _walletTab][index],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _guestProfile(BuildContext context) {
    final strings = V2Strings.of(context);
    return V2GuestProfile(
      onBack: () => _selectTab(_doctorsTab),
      onLogin: () => openLogin(context, useV2: true),
      languageAction: V2LocaleHost.of(context) == null
          ? null
          : V2Tap(
              label: strings['appLanguage'],
              onTap: () => showV2AppLanguagePicker(context),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(
                  color: V2Colors.field,
                  borderRadius: BorderRadius.all(
                    Radius.circular(V2Metrics.pill),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    const Icon(
                      Icons.language_rounded,
                      size: 18,
                      color: V2Colors.ink,
                    ),
                    Text(
                      v2DisplayLanguageNames[Localizations.localeOf(
                        context,
                      ).languageCode]!,
                      style: v2Type(13, 18, weight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _discovery(BuildContext context) {
    final strings = V2Strings.of(context);
    final photo = _profilePhoto;
    final profileImage =
        photo != null &&
            !_isGuest &&
            photo.owner == Supabase.instance.client.auth.currentUser?.id
        ? CachedNetworkImageProvider(photo.url)
        : null;
    final filter = DoctorDiscoveryFilter(
      _searchController.text,
      specialty: _specialty?.code,
      language: _language,
    );
    return Column(
      children: [
        V2ExpandingSearchHeader(
          expanded: _showSearch,
          progress: _searchProgress,
          header: V2DiscoveryHeader(
            searchLabel: strings['search'],
            profileLabel: strings['profile'],
            onSearch: () => _setSearchExpanded(true),
            onProfile: () => _selectTab(_profileTab),
            profileImage: profileImage,
            showBackground: false,
          ),
          searchField: V2SearchField(
            controller: _searchController,
            hint: strings['search'],
            backLabel: strings['back'],
            onBack: _closeSearch,
            filtered: filter.isActive,
            onChanged: (_) => setState(() {}),
            showBackground: false,
          ),
        ),
        Expanded(
          child: FutureBuilder<List<UserModel>>(
            future: _doctorsFuture,
            builder: (context, snapshot) {
              final ranked = snapshot.data ?? const <UserModel>[];
              final specialties = DoctorDiscoveryFilter.specialtiesFrom(
                ranked,
                selected: _specialty,
              );
              final doctors = _visibleDoctors(ranked, filter);
              final languagesUnavailable =
                  doctors.isEmpty &&
                  _language != null &&
                  ranked.isNotEmpty &&
                  ranked.every((doctor) => doctor.spokenLanguageCodes.isEmpty);
              final title = filter.isActive
                  ? '${doctors.length} ${strings[doctors.length == 1 ? 'result' : 'results']}'
                  : strings['doctors'];
              final loading =
                  snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData;
              final pending = doctors
                  .where(
                    (doctor) =>
                        _activeBookingByDoctor[doctor.uid]?.status ==
                        BookingStatus.pending,
                  )
                  .firstOrNull;
              return RefreshIndicator(
                color: V2Colors.brand,
                onRefresh: _refreshDoctors,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizeTransition(
                        sizeFactor: _searchProgress,
                        axisAlignment: -1,
                        child: FadeTransition(
                          opacity: _searchProgress,
                          child: IgnorePointer(
                            ignoring: !_showSearch,
                            child: ExcludeFocus(
                              excluding: !_showSearch,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: 24,
                                      top: 21,
                                    ),
                                    child: V2DoctorFilterControls(
                                      specialties: specialties,
                                      specialty: _specialty?.code,
                                      language: _language,
                                      onSpecialtyChanged: (value) =>
                                          setState(() {
                                            _specialty = value == null
                                                ? null
                                                : specialties.firstWhere(
                                                    (option) =>
                                                        option.code == value,
                                                  );
                                          }),
                                      onLanguageChanged: (value) =>
                                          setState(() => _language = value),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      17,
                                      24,
                                      10,
                                    ),
                                    child: Text(
                                      title,
                                      style: v2Type(
                                        14,
                                        18,
                                        weight: FontWeight.w500,
                                        color: V2Colors.searchInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizeTransition(
                              sizeFactor: _discoveryProgress,
                              axisAlignment: -1,
                              child: SizedBox(
                                height: pending == null ? 27 : 19,
                              ),
                            ),
                          ),
                          if (pending != null)
                            SliverToBoxAdapter(
                              child: SizeTransition(
                                sizeFactor: _discoveryProgress,
                                axisAlignment: -1,
                                child: FadeTransition(
                                  opacity: _discoveryProgress,
                                  child: IgnorePointer(
                                    ignoring: _showSearch,
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 23,
                                      ),
                                      child: V2PendingDiscoveryCard(
                                        label: strings['requestPending'],
                                        doctorName: pending.displayName(v2LanguageCode(context)),
                                        onTap: () => _openConsultation(
                                          pending,
                                          booking:
                                              _activeBookingByDoctor[pending
                                                  .uid],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (loading)
                            const SliverToBoxAdapter(
                              child: _DoctorListShimmer(),
                            )
                          else if (snapshot.hasError || doctors.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 28),
                                child: _MessageState(
                                  icon: snapshot.hasError
                                      ? Icons.error_outline_rounded
                                      : Icons.search_off_rounded,
                                  message: snapshot.hasError
                                      ? (_offline
                                            ? strings['offlineDoctors']
                                            : AppErrorMessage.from(
                                                snapshot.error,
                                              ))
                                      : strings[languagesUnavailable
                                            ? 'spokenLanguagesUnavailable'
                                            : 'noDoctors'],
                                ),
                              ),
                            )
                          else
                            SliverList.builder(
                              itemCount: doctors.length,
                              itemBuilder: (context, index) =>
                                  _doctorTile(context, doctors[index], index),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<UserModel> _visibleDoctors(
    List<UserModel> catalogue,
    DoctorDiscoveryFilter filter,
  ) {
    final ranked =
        [
          for (final (index, doctor) in catalogue.indexed)
            if (filter.matches(doctor)) (index, doctor),
        ]..sort((a, b) {
          final aBooking = _activeBookingByDoctor[a.$2.uid];
          final bBooking = _activeBookingByDoctor[b.$2.uid];
          if (aBooking == null)
            return bBooking == null ? a.$1.compareTo(b.$1) : 1;
          if (bBooking == null) return -1;
          if (aBooking.hasUpcomingFollowUp != bBooking.hasUpcomingFollowUp) {
            return aBooking.hasUpcomingFollowUp ? -1 : 1;
          }
          final statusOrder = _activeStatusPriority(
            aBooking.status,
          ).compareTo(_activeStatusPriority(bBooking.status));
          return statusOrder == 0
              ? bBooking.updatedAt.compareTo(aBooking.updatedAt)
              : statusOrder;
        });
    return [for (final (_, doctor) in ranked) doctor];
  }

  Widget _doctorTile(BuildContext context, UserModel doctor, int index) {
    final strings = V2Strings.of(context);
    final booking = _activeBookingByDoctor[doctor.uid];
    final photo = doctor.profileImage?.trim();
    final image = photo != null && photo.isNotEmpty
        ? CachedNetworkImageProvider(photo)
        : null;
    final status = booking?.hasUpcomingFollowUp == true
        ? strings['followUp']
        : switch (booking?.status) {
            BookingStatus.accepted ||
            BookingStatus.inProgress => strings['inConsultation'],
            BookingStatus.pending when _showSearch => strings['requestPending'],
            _ => null,
          };
    return V2DoctorTile(
      key: ValueKey(doctor.uid),
      name: doctor.displayName(v2LanguageCode(context)),
      specialty: doctor.specialization?.trim() ?? '',
      photoLabel: '${strings['portrait']} ${doctor.displayName(v2LanguageCode(context))}',
      verifiedLabel: strings['verified'],
      available: doctor.isAvailable && !_offline,
      verified: doctor.isDoctorVerified,
      image: image,
      consultationStatus: status,
      showDivider: !_showSearch,
      dividerTrailing: index == 0 ? 12 : 16,
      onOpen: () => _openConsultation(doctor, booking: booking),
      onPhoto: () async {
        final consult = await V2PortraitPreview.show<bool>(
          context,
          dismissLabel: strings['dismiss'],
          panelBuilder: (dialogContext) => V2PortraitPreview(
            image: image,
            fee: doctor.consultationFee == null
                ? '—'
                : formatPkr(context, doctor.consultationFee!),
            experience: doctor.experienceYears == null
                ? '—'
                : strings['yearsExperience'].replaceFirst(
                    '{years}',
                    '${doctor.experienceYears}',
                  ),
            consultLabel: strings['consult'],
            onConsult: () => Navigator.of(dialogContext).pop(true),
          ),
        );
        if (consult == true && mounted) {
          _openConsultation(
            doctor,
            booking: _activeBookingByDoctor[doctor.uid],
          );
        }
      },
    );
  }

  static int _activeStatusPriority(BookingStatus status) => switch (status) {
    BookingStatus.inProgress => 0,
    BookingStatus.accepted => 1,
    BookingStatus.pending => 2,
    _ => 3,
  };
}

class _DoctorListShimmer extends StatefulWidget {
  const _DoctorListShimmer();

  @override
  State<_DoctorListShimmer> createState() => _DoctorListShimmerState();
}

class _DoctorListShimmerState extends State<_DoctorListShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = (_controller.value * 4) - 2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 1, 0),
            end: Alignment(slide + 1, 0),
            colors: const [
              Color(0xFFE9EDF1),
              Color(0xFFF8F9FA),
              Color(0xFFE9EDF1),
            ],
            stops: const [0.25, 0.5, 0.75],
          ).createShader(bounds),
          child: Column(
            children: [for (var i = 0; i < 7; i++) const _DoctorSkeletonRow()],
          ),
        );
      },
    );
  }
}

class _DoctorSkeletonRow extends StatelessWidget {
  const _DoctorSkeletonRow();

  static const _color = Color(0xFFE2E6EA);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        children: [
          const CircleAvatar(radius: 28, backgroundColor: _color),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 150,
                  height: 15,
                  decoration: BoxDecoration(
                    color: _color,
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
                const SizedBox(height: 9),
                Container(
                  width: 120,
                  height: 11,
                  decoration: BoxDecoration(
                    color: _color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _MessageState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        children: [
          AppIcon(icon, size: 34, color: V2Colors.secondaryInk),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: v2Type(
              13,
              18,
              weight: FontWeight.w500,
              color: V2Colors.secondaryInk,
            ),
          ),
        ],
      ),
    );
  }
}

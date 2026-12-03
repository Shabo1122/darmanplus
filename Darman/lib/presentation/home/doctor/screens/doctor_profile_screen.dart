import 'dart:async';

import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/presentation/home/account/customer_support_screen.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/core/utils/phone_number_formatter.dart';
import 'package:darmaan/presentation/auth/repository/login/auth_repository.dart';
import 'package:darmaan/presentation/auth/screens/login/splash_screen.dart';
import 'package:darmaan/presentation/home/account/account_screen.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_profile_repository.dart';
import 'package:darmaan/presentation/home/doctor/screens/edit_doctor_profile_screen.dart';
import 'package:darmaan/presentation/home/doctor/screens/doctor_appointments_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_reviews_screen.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/widgets/video_dilog.dart';

import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';

class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    super.key,
    this.onCompletionChanged,
    this.repository,
  });

  final ValueChanged<bool>? onCompletionChanged;
  final DoctorProfileRepository? repository;

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  late final _repository = widget.repository ?? DoctorProfileRepository();
  late final _loginRepository = AuthRepository();

  UserModel? _user;
  bool isLoading = true;
  String? error;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final user = await _repository.getDoctorProfile();
      if (!mounted) return;
      setState(() {
        _user = user;
        isLoading = false;
      });
      widget.onCompletionChanged?.call(
        user.isProfileCompleted && user.doctorProfileCompletion >= 1,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = AppErrorMessage.from(e);
        isLoading = false;
      });
    }
  }

  Future<void> _goToEdit() async {
    if (_user == null) return;

    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditDoctorProfileScreen(currentUser: _user!),
      ),
    );

    if (updated == true) {
      _loadProfile();
    }
  }

  void _openReviews() {
    if (_user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorReviewsScreen(doctor: _user!)),
    );
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const DoctorAppointmentsScreen(
          historyOnly: true,
          showBackButton: true,
        ),
      ),
    );
  }

  void _openAccount() {
    final user = _user;
    if (user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccountScreen(
          user: user,
          onLogout: _logout,
          isLoggingOut: _isLoggingOut,
        ),
      ),
    );
  }

  void _showProfilePhoto(String imageUrl) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (dialogContext) => Dialog(
        elevation: 0,
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 40.h),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20.r),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => const SizedBox(
                      width: 240,
                      height: 240,
                      child: AppIcon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                        size: 44,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              icon: const AppIcon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }

  void _openIntroVideo(String url) {
    showDoctorIntroDialog(
      context,
      url: url,
      doctorName: _user?.name ?? 'Doctor',
      doctor: _user,
    );
  }

  Future<void> _openDocument(String path) async {
    final String url;
    try {
      url = _repository.getDocumentPublicUrl(path);
    } catch (e) {
      _showSnack('Could not open document');
      debugPrint('Failed to resolve public URL for $path: $e');
      return;
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      _showSnack('Invalid document link');
      debugPrint('Document open failed — bad URL: $url');
      return;
    }

    try {
      final canOpenExternally = await canLaunchUrl(uri);
      if (canOpenExternally) {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      }

      final launchedInApp = await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (!launchedInApp) {
        _showSnack('Could not open document');
        debugPrint('All launch modes failed for: $url');
      }
    } catch (e) {
      _showSnack('Could not open document');
      debugPrint('Document open threw: $e');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.outfit(fontSize: 13.sp)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black87,
      ),
    );
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    final confirmed = await V2ConfirmationSheet.show(
      context,
      titleKey: 'signOutQuestion',
      descriptionKey: 'signOutWarning',
      confirmKey: 'signOut',
      icon: const V2Artwork('profile_logout', width: 24),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isLoggingOut = true);
    try {
      await _loginRepository.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SplashScreen()),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoggingOut = false);
      _showSnack(AppErrorMessage.from(error));
    }
  }

  String _formatFee(double fee) {
    return fee % 1 == 0 ? fee.toStringAsFixed(0) : fee.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildProfile)),
  );

  Widget _buildProfile(BuildContext context) {
    final strings = V2Strings.of(context);
    final user = _user;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: V2Colors.surface,
        surfaceTintColor: V2Colors.surface,
        titleSpacing: 24,
        title: Text(
          strings['profile'],
          style: v2Type(
            20,
            26,
            weight: FontWeight.w500,
            tracking: -4,
            percent: true,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: isLoading
            ? const AppProfileShimmer()
            : error != null || user == null
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 16,
                    children: [
                      Text(
                        strings['doctorProfileLoadError'],
                        textAlign: TextAlign.center,
                        style: v2Type(15, 21),
                      ),
                      V2PrimaryButton(
                        label: strings['retry'],
                        onPressed: _loadProfile,
                      ),
                    ],
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _loadProfile,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                  children: [
                    _identity(user, strings),
                    const SizedBox(height: 16),
                    _completion(user, strings),
                    const SizedBox(height: 20),
                    if (user.introVideoUrl case final video?)
                      V2ProfileDestination(
                        title: strings['doctorIntroVideo'],
                        description: '',
                        icon: const V2Artwork(
                          'video',
                          width: 22,
                          tint: V2Colors.brand,
                        ),
                        onTap: () => _openIntroVideo(video),
                      ),
                    V2ProfileDestination(
                      title: strings['patientReviews'],
                      description: '',
                      icon: const V2Artwork('review_star', width: 22),
                      onTap: _openReviews,
                    ),
                    V2ProfileDestination(
                      title: strings['consultationHistory'],
                      description: strings['historyDescription'],
                      icon: const V2Artwork('profile_history', width: 22),
                      onTap: _openHistory,
                    ),
                    V2ProfileDestination(
                      title: strings['accountSettings'],
                      description: strings['accountDescription'],
                      icon: const V2Artwork('profile_settings', width: 22),
                      onTap: _openAccount,
                    ),
                    V2ProfileDestination(
                      title: strings['appLanguage'],
                      description:
                          v2DisplayLanguageNames[Localizations.localeOf(
                            context,
                          ).languageCode]!,
                      icon: const Icon(
                        Icons.language,
                        size: 22,
                        color: V2Colors.ink,
                      ),
                      onTap: () => showV2AppLanguagePicker(context),
                    ),
                    V2ProfileDestination(
                      title: strings['customerSupport'],
                      description: strings['supportDescription'],
                      icon: const V2Artwork('profile_support', width: 22),
                      onTap: () => CustomerSupportScreen.open(context),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      strings['doctorVerificationDocuments'],
                      style: v2Type(16, 22, weight: FontWeight.w500),
                    ),
                    if (user.doctorDocuments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          strings['doctorNoVerificationDocuments'],
                          style: v2Type(13, 18, color: V2Colors.detail),
                        ),
                      ),
                    for (final (index, document)
                        in user.doctorDocuments.indexed)
                      V2ProfileDestination(
                        title: strings['doctorVerificationDocumentNumber']
                            .replaceFirst('{number}', '${index + 1}'),
                        description:
                            strings[user.isDoctorVerified
                                ? 'verified'
                                : 'verificationPending'],
                        icon: const V2Artwork('attachment_document', width: 22),
                        onTap: () => _openDocument(document),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _identity(UserModel user, V2Strings strings) {
    final photo = user.profileImage?.trim();
    final hasPhoto = photo != null && photo.isNotEmpty;
    final fee = user.consultationFee;
    final hasFee = fee != null && fee > 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        spacing: 12,
        children: [
          V2Tap(
            label: strings['profilePhoto'],
            onTap: hasPhoto ? () => _showProfilePhoto(photo) : null,
            child: V2Avatar(
              diameter: 62,
              image: hasPhoto ? CachedNetworkImageProvider(photo) : null,
              background: V2Colors.paleBlue,
              fallback: const V2Artwork(
                'profile',
                width: 24,
                tint: V2Colors.brand,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  spacing: 5,
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        style: v2Type(
                          22,
                          28,
                          weight: FontWeight.w500,
                          tracking: -4,
                          percent: true,
                        ),
                      ),
                    ),
                    if (user.isDoctorVerified)
                      V2VerificationBadge(label: strings['verified']),
                  ],
                ),
                Text(
                  user.specialization ?? strings['doctorSpecializationEmpty'],
                  style: v2Type(13, 18, color: V2Colors.detail),
                ),
                if (user.phone?.trim().isNotEmpty == true)
                  Row(
                    spacing: 5,
                    children: [
                      Flexible(
                        child: Text(
                          formatLocalPhoneNumber(user.phone),
                          textDirection: TextDirection.ltr,
                          style: v2Type(13, 18),
                        ),
                      ),
                      const V2Artwork('profile_verified', width: 15),
                    ],
                  ),
                if (hasFee)
                  Text(
                    strings['doctorFeePerConsultation'].replaceFirst(
                      '{amount}',
                      '\u2066Rs. ${_formatFee(fee)}\u2069',
                    ),
                    style: v2Type(13, 18, color: V2Colors.detail),
                  )
                else
                  V2Tap(
                    onTap: _goToEdit,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        strings['feeUnavailable'],
                        style: v2Type(13, 18, color: V2Colors.brand),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          V2IconAction(
            label: strings['doctorEditProfile'],
            art: const V2Artwork('profile_edit', width: 21),
            fill: V2Colors.surface,
            onPressed: _goToEdit,
          ),
        ],
      ),
    );
  }

  Widget _completion(UserModel user, V2Strings strings) {
    final progress = user.doctorProfileCompletion;
    final complete = progress >= 1;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: V2Colors.neutral,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  strings[complete
                      ? 'doctorProfileComplete'
                      : 'doctorProfileCompletion'],
                  style: v2Type(15, 21, weight: FontWeight.w500),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                textDirection: TextDirection.ltr,
                style: v2Type(15, 21, color: V2Colors.brand),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: V2Colors.surface,
            ),
          ),
          if (!complete) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, done) in [
                  ('profilePhoto', user.profileImage != null),
                  (
                    'doctorSpecialization',
                    user.specialization?.trim().isNotEmpty == true,
                  ),
                  (
                    'doctorQualifications',
                    user.title?.trim().isNotEmpty == true,
                  ),
                  ('experience', (user.experienceYears ?? 0) > 0),
                  ('gender', user.gender?.trim().isNotEmpty == true),
                  ('doctorConsultationFee', (user.consultationFee ?? 0) > 0),
                ])
                  Chip(
                    avatar: Icon(
                      done ? Icons.check : Icons.circle_outlined,
                      size: 14,
                      color: done ? V2Colors.brand : V2Colors.detail,
                    ),
                    label: Text(strings[label], style: v2Type(12, 17)),
                    backgroundColor: V2Colors.surface,
                    side: BorderSide.none,
                  ),
              ],
            ),
            V2PrimaryButton(
              label: strings['completeProfile'],
              onPressed: _goToEdit,
            ),
          ],
        ],
      ),
    );
  }
}

class _VideoPlayerDialog extends StatefulWidget {
  final String videoUrl;

  const _VideoPlayerDialog({required this.videoUrl});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _showControls = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final uri = Uri.tryParse(widget.videoUrl.trim());
    if (uri == null || !uri.hasScheme) {
      if (mounted) setState(() => _hasError = true);
      return;
    }

    VideoPlayerController? candidate;
    try {
      candidate = VideoPlayerController.networkUrl(uri);
      candidate.addListener(_onTick);
      await candidate.initialize().timeout(const Duration(seconds: 25));
      await candidate.play();
      if (!mounted) {
        await candidate.dispose();
        return;
      }
      setState(() {
        _controller = candidate;
        _isInitialized = true;
        _hasError = false;
      });
      _scheduleHide();
      candidate = null;
    } catch (_) {
      candidate?.removeListener(_onTick);
      await candidate?.dispose();
      if (!mounted) return;
      setState(() => _hasError = true);
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller?.value.hasError == true && !_hasError && mounted) {
      setState(() => _hasError = true);
      return;
    }
    if (mounted) setState(() {});
  }

  void _scheduleHide() {
    final controller = _controller;
    if (controller == null) return;
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !_isInitialized || _hasError) return;
    setState(() {
      if (controller.value.isPlaying) {
        controller.pause();
        _hideTimer?.cancel();
      } else {
        controller.play();
        _scheduleHide();
      }
      _showControls = true;
    });
  }

  void _seekBy(Duration offset) {
    final controller = _controller;
    if (controller == null || !_isInitialized || _hasError) return;
    final target = controller.value.position + offset;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > controller.value.duration
              ? controller.value.duration
              : target);
    controller.seekTo(clamped);
    _scheduleHide();
  }

  void _toggleMute() {
    final controller = _controller;
    if (controller == null || !_isInitialized || _hasError) return;
    setState(() {
      controller.setVolume(controller.value.volume == 0 ? 1 : 0);
    });
  }

  Future<void> _retryVideo() async {
    final previous = _controller;
    setState(() {
      _controller = null;
      _hasError = false;
      _isInitialized = false;
    });
    previous?.removeListener(_onTick);
    await previous?.dispose();
    await _initialize();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = d.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '${d.inMinutes}:$seconds';
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final maxWidth = screenSize.width - 32.w;
    final maxHeight = screenSize.height * 0.75;

    double boxWidth = maxWidth;
    double boxHeight = maxWidth * 9 / 16;

    if (_isInitialized) {
      final aspect = _controller?.value.aspectRatio ?? 0;
      if (aspect > 0) {
        boxHeight = boxWidth / aspect;
        if (boxHeight > maxHeight) {
          boxHeight = maxHeight;
          boxWidth = boxHeight * aspect;
        }
      }
    }

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
        child: _buildSafeShell(boxWidth, boxHeight),
      ),
    );
  }

  Widget _buildSafeShell(double boxWidth, double boxHeight) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            width: boxWidth,
            height: boxHeight,
            color: Colors.black,
            child: _buildContent(),
          ),
        ),
        Positioned(
          top: -14.h,
          right: -6.w,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(20.r),
            child: Container(
              width: 34.w,
              height: 34.w,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                Icons.close_rounded,
                size: 19.sp,
                color: Colors.black87,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              Icons.videocam_off_rounded,
              color: Colors.white70,
              size: 30.sp,
            ),
            SizedBox(height: 8.h),
            Text(
              "Couldn't load video",
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.sp),
            ),
            SizedBox(height: 10.h),
            TextButton.icon(
              onPressed: _retryVideo,
              icon: const AppIcon(Icons.refresh_rounded, size: 17),
              label: Text('Try again', style: GoogleFonts.outfit()),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
            ),
          ],
        ),
      );
    }

    final controller = _controller;
    if (!_isInitialized || controller == null) {
      return const Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
    }

    final position = controller.value.position;
    final duration = controller.value.duration;
    final isMuted = controller.value.volume == 0;

    return GestureDetector(
      onTap: _toggleControls,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          VideoPlayer(controller),

          AnimatedOpacity(
            opacity: _showControls ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                    ],
                    stops: const [0, 0.25, 0.6, 1],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top bar
                    Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                      child: Row(
                        children: [
                          Text(
                            'introduction',
                            style: GoogleFonts.outfit(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Center transport controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _TransportButton(
                          icon: Icons.replay_10_rounded,
                          size: 26.sp,
                          onTap: () => _seekBy(const Duration(seconds: -10)),
                        ),
                        SizedBox(width: 28.w),
                        _TransportButton(
                          icon: controller.value.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 34.sp,
                          large: true,
                          onTap: _togglePlay,
                        ),
                        SizedBox(width: 28.w),
                        _TransportButton(
                          icon: Icons.forward_10_rounded,
                          size: 26.sp,
                          onTap: () => _seekBy(const Duration(seconds: 10)),
                        ),
                      ],
                    ),

                    // Bottom bar: scrubber + time + mute
                    Padding(
                      padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 10.h),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2.5,
                              thumbShape: RoundSliderThumbShape(
                                enabledThumbRadius: 6.r,
                              ),
                              overlayShape: RoundSliderOverlayShape(
                                overlayRadius: 12.r,
                              ),
                              activeTrackColor: AppColors.brand,
                              inactiveTrackColor: Colors.white.withValues(
                                alpha: 0.25,
                              ),
                              thumbColor: AppColors.brand,
                              overlayColor: AppColors.brand.withValues(
                                alpha: 0.2,
                              ),
                            ),
                            child: Slider(
                              min: 0,
                              max: duration.inMilliseconds.toDouble() > 0
                                  ? duration.inMilliseconds.toDouble()
                                  : 1,
                              value: position.inMilliseconds
                                  .clamp(0, duration.inMilliseconds)
                                  .toDouble(),
                              onChanged: (v) {
                                controller.seekTo(
                                  Duration(milliseconds: v.round()),
                                );
                                _scheduleHide();
                              },
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                _formatDuration(position),
                                style: GoogleFonts.outfit(
                                  fontSize: 11.sp,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatDuration(duration),
                                style: GoogleFonts.outfit(
                                  fontSize: 11.sp,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                              SizedBox(width: 12.w),
                              InkWell(
                                onTap: _toggleMute,
                                borderRadius: BorderRadius.circular(16.r),
                                child: Padding(
                                  padding: EdgeInsets.all(4.r),
                                  child: AppIcon(
                                    isMuted
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    size: 18.sp,
                                    color: Colors.white,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportButton extends StatelessWidget {
  final IconData icon;
  final double size;
  final bool large;
  final VoidCallback onTap;

  const _TransportButton({
    required this.icon,
    required this.size,
    required this.onTap,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final boxSize = (large ? 56 : 40).w;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30.r),
      child: Container(
        width: boxSize,
        height: boxSize,
        decoration: BoxDecoration(
          color: large
              ? Colors.white.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: AppIcon(
          icon,
          size: size,
          color: large ? AppColors.brand : Colors.white,
        ),
      ),
    );
  }
}

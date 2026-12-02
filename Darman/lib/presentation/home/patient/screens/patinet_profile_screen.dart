import 'dart:io';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/profile.dart';
import 'package:darmaan/presentation/home/account/account_screen.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_appointment_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/widgets/app_icon.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:darmaan/widgets/app_shimmer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({
    super.key,
    required this.onLogout,
    required this.isLoggingOut,
    required this.onBack,
    this.refreshToken = 0,
  });

  final Future<void> Function() onLogout;
  final bool isLoggingOut;
  final VoidCallback onBack;
  final int refreshToken;

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  final PatientRepository _repository = PatientRepository();
  UserModel? _patient;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PatientProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final patient = await _repository.getPatientProfile();
      if (!mounted) return;
      setState(() {
        _patient = patient;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = AppErrorMessage.from(error);
        _loading = false;
      });
    }
  }

  Future<void> _edit() async {
    final patient = _patient;
    if (patient == null) return;
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) =>
          _EditPatientSheet(patient: patient, repository: _repository),
    );
    if (updated == true) await _load();
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PatientAppointmentHistoryScreen(),
      ),
    );
  }

  void _openAccount() {
    final patient = _patient;
    if (patient == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccountScreen(
          user: patient,
          onLogout: widget.onLogout,
          isLoggingOut: widget.isLoggingOut,
        ),
      ),
    );
  }

  Future<void> _openWhatsAppSupport() async {
    const phoneNumber = '923335540708';
    final messenger = ScaffoldMessenger.of(context);
    try {
      final opened = await launchUrl(
        Uri.parse('https://wa.me/$phoneNumber'),
        mode: LaunchMode.externalApplication,
      );
      if (opened) return;
    } catch (_) {}
    if (mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Unable to open WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _profile)),
  );

  Widget _profile(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      body: Column(
        children: [
          V2AccountBar(
            title: strings['profile'],
            backLabel: strings['back'],
            onBack: widget.onBack,
          ),
          Expanded(
            child: _loading
                ? const _ProfileLoading()
                : _error != null
                ? _ProfileError(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    color: V2Colors.brand,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                      children: [
                        _header(_patient!, strings),
                        const SizedBox(height: 30),
                        V2ProfileDestination(
                          title: strings['consultationHistory'],
                          description: strings['historyDescription'],
                          icon: const V2Artwork('profile_history', width: 21),
                          onTap: _openHistory,
                        ),
                        V2ProfileDestination(
                          title: strings['accountSettings'],
                          description: strings['accountDescription'],
                          icon: const V2Artwork('profile_settings', width: 21),
                          onTap: _openAccount,
                        ),
                        V2ProfileDestination(
                          title: strings['customerSupport'],
                          description: strings['supportDescription'],
                          icon: const V2Artwork('profile_support', width: 21),
                          onTap: _openWhatsAppSupport,
                          divider: V2LocaleHost.of(context) != null,
                        ),
                        if (V2LocaleHost.of(context) case final preference?)
                          V2ProfileDestination(
                            title: strings['appLanguage'],
                            description:
                                v2DisplayLanguageNames[preference
                                    .value
                                    .languageCode]!,
                            icon: const V2Artwork(
                              'profile_settings',
                              width: 21,
                            ),
                            onTap: () => showV2AppLanguagePicker(context),
                            divider: false,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(UserModel patient, V2Strings strings) {
    final photo = patient.profileImage?.trim();
    final phone = patient.phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
    final maskedPhone = phone.length > 4
        ? '••••••• ${phone.substring(phone.length - 4)}'
        : phone;
    final initial =
        patient.name.trim().characters.firstOrNull?.toUpperCase() ?? '—';
    return V2Tap(
      label: strings['editPersonalDetails'],
      onTap: _edit,
      radius: 22,
      child: Container(
        constraints: const BoxConstraints(minHeight: 110),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 15, 14),
        decoration: BoxDecoration(
          color: V2Colors.neutral,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            if (photo != null && photo.isNotEmpty)
              V2Tap(
                label: strings['profilePhoto'],
                onTap: () => _showProfilePhoto(photo),
                child: V2Avatar(
                  diameter: 62,
                  image: CachedNetworkImageProvider(photo),
                ),
              )
            else
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: V2Colors.paleBlue,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: v2Type(
                    28,
                    35,
                    weight: FontWeight.w500,
                    tracking: -4,
                    percent: true,
                    color: V2Colors.brand,
                  ),
                ),
              ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    patient.name,
                    style: v2Type(
                      24,
                      30,
                      weight: FontWeight.w500,
                      tracking: -4,
                      percent: true,
                    ),
                  ),
                  if (maskedPhone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            maskedPhone,
                            textDirection: TextDirection.ltr,
                            style: v2Type(
                              14,
                              20,
                              tracking: -.6499999761581421,
                              percent: true,
                              color: V2Colors.ink.withValues(alpha: .69),
                            ),
                          ),
                        ),
                        if (patient.isPhoneVerified) ...[
                          const SizedBox(width: 6),
                          const V2Artwork('profile_verified', width: 15),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: V2Colors.surface,
                shape: BoxShape.circle,
              ),
              child: const V2Artwork('profile_edit', width: 21),
            ),
          ],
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
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    progressIndicatorBuilder: (_, __, ___) => const SizedBox(
                      width: 220,
                      height: 220,
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                    errorWidget: (_, _, _) => const SizedBox(
                      width: 240,
                      height: 240,
                      child: Center(
                        child: AppIcon(
                          Icons.broken_image_outlined,
                          size: 44,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.55),
                  foregroundColor: Colors.white,
                ),
                icon: const AppIcon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A compact verified-phone chip shown in the profile header.
class _ProfileLoading extends StatelessWidget {
  const _ProfileLoading();

  @override
  Widget build(BuildContext context) {
    Widget block({double height = 16, double width = double.infinity}) {
      return Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: const Color(0xFFEDEFF2),
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    return AppShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: Color(0xFFEDEFF2),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      block(height: 15, width: 140),
                      const SizedBox(height: 8),
                      block(height: 12, width: 100),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditPatientSheet extends StatefulWidget {
  const _EditPatientSheet({required this.patient, required this.repository});
  final UserModel patient;
  final PatientRepository repository;

  @override
  State<_EditPatientSheet> createState() => _EditPatientSheetState();
}

class _EditPatientSheetState extends State<_EditPatientSheet> {
  late final TextEditingController _name;
  String? _gender;
  DateTime? _dateOfBirth;
  File? _croppedPhoto;
  bool _saving = false;
  bool _cropping = false;

  static const _genders = ['Male', 'Female'];

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.patient.name);
    _gender = widget.patient.gender;
    _dateOfBirth = widget.patient.dateOfBirth;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.repository.updatePatientProfile(
        name: _name.text,
        phone: widget.patient.phone,
        gender: _gender,
        dateOfBirth: _dateOfBirth,
        profilePhoto: _croppedPhoto,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppErrorMessage.from(error)),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFB42318),
        ),
      );
      setState(() => _saving = false);
    }
  }

  Future<void> _pickAndCropPhoto() async {
    if (_cropping || _saving) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null || !mounted) return;
    setState(() => _cropping = true);
    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 82,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop profile photo',
            toolbarColor: AppColors.brand,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: 'Crop profile photo',
            aspectRatioLockEnabled: true,
            cropStyle: CropStyle.circle,
          ),
        ],
      );
      if (cropped != null && mounted) {
        setState(() => _croppedPhoto = File(cropped.path));
      }
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.outfit(
        fontSize: 13,
        color: AppColors.textSecondary,
      ),
      prefixIcon: AppIcon(icon, size: 19, color: AppColors.textSecondary),
      filled: true,
      fillColor: const Color(0xFFF6F7F9),
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.brand, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8DBDF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Edit personal details',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.3,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Keep your information accurate and up to date.',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: GestureDetector(
                  onTap: _pickAndCropPhoto,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFE1E4E8)),
                        ),
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: const Color(0xFFF1F3F5),
                          backgroundImage: _croppedPhoto != null
                              ? FileImage(_croppedPhoto!)
                              : widget.patient.profileImage
                                        ?.trim()
                                        .isNotEmpty ==
                                    true
                              ? CachedNetworkImageProvider(
                                  widget.patient.profileImage!,
                                )
                              : null,
                          child: _cropping
                              ? const CircularProgressIndicator(strokeWidth: 2)
                              : (_croppedPhoto == null &&
                                    widget.patient.profileImage
                                            ?.trim()
                                            .isNotEmpty !=
                                        true)
                              ? AppIcon(
                                  Icons.person_rounded,
                                  size: 34,
                                  color: AppColors.textSecondary,
                                )
                              : null,
                        ),
                      ),
                      Positioned(
                        right: -3,
                        bottom: 1,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const AppIcon(
                            Icons.photo_camera_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              const SizedBox(height: 14),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.outfit(fontSize: 14, color: Colors.black),
                decoration: _decoration(
                  'Full name',
                  Icons.person_outline_rounded,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Gender',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: _genders.map((value) {
                  final selected = _gender == value;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: value == _genders.last ? 0 : 8,
                      ),
                      child: GestureDetector(
                        onTap: () => setState(() => _gender = value),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.brand.withValues(alpha: 0.1)
                                : const Color(0xFFF6F7F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            value,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: selected
                                  ? AppColors.brand
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final picked = await showDatePicker(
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
                    initialDate: _dateOfBirth ?? DateTime(2000),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null && mounted) {
                    setState(() => _dateOfBirth = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F7F9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      AppIcon(
                        Icons.cake_outlined,
                        size: 19,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _dateOfBirth == null
                            ? 'Date of birth'
                            : DateFormat('dd MMM yyyy').format(_dateOfBirth!),
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          color: _dateOfBirth == null
                              ? AppColors.textSecondary
                              : Colors.black,
                        ),
                      ),
                      const Spacer(),
                      AppIcon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppColors.textSecondary.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    backgroundColor: const Color(0xFFF2F4F6),
                    disabledBackgroundColor: AppColors.brand.withValues(
                      alpha: 0.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Save changes',
                          style: GoogleFonts.outfit(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F4F7),
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              Icons.person_off_outlined,
              size: 32,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Couldn\u2019t load your profile',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                elevation: 0,
                backgroundColor: AppColors.brand,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Try again',
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

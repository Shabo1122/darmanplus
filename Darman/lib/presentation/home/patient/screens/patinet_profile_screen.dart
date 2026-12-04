import 'package:darmaan/presentation/home/account/customer_support_screen.dart';
import 'dart:io';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/calendar.dart';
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

class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({
    super.key,
    required this.onLogout,
    required this.isLoggingOut,
    required this.onBack,
    this.refreshToken = 0,
    this.onProfileLoaded,
  });

  final Future<void> Function() onLogout;
  final bool isLoggingOut;
  final VoidCallback onBack;
  final int refreshToken;
  final ValueChanged<UserModel>? onProfileLoaded;

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  final PatientRepository _repository = PatientRepository();
  UserModel? _patient;
  bool _loading = true;
  String? _error;
  int _profileLoad = 0;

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
    final load = ++_profileLoad;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final patient = await _repository.getPatientProfile();
      if (!mounted || load != _profileLoad) return;
      setState(() {
        _patient = patient;
        _loading = false;
      });
      widget.onProfileLoaded?.call(patient);
    } catch (error) {
      if (!mounted || load != _profileLoad) return;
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
      barrierColor: V2Colors.portraitShade.withValues(alpha: .48),
      builder: (_) => V2Localized(
        child: V2Surface(
          child: _EditPatientSheet(patient: patient, repository: _repository),
        ),
      ),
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
                          onTap: () => CustomerSupportScreen.open(context),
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
                      21,
                      27,
                      weight: FontWeight.w500,
                      tracking: -2,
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
            V2IconAction(
              label: strings['editPersonalDetails'],
              extent: 48,
              visualSize: 44,
              fill: V2Colors.surface,
              onPressed: _edit,
              art: const V2Artwork('profile_edit', width: 21),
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
          content: Text(V2Strings.of(context)['profileSaveError']),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFB42318),
        ),
      );
      setState(() => _saving = false);
    }
  }

  Future<void> _pickAndCropPhoto() async {
    if (_cropping || _saving) return;
    final cropTitle = V2Strings.of(context)['cropProfilePhoto'];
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
            toolbarTitle: cropTitle,
            toolbarColor: AppColors.brand,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: cropTitle,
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

  Future<void> _selectBirthDate() async {
    final selected = await showV2DatePicker(
      context: context,
      purpose: V2CalendarPurpose.birthDate,
      initialDate: _dateOfBirth ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (selected != null && mounted) setState(() => _dateOfBirth = selected);
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final originalPhoto = widget.patient.profileImage?.trim();
    final ImageProvider? photo = _croppedPhoto != null
        ? FileImage(_croppedPhoto!)
        : originalPhoto == null || originalPhoto.isEmpty
        ? null
        : CachedNetworkImageProvider(originalPhoto);
    final editable = !_saving && !_cropping;
    final date = _dateOfBirth;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: V2Colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 10, bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: const Color(0xffd8dbdf),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        strings['editPersonalDetails'],
                        style: v2Type(
                          19,
                          28,
                          weight: FontWeight.w500,
                          tracking: -.3,
                        ),
                      ),
                      Text(
                        strings['editProfileDetail'],
                        style: v2Type(
                          12.5,
                          18,
                          tracking: .25,
                          color: V2Colors.secondaryInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: V2Tap(
                    label: strings['changePhoto'],
                    onTap: editable ? _pickAndCropPhoto : null,
                    child: SizedBox.square(
                      dimension: 92,
                      child: Stack(
                        children: [
                          Center(child: V2Avatar(diameter: 84, image: photo)),
                          if (_cropping)
                            const Center(child: CircularProgressIndicator()),
                          PositionedDirectional(
                            end: 0,
                            bottom: 1,
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: V2Colors.brand,
                              ),
                              child: const SizedBox.square(
                                dimension: 30,
                                child: Center(
                                  child: V2Artwork(
                                    'profile_photo_camera',
                                    width: 15,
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
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      V2OnboardingInput(
                        label: strings['fullName'],
                        hint: strings['fullName'],
                        controller: _name,
                        enabled: editable,
                        labelGap: 9,
                      ),
                      const SizedBox(height: 24),
                      Text(strings['gender'], style: _fieldLabel),
                      const SizedBox(height: 9),
                      Row(
                        spacing: 9,
                        children: [
                          for (final (value, key) in const [
                            ('Male', 'male'),
                            ('Female', 'female'),
                          ])
                            Expanded(
                              child: _genderChoice(
                                strings[key],
                                value,
                                editable,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 23),
                      Text(strings['dateOfBirth'], style: _fieldLabel),
                      const SizedBox(height: 9),
                      V2Tap(
                        label: strings['dateOfBirth'],
                        radius: 15,
                        onTap: editable ? _selectBirthDate : null,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 54),
                          alignment: AlignmentDirectional.centerStart,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: V2Colors.neutral,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            date == null
                                ? strings['dateOfBirth']
                                : DateFormat('d MMM yyyy', locale).format(date),
                            style: v2Type(
                              16,
                              22,
                              tracking: -.65,
                              percent: true,
                              color: date == null
                                  ? V2Colors.secondaryInk
                                  : V2Colors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 43),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 39),
                  child: _saving
                      ? const SizedBox(
                          height: 50,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : V2PrimaryButton(
                          label: strings['saveChanges'],
                          tracking: -2.6,
                          onPressed: editable ? _save : null,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _genderChoice(String label, String value, bool editable) {
    final selected = _gender?.trim().toLowerCase() == value.toLowerCase();
    return V2Tap(
      label: label,
      selected: selected,
      radius: 15,
      onTap: editable ? () => setState(() => _gender = value) : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? V2Colors.paleBlue : V2Colors.neutral,
          borderRadius: BorderRadius.circular(15),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: v2Type(
            15,
            20,
            weight: FontWeight.w500,
            tracking: -2.6,
            percent: true,
            color: selected ? V2Colors.brand : V2Colors.ink,
          ),
        ),
      ),
    );
  }
}

final _fieldLabel = v2Type(
  14,
  19,
  weight: FontWeight.w500,
  tracking: -2.6,
  percent: true,
);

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

import 'dart:io';

import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/core/utils/auth_navigator.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:darmaan/widgets/auth_customer_care_button.dart';

class PatientProfileSetupScreen extends StatefulWidget {
  const PatientProfileSetupScreen({super.key, this.openStore = false});
  final bool openStore;

  @override
  State<PatientProfileSetupScreen> createState() =>
      _PatientProfileSetupScreenState();
}

class _PatientProfileSetupScreenState extends State<PatientProfileSetupScreen> {
  final PatientRepository _repository = PatientRepository();
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  File? _photo;
  String? _existingPhotoUrl;
  String? _gender;
  bool _pickingPhoto = false;
  bool _saving = false;
  String? _nameError;
  String? _photoError;
  String? _genderError;

  bool get _isValid =>
      _nameController.text.trim().length >= 2 &&
      (_photo != null || _existingPhotoUrl?.trim().isNotEmpty == true) &&
      _gender != null;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() {
      if (!mounted) return;
      setState(() {
        if (_nameController.text.trim().length >= 2) _nameError = null;
      });
    });
    _loadExistingProfile();
  }

  Future<void> _loadExistingProfile() async {
    try {
      final patient = await _repository.getPatientProfile();
      if (!mounted) return;
      setState(() {
        if (patient.name.trim().toLowerCase() != 'user') {
          _nameController.text = patient.name.trim();
        }
        final savedGender = patient.gender?.trim();
        _gender = savedGender == null || savedGender.isEmpty
            ? null
            : '${savedGender[0].toUpperCase()}'
                  '${savedGender.substring(1).toLowerCase()}';
        _existingPhotoUrl = patient.profileImage;
      });
    } catch (_) {
      // A new patient starts with an intentionally empty form.
    }
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto || _saving) return;
    setState(() {
      _pickingPhoto = true;
      _photoError = null;
    });
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (picked == null) return;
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
        setState(() => _photo = File(cropped.path));
      }
    } catch (error) {
      if (mounted) _showError(AppErrorMessage.from(error));
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    setState(() {
      _nameError = name.length < 2 ? 'Enter your full name' : null;
      _photoError =
          _photo == null && _existingPhotoUrl?.trim().isNotEmpty != true
          ? 'Add a profile photo'
          : null;
      _genderError = _gender == null ? 'Select your gender' : null;
    });
    if (!_isValid) return;

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final authUser = Supabase.instance.client.auth.currentUser;
      final verifiedPhone =
          (authUser?.phone ??
                  authUser?.userMetadata?['verified_phone']?.toString())
              ?.trim();
      await _repository.updatePatientProfile(
        name: name,
        phone: verifiedPhone,
        gender: _gender,
        profilePhoto: _photo,
      );
      if (!mounted) return;
      await AuthNavigator.goToCorrectScreen(
        context,
        openStore: widget.openStore,
      );
    } catch (error) {
      if (!mounted) return;
      _showError(AppErrorMessage.from(error));
      setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF20252B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _buildSetup)),
  );

  Widget _buildSetup(BuildContext context) {
    final strings = V2Strings.of(context);
    final existingPhoto = _existingPhotoUrl?.trim();
    final image = _photo != null
        ? FileImage(_photo!) as ImageProvider
        : existingPhoto == null || existingPhoto.isEmpty
        ? null
        : NetworkImage(existingPhoto);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: V2Colors.surface,
        floatingActionButton: const AuthCustomerCareButton(),
        floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: V2SheetSurface(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      V2AuthSheetHeading(
                        title: strings['completeProfile'],
                        closeLabel: strings['dismiss'],
                        onClose: null,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            V2OnboardingAction(
                              title:
                                  strings[image == null
                                      ? 'addPhoto'
                                      : 'changePhoto'],
                              detail: strings['photoRequired'],
                              leading: V2Avatar(
                                diameter: 45,
                                image: image,
                                background: V2Colors.surface,
                                fallback: const V2Artwork('profile', width: 20),
                              ),
                              onTap: _saving || _pickingPhoto
                                  ? null
                                  : _pickPhoto,
                            ),
                            if (_photoError != null)
                              V2FormError(strings['photoRequired']),
                            const SizedBox(height: 23),
                            V2OnboardingInput(
                              label: strings['fullName'],
                              hint: strings['enterFullName'],
                              controller: _nameController,
                              focusNode: _nameFocus,
                              enabled: !_saving,
                              error: _nameError == null
                                  ? null
                                  : strings['enterFullName'],
                            ),
                            const SizedBox(height: 17),
                            Text(
                              strings['gender'],
                              style: v2Type(
                                14,
                                19,
                                weight: FontWeight.w500,
                                tracking: -2.5999999046325684,
                                percent: true,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Row(
                              spacing: 9,
                              children: [
                                for (final (value, label) in [
                                  ('Male', strings['male']),
                                  ('Female', strings['female']),
                                ])
                                  Expanded(
                                    child: V2Tap(
                                      label: label,
                                      selected: _gender == value,
                                      radius: 15,
                                      onTap: _saving
                                          ? null
                                          : () => setState(() {
                                              _gender = value;
                                              _genderError = null;
                                            }),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 52,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _gender == value
                                              ? V2Colors.paleBlue
                                              : V2Colors.neutral,
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 7,
                                        ),
                                        child: Row(
                                          children: [
                                            const SizedBox(width: 20),
                                            Expanded(
                                              child: Text(
                                                label,
                                                textAlign: TextAlign.center,
                                                style: v2Type(
                                                  16,
                                                  22,
                                                  weight: FontWeight.w500,
                                                  tracking: -2.5999999046325684,
                                                  percent: true,
                                                ),
                                              ),
                                            ),
                                            if (_gender == value)
                                              const V2Artwork(
                                                'onboarding_gender_check',
                                                width: 20,
                                              )
                                            else
                                              const SizedBox(width: 20),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (_genderError != null)
                              V2FormError(strings['chooseGender']),
                            const SizedBox(height: 33),
                            if (_saving)
                              const SizedBox(
                                height: 50,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              V2PrimaryButton(
                                label: strings['saveContinue'],
                                onPressed: _save,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

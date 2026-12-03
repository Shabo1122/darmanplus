import 'dart:io';

import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/presentation/auth/repository/register/doctor_repository.dart';
import 'package:darmaan/presentation/auth/screens/register/doctor_verification_screen.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_spoken_languages_repository.dart';
import 'package:darmaan/presentation/home/doctor/widgets/doctor_spoken_languages.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:darmaan/widgets/auth_customer_care_button.dart';

class DoctorDocumentScreen extends StatefulWidget {
  const DoctorDocumentScreen({super.key});

  @override
  State<DoctorDocumentScreen> createState() => _DoctorDocumentScreenState();
}

class _DoctorDocumentScreenState extends State<DoctorDocumentScreen> {
  final DoctorRepository _doctorRepository = DoctorRepository();
  final _spokenLanguages = DoctorSpokenLanguagesRepository();
  final _languageSelection = <String>{};
  bool _languagesTouched = false;
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  bool isSubmitting = false;
  bool _isPickingPhoto = false;

  List<XFile> doctorDocuments = [];
  File? _profilePhoto;
  String? _nameError;
  String? _photoError;

  bool get hasDocument => doctorDocuments.isNotEmpty;
  bool get _hasPersonalDetails =>
      _nameController.text.trim().length >= 2 && _profilePhoto != null;
  bool get _canSubmit =>
      _hasPersonalDetails &&
      hasDocument &&
      _languageSelection.isNotEmpty &&
      !isSubmitting;

  static const XTypeGroup _pdfTypeGroup = XTypeGroup(
    label: 'PDF',
    extensions: ['pdf'],
    uniformTypeIdentifiers: ['com.adobe.pdf'], // iOS
  );

  @override
  void initState() {
    super.initState();
    _restoreSpokenLanguages();
    _nameController.addListener(() {
      if (!mounted) return;
      setState(() {
        if (_nameController.text.trim().length >= 2) _nameError = null;
      });
    });
  }

  Future<void> _restoreSpokenLanguages() async {
    try {
      final saved = await _spokenLanguages.load();
      if (mounted && !_languagesTouched && !isSubmitting) {
        setState(() => _languageSelection.addAll(saved));
      }
    } catch (_) {
      // An account can start with an empty selection and choose it here.
    }
  }

  Future<void> _pickProfilePhoto() async {
    if (_isPickingPhoto || isSubmitting) return;
    setState(() {
      _isPickingPhoto = true;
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
        setState(() => _profilePhoto = File(cropped.path));
      }
    } catch (error) {
      if (mounted) {
        _showSnack(
          'Could not select profile photo: ${AppErrorMessage.from(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  Future<void> _pickDocument() async {
    if (isSubmitting) return;

    try {
      final result = await openFiles(acceptedTypeGroups: [_pdfTypeGroup]);

      if (mounted && result.isNotEmpty) {
        setState(() => doctorDocuments = result);
      }
    } catch (e) {
      if (!mounted) return;

      _showSnack(
        AppErrorMessage.from(
          e,
          fallback: 'Could not select document. Please try again.',
        ),
      );
    }
  }

  void _removeDocument(int index) {
    if (isSubmitting) return;

    setState(() {
      doctorDocuments.removeAt(index);
    });
  }

  Future<void> _submitDocuments() async {
    if (isSubmitting) return;

    final name = _nameController.text.trim();
    setState(() {
      _nameError = name.length < 2 ? 'Enter your full name' : null;
      _photoError = _profilePhoto == null ? 'Add a clear profile photo' : null;
    });
    if (!_hasPersonalDetails ||
        doctorDocuments.isEmpty ||
        _languageSelection.isEmpty) {
      if (doctorDocuments.isEmpty) {
        _showSnack('Please upload at least one verification document.');
      }
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      isSubmitting = true;
    });

    try {
      // Save the required preference before upload so preference errors
      // do not leave a partially submitted document batch.
      await _spokenLanguages.save(_languageSelection);
      await _doctorRepository.submitDoctorDocuments(
        doctorDocuments,
        name: name,
        profilePhoto: _profilePhoto!,
      );

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const DoctorVerificationPendingScreen(
            showSubmissionReceipt: true,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSubmitting = false;
      });

      _showSnack(AppErrorMessage.from(e));
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black87,
        margin: EdgeInsets.all(16.r),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        content: Text(message, style: GoogleFonts.outfit()),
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
    child: V2Surface(child: Builder(builder: _buildForm)),
  );

  Widget _buildForm(BuildContext context) {
    final strings = V2Strings.of(context);
    return Scaffold(
      backgroundColor: V2Colors.surface,
      floatingActionButton: const AuthCustomerCareButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: V2AccountBar(
                    title: strings['profile'],
                    backLabel: strings['back'],
                    onBack: () {},
                  ),
                ),
              ),
            ),
            ColoredBox(color: V2AuthSheet.scrim),
            Align(
              alignment: Alignment.bottomCenter,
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
                          title: strings['verifyProfile'],
                          closeLabel: strings['dismiss'],
                          onClose: Navigator.canPop(context) && !isSubmitting
                              ? () => Navigator.pop(context)
                              : null,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                strings['verifyProfileDetail'],
                                style: v2Type(
                                  15,
                                  21,
                                  tracking: -1,
                                  percent: true,
                                  color: V2Colors.ink.withValues(alpha: .69),
                                ),
                              ),
                              const SizedBox(height: 16),
                              V2OnboardingInput(
                                label: strings['fullName'],
                                hint: strings['enterFullName'],
                                controller: _nameController,
                                focusNode: _nameFocus,
                                enabled: !isSubmitting,
                                error: _nameError == null
                                    ? null
                                    : strings['enterFullName'],
                              ),
                              const SizedBox(height: 20),
                              V2OnboardingAction(
                                title:
                                    strings[_profilePhoto == null
                                        ? 'addPhoto'
                                        : 'changePhoto'],
                                leading: V2Avatar(
                                  diameter: 45,
                                  image: _profilePhoto == null
                                      ? null
                                      : FileImage(_profilePhoto!),
                                  background: V2Colors.surface,
                                  fallback: const V2Artwork(
                                    'profile',
                                    width: 20,
                                  ),
                                ),
                                onTap: isSubmitting || _isPickingPhoto
                                    ? null
                                    : _pickProfilePhoto,
                              ),
                              if (_photoError != null)
                                V2FormError(strings['photoRequired']),
                              const SizedBox(height: 22),
                              DoctorSpokenLanguageChoices(
                                selection: _languageSelection,
                                onChange: isSubmitting
                                    ? null
                                    : (code) => setState(() {
                                        _languagesTouched = true;
                                        if (!_languageSelection.add(code))
                                          _languageSelection.remove(code);
                                      }),
                              ),
                              const SizedBox(height: 25),
                              V2OnboardingAction(
                                title:
                                    strings[hasDocument
                                        ? 'changeLicence'
                                        : 'uploadLicence'],
                                leading: const SizedBox.square(
                                  dimension: 27,
                                  child: Center(
                                    child: V2Artwork(
                                      'onboarding_upload',
                                      width: 22,
                                    ),
                                  ),
                                ),
                                onTap: isSubmitting ? null : _pickDocument,
                              ),
                              for (final (index, document)
                                  in doctorDocuments.indexed)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    document.name,
                                    style: v2Type(13, 18),
                                  ),
                                  trailing: V2IconAction(
                                    label: strings['removeDocument'],
                                    onPressed: isSubmitting
                                        ? null
                                        : () => _removeDocument(index),
                                    art: const V2Artwork(
                                      'auth_close',
                                      width: 20,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 28),
                              if (isSubmitting)
                                const SizedBox(
                                  height: 50,
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else
                                V2PrimaryButton(
                                  label: strings['submitVerification'],
                                  onPressed: _canSubmit
                                      ? _submitDocuments
                                      : null,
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
          ],
        ),
      ),
    );
  }
}

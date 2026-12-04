import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:darmaan/core/constants/specializations.dart';
import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/theme/app_colors.dart';
import 'package:darmaan/core/utils/app_error_message.dart';
import 'package:darmaan/design_v2/auth.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/money.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_profile_repository.dart';
import 'package:darmaan/presentation/home/doctor/widgets/doctor_spoken_languages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

class EditDoctorProfileScreen extends StatefulWidget {
  final UserModel currentUser;

  const EditDoctorProfileScreen({super.key, required this.currentUser});

  @override
  State<EditDoctorProfileScreen> createState() =>
      _EditDoctorProfileScreenState();
}

class _EditDoctorProfileScreenState extends State<EditDoctorProfileScreen> {
  final DoctorProfileRepository _repository = DoctorProfileRepository();

  late final TextEditingController _nameController;
  late final TextEditingController _persianNameController;
  late final TextEditingController _feeController;
  late final TextEditingController _experienceController;

  String? _gender;
  String? _specialization;
  final List<String> _selectedQualifications = [];
  late final List<DoctorSpecialization> _specializationOptions;

  File? _croppedPhoto;
  bool isSaving = false;
  bool isCropping = false;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.currentUser.name);
    _persianNameController = TextEditingController(
      text: widget.currentUser.persianName ?? '',
    );

    _feeController = TextEditingController(text: _initialFeeText());

    _experienceController = TextEditingController(
      text: widget.currentUser.experienceYears?.toString() ?? '',
    );

    final currentTitle = widget.currentUser.title?.trim();
    if (currentTitle != null && currentTitle.isNotEmpty) {
      _selectedQualifications.addAll(
        currentTitle
            .split(',')
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .take(2),
      );
    }

    _gender = widget.currentUser.gender;

    _specializationOptions = List<DoctorSpecialization>.from(
      kDoctorSpecializations,
    );

    final currentSpecialization = widget.currentUser.specialization?.trim();

    if (currentSpecialization != null && currentSpecialization.isNotEmpty) {
      _specialization = currentSpecialization;

      final specializationExists = _specializationOptions.any(
        (item) => item.name == currentSpecialization,
      );

      if (!specializationExists) {
        _specializationOptions.add(
          DoctorSpecialization(
            name: currentSpecialization,
            icon: Icons.medical_services_rounded,
          ),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fee = _feeController.text;
    final persian = V2LocaleHost.of(context)?.value.languageCode == 'fa';
    final localized = localizeAmountInput(
      normalizeDigits(fee).replaceAll('٫', '.'),
      persian: persian,
    );
    if (localized != fee) {
      _feeController.value = _feeController.value.copyWith(text: localized);
    }
  }

  String _initialFeeText() {
    final fee = widget.currentUser.consultationFee;
    if (fee == null || fee <= 0) return '';
    return fee % 1 == 0 ? fee.toStringAsFixed(0) : fee.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _persianNameController.dispose();
    _feeController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _pickAndCropPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null) return;

    setState(() {
      isCropping = true;
    });

    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressQuality: 82,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop photo',
            toolbarColor: AppColors.brand,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: 'Crop photo',
            aspectRatioLockEnabled: true,
            cropStyle: CropStyle.circle,
          ),
        ],
      );

      if (cropped != null) {
        setState(() {
          _croppedPhoto = File(cropped.path);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          isCropping = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (isSaving) return;
    final strings = V2Strings.forLocale(V2LocaleHost.of(context)?.value);

    if (_nameController.text.trim().isEmpty) {
      _showSnack(strings['doctorNameRequired']);
      return;
    }

    double? parsedFee;
    final feeText = _feeController.text.trim();
    if (feeText.isNotEmpty) {
      parsedFee = parseAmountInput(feeText);
      if (parsedFee == null || parsedFee <= 0) {
        _showSnack(strings['doctorFeeInvalid']);
        return;
      }
    }

    if (_selectedQualifications.isEmpty) {
      _showSnack(strings['doctorQualificationRequired']);
      return;
    }

    final experience = int.tryParse(
      normalizeDigits(_experienceController.text.trim()),
    );
    if (experience == null || experience < 1 || experience > 70) {
      _showSnack(strings['doctorExperienceInvalid']);
      return;
    }

    setState(() => isSaving = true);

    try {
      await _repository.updateProfile(
        name: _nameController.text,
        persianName:
            _persianNameController.text.trim() !=
                (widget.currentUser.persianName ?? '').trim()
            ? _persianNameController.text
            : null,
        specialization: _specialization,
        title: _selectedQualifications.join(', '),
        experienceYears: experience,
        gender: _gender,
        consultationFee: parsedFee,
        profilePhoto: _croppedPhoto,
      );

      if (!mounted) return;
      setState(() => isSaving = false);
      await _showProfileSavedDialog();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() => isSaving = false);
      _showSnack(AppErrorMessage.from(e));
    }
  }

  Future<void> _showProfileSavedDialog() {
    final strings = V2Strings.forLocale(V2LocaleHost.of(context)?.value);
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 48.w),
        child: Container(
          padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 14.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A0F172A),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48.r,
                height: 48.r,
                decoration: const BoxDecoration(
                  color: Color(0xFFEAF5FF),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: AppColors.brand,
                  size: 26.r,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                strings['doctorProfileUpdated'],
                textAlign: TextAlign.center,
                style: v2Type(
                  17,
                  23,
                  weight: FontWeight.w500,
                  color: const Color(0xFF111827),
                ),
              ),
              SizedBox(height: 5.h),
              Text(
                strings['doctorProfileUpdatedDetail'],
                textAlign: TextAlign.center,
                style: v2Type(12.5, 17, color: const Color(0xFF667085)),
              ),
              SizedBox(height: 16.h),
              SizedBox(
                width: double.infinity,
                height: 42.h,
                child: FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    strings['done'],
                    style: v2Type(14, 19, weight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
        content: Text(message, style: GoogleFonts.outfit(fontSize: 13.sp)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => V2Localized(
    child: V2Surface(child: Builder(builder: _build)),
  );

  Widget _build(BuildContext context) {
    final strings = V2Strings.of(context);
    final photo = widget.currentUser.profileImage?.trim();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            V2AccountBar(
              title: strings['doctorEditProfile'],
              backLabel: strings['back'],
              onBack: () {
                if (!isSaving) Navigator.maybePop(context);
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 24.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings['doctorEditDescription'],
                      style: v2Type(13, 18, color: AppColors.textSecondary),
                    ),

                    SizedBox(height: 24.h),

                    Center(
                      child: V2Tap(
                        label: strings['changeProfilePhoto'],
                        onTap: isCropping ? null : _pickAndCropPhoto,
                        child: Stack(
                          alignment: AlignmentDirectional.bottomEnd,
                          children: [
                            V2Avatar(
                              diameter: 92,
                              image: _croppedPhoto != null
                                  ? FileImage(_croppedPhoto!)
                                  : photo != null && photo.isNotEmpty
                                  ? CachedNetworkImageProvider(photo)
                                  : null,
                              fallback: const V2Artwork(
                                'profile',
                                width: 32,
                                tint: V2Colors.brand,
                              ),
                            ),
                            if (isCropping)
                              const Positioned.fill(
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              const V2Artwork(
                                'profile_photo_camera',
                                width: 31,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    _SectionCard(
                      children: [
                        _FieldLabel(strings['fullName'] + " *"),
                        SizedBox(height: 8.h),
                        _TextField(
                          controller: _nameController,
                          hint: strings['fullName'],
                        ),

                        SizedBox(height: 18.h),

                        if (widget.currentUser.supportsPersianDisplayName) ...[
                          _FieldLabel(strings['doctorPersianName']),
                          SizedBox(height: 8.h),
                          _TextField(
                            controller: _persianNameController,
                            hint: strings['doctorPersianNameHint'],
                            textDirection: TextDirection.rtl,
                          ),

                          SizedBox(height: 18.h),
                        ],

                        _FieldLabel(
                          usesPersian(context)
                              ? '${strings['doctorConsultationFee']} (${pkrCurrencyLabel(context)}) *'
                              : '${strings['doctorConsultationFee']} *',
                        ),
                        SizedBox(height: 8.h),
                        _TextField(
                          controller: _feeController,
                          hint: usesPersian(context) ? '۱۵۰۰' : '1500',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            LocalizedAmountInputFormatter(
                              persian: usesPersian(context),
                            ),
                          ],
                          prefixText: usesPersian(context) ? null : 'Rs. ',
                        ),

                        SizedBox(height: 18.h),

                        _FieldLabel(strings['doctorSpecialization'] + " *"),
                        SizedBox(height: 8.h),
                        _SpecializationDropdown(
                          value: _specialization,
                          options: _specializationOptions,
                          onChanged: (value) =>
                              setState(() => _specialization = value),
                        ),

                        SizedBox(height: 18.h),

                        _FieldLabel(strings['doctorQualifications'] + " *"),
                        SizedBox(height: 8.h),
                        _QualificationsPicker(
                          values: _selectedQualifications,
                          onChanged: (values) => setState(() {
                            _selectedQualifications
                              ..clear()
                              ..addAll(values.take(2));
                          }),
                        ),

                        SizedBox(height: 18.h),

                        _FieldLabel(strings['doctorExperienceYears'] + " *"),
                        SizedBox(height: 8.h),
                        _TextField(
                          controller: _experienceController,
                          hint: '5',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9٠-٩۰-۹]'),
                            ),
                            LengthLimitingTextInputFormatter(2),
                          ],
                        ),

                        SizedBox(height: 18.h),

                        _FieldLabel(strings['gender'] + " *"),
                        SizedBox(height: 8.h),
                        Row(
                          spacing: 10,
                          children: [
                            _GenderChip(
                              label: strings['male'],
                              isSelected: _gender == 'male',
                              onTap: () => setState(() => _gender = 'male'),
                            ),
                            _GenderChip(
                              label: strings['female'],
                              isSelected: _gender == 'female',
                              onTap: () => setState(() => _gender = 'female'),
                            ),
                          ],
                        ),
                      ],
                    ),

                    SizedBox(height: 14.h),

                    const _SectionCard(
                      children: [DoctorSpokenLanguagesEditor()],
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: isSaving
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    )
                  : V2PrimaryButton(
                      label: strings['saveChanges'],
                      onPressed: _save,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final List<Widget> children;

  const _SectionCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: V2Colors.surface,
        border: Border.all(color: V2Colors.neutral),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: v2Type(12.5, 17, weight: FontWeight.w500, color: V2Colors.ink),
    );
  }
}

class _QualificationsPicker extends StatelessWidget {
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  const _QualificationsPicker({required this.values, required this.onChanged});

  Future<void> _openPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: V2Localized(
          child: V2Surface(
            child: _QualificationsSearchSheet(
              selectedValues: values,
              preferIran: v2LanguageCode(context) == 'fa',
            ),
          ),
        ),
      ),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = values.isNotEmpty;
    return Material(
      color: V2Colors.field,
      borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
      child: InkWell(
        onTap: () => _openPicker(context),
        borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
        child: Container(
          constraints: BoxConstraints(minHeight: 52.h),
          padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 10.h),
          child: Row(
            children: [
              Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(
                  color: V2Colors.brand.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(9.r),
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  size: 18.sp,
                  color: V2Colors.brand,
                ),
              ),
              SizedBox(width: 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      hasValue
                          ? values.join(', ')
                          : V2Strings.of(context)['selectQualifications'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: v2Type(
                        13.5,
                        18,
                        color: hasValue ? V2Colors.ink : Colors.grey.shade400,
                      ),
                    ),
                    if (values.length > 1) ...[
                      SizedBox(height: 2.h),
                      Text(
                        V2Strings.of(context)['qualificationsCount']
                            .replaceFirst('{count}', values.length.toString()),
                        style: v2Type(10.5, 14, color: V2Colors.detail),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 21.sp,
                color: V2Colors.detail,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _pakistanQualifications = [
  'MBBS',
  'BDS',
  'DPT',
  'Pharm-D',
  'MD',
  'MS',
  'FCPS',
  'MCPS',
  'MRCP',
  'MRCS',
  'FRCS',
  'MPhil',
  'PhD',
  'MPH',
  'MSc',
  'MDEH',
];

// Shared abbreviations retain the same profile title in both lists.
const _iranQualifications = <String, ({String en, String fa})>{
  'MD': (en: 'Doctor of Medicine', fa: 'دکتری حرفه‌ای پزشکی (پزشکی عمومی)'),
  'DDS': (en: 'Doctor of Dental Surgery', fa: 'دکتری حرفه‌ای دندانپزشکی'),
  'DMD': (en: 'Doctor of Dental Medicine', fa: 'دکتری حرفه‌ای دندانپزشکی'),
  'Pharm-D': (en: 'Doctor of Pharmacy', fa: 'دکتری حرفه‌ای داروسازی'),
  'Specialty Certificate': (en: 'Clinical specialty', fa: 'گواهینامه تخصصی'),
  'Specialty Board': (
    en: 'Specialty board certificate',
    fa: 'دانشنامه تخصصی (بورد تخصصی)',
  ),
  'Subspecialty Certificate': (
    en: 'Clinical subspecialty',
    fa: 'دانشنامه فوق‌تخصصی',
  ),
  'Fellowship': (en: 'Clinical fellowship', fa: 'فلوشیپ بالینی'),
  'PhD': (en: 'Doctor of Philosophy', fa: 'دکتری تخصصی'),
  'MPH': (en: 'Master of Public Health', fa: 'کارشناسی ارشد بهداشت عمومی'),
  'MSc': (en: 'Master of Science', fa: 'کارشناسی ارشد'),
  'BSc': (en: 'Bachelor of Science', fa: 'کارشناسی'),
};

class _QualificationsSearchSheet extends StatefulWidget {
  final List<String> selectedValues;
  final bool preferIran;

  const _QualificationsSearchSheet({
    required this.selectedValues,
    required this.preferIran,
  });

  @override
  State<_QualificationsSearchSheet> createState() =>
      _QualificationsSearchSheetState();
}

class _QualificationsSearchSheetState
    extends State<_QualificationsSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  late final Set<String> _selected;
  late final List<String> _customValues;
  late bool _showIran;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selected = {...widget.selectedValues};
    _customValues = widget.selectedValues
        .where(
          (value) =>
              !_pakistanQualifications.contains(value) &&
              !_iranQualifications.containsKey(value),
        )
        .toList();
    _showIran =
        widget.preferIran ||
        widget.selectedValues.any(
          (value) =>
              _iranQualifications.containsKey(value) &&
              !_pakistanQualifications.contains(value),
        );
  }

  String _normalize(String value) => value
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp(r'[\s.\-\u200c\u200d]'), '');

  List<String> get _filteredOptions {
    final iranOptions = _iranQualifications.keys;
    final primary = _showIran ? iranOptions : _pakistanQualifications;
    final query = _normalize(_query);
    if (query.isEmpty) return [...primary, ..._customValues];
    return {
      ...primary,
      ...(_showIran ? _pakistanQualifications : iranOptions),
      ..._customValues,
    }.where((option) {
      final iran = _iranQualifications[option];
      return _normalize(option).contains(query) ||
          (iran != null &&
              (_normalize(iran.en).contains(query) ||
                  _normalize(iran.fa).contains(query)));
    }).toList();
  }

  bool get _canAddCustom {
    final query = _normalize(_query);
    return query.length >= 2 &&
        ![
          ..._pakistanQualifications,
          ..._iranQualifications.keys,
          ..._customValues,
        ].any((option) => _normalize(option) == query) &&
        !_iranQualifications.values.any(
          (name) =>
              _normalize(name.en) == query || _normalize(name.fa) == query,
        );
  }

  void _toggle(String qualification) {
    if (_selected.contains(qualification)) {
      setState(() => _selected.remove(qualification));
      return;
    }
    if (_selected.length >= 2) {
      _showLimitMessage();
      return;
    }
    setState(() {
      _selected.add(qualification);
    });
  }

  void _addCustom() {
    final qualification = _query.trim();
    if (!_canAddCustom) return;
    if (_selected.length >= 2) {
      _showLimitMessage();
      return;
    }
    setState(() {
      _customValues.add(qualification);
      _selected.add(qualification);
      _searchController.clear();
      _query = '';
    });
  }

  void _showLimitMessage() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            V2Strings.of(context)['qualificationsLimit'],
            style: v2Type(14, 19),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF20252B),
        ),
      );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredOptions;
    final strings = V2Strings.of(context);
    final persian = v2LanguageCode(context) == 'fa';
    return FractionallySizedBox(
      heightFactor: .82,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
        ),
        child: Column(
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 42.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: const Color(0xFFD7DCE3),
                borderRadius: BorderRadius.circular(20.r),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          V2Strings.of(context)['selectQualifications'],
                          style: v2Type(
                            20,
                            27,
                            weight: FontWeight.w500,
                            color: V2Colors.ink,
                          ),
                        ),
                      ),
                      if (_selected.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 9.w,
                            vertical: 4.h,
                          ),
                          decoration: BoxDecoration(
                            color: V2Colors.brand.withValues(alpha: .09),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            V2Strings.of(
                              context,
                            )['qualificationsCount'].replaceFirst(
                              '{count}',
                              _selected.length.toString(),
                            ),
                            style: v2Type(
                              11,
                              15,
                              weight: FontWeight.w500,
                              color: V2Colors.brand,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    V2Strings.of(context)['qualificationsLimit'],
                    style: v2Type(12.5, 17, color: V2Colors.detail),
                  ),
                  SizedBox(height: 15.h),
                  TextField(
                    controller: _searchController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (value) => setState(() => _query = value),
                    style: v2Type(14, 19, color: V2Colors.ink),
                    decoration: InputDecoration(
                      hintText: V2Strings.of(context)['qualificationsSearch'],
                      hintStyle: v2Type(14, 19, color: V2Colors.detail),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: V2Colors.detail,
                        size: 21.sp,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                size: 19.sp,
                                color: V2Colors.detail,
                              ),
                            ),
                      filled: true,
                      fillColor: V2Colors.field,
                      contentPadding: EdgeInsets.symmetric(vertical: 14.h),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14.r),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14.r),
                        borderSide: const BorderSide(
                          color: V2Colors.brand,
                          width: 1.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 12.h),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(6.w, 0, 6.w, 8.h),
                    child: Wrap(
                      spacing: 8.w,
                      children: [
                        _countryChip(
                          strings['qualificationsPakistan'],
                          iran: false,
                        ),
                        _countryChip(strings['qualificationsIran'], iran: true),
                      ],
                    ),
                  ),
                  ...results.map((qualification) {
                    final iran = _iranQualifications[qualification];
                    final showDescription =
                        _showIran ||
                        _query.trim().isNotEmpty ||
                        !_pakistanQualifications.contains(qualification);
                    return _qualificationTile(
                      label: qualification,
                      description: iran == null || !showDescription
                          ? null
                          : (persian ? iran.fa : iran.en),
                      selected: _selected.contains(qualification),
                      icon: Icons.school_outlined,
                      onTap: () => _toggle(qualification),
                    );
                  }),
                  if (_canAddCustom)
                    _qualificationTile(
                      label: V2Strings.of(context)['qualificationAdd']
                          .replaceFirst('{qualification}', _query.trim()),
                      selected: false,
                      icon: Icons.add_rounded,
                      onTap: _addCustom,
                    ),
                  if (results.isEmpty && !_canAddCustom)
                    Padding(
                      padding: EdgeInsets.only(top: 50.h),
                      child: Center(
                        child: Text(
                          V2Strings.of(context)['qualificationEmpty'],
                          style: v2Type(14, 19, color: V2Colors.detail),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 16.h),
              decoration: const BoxDecoration(color: Colors.white),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  height: 50.h,
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.pop(context, _selected.toList()),
                    style: FilledButton.styleFrom(
                      elevation: 0,
                      backgroundColor: V2Colors.brand,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: Text(
                      _selected.isEmpty
                          ? V2Strings.of(context)['selectQualifications']
                          : V2Strings.of(context)['done'],
                      style: v2Type(14, 19, weight: FontWeight.w500),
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

  Widget _countryChip(String label, {required bool iran}) {
    final selected = _showIran == iran;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _showIran = iran),
      showCheckmark: false,
      side: BorderSide.none,
      backgroundColor: V2Colors.field,
      selectedColor: V2Colors.brand.withValues(alpha: .09),
      shape: const StadiumBorder(),
      labelStyle: v2Type(
        13,
        18,
        weight: FontWeight.w500,
        color: selected ? V2Colors.brand : V2Colors.ink,
      ),
    );
  }

  Widget _qualificationTile({
    required String label,
    String? description,
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 3.h),
      child: Material(
        color: selected
            ? V2Colors.brand.withValues(alpha: .08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
            child: Row(
              children: [
                Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: V2Colors.brand.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(icon, size: 18.sp, color: V2Colors.brand),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: v2Type(
                          13.5,
                          18,
                          weight: selected ? FontWeight.w500 : FontWeight.w400,
                          color: V2Colors.ink,
                        ),
                      ),
                      if (description != null)
                        Text(
                          description,
                          style: v2Type(12, 16, color: V2Colors.detail),
                        ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20.sp,
                  color: selected ? V2Colors.brand : const Color(0xFFCBD2DC),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecializationDropdown extends StatelessWidget {
  final String? value;
  final List<DoctorSpecialization> options;
  final ValueChanged<String?> onChanged;

  const _SpecializationDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  DoctorSpecialization? get _selectedOption {
    for (final option in options) {
      if (option.name == value) return option;
    }
    return null;
  }

  Future<void> _openPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: V2AuthSheet.scrim,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: V2Localized(
          child: V2Surface(
            child: _SpecializationSearchSheet(
              options: options,
              selectedValue: value,
            ),
          ),
        ),
      ),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedOption;
    return Material(
      color: V2Colors.field,
      borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
      child: InkWell(
        onTap: () => _openPicker(context),
        borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
        child: Container(
          height: 52.h,
          padding: EdgeInsets.symmetric(horizontal: 13.w),
          child: Row(
            children: [
              Container(
                width: 32.w,
                height: 32.w,
                decoration: BoxDecoration(
                  color: V2Colors.brand.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(9.r),
                ),
                child: Icon(
                  selected?.icon ?? Icons.medical_services_outlined,
                  size: 17.sp,
                  color: V2Colors.brand,
                ),
              ),
              SizedBox(width: 11.w),
              Expanded(
                child: Text(
                  selected?.name ??
                      V2Strings.of(context)['specializationSearch'],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: v2Type(
                    13.5,
                    18,
                    color: selected == null
                        ? Colors.grey.shade400
                        : V2Colors.ink,
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 21.sp,
                color: V2Colors.detail,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpecializationSearchSheet extends StatefulWidget {
  final List<DoctorSpecialization> options;
  final String? selectedValue;

  const _SpecializationSearchSheet({
    required this.options,
    required this.selectedValue,
  });

  @override
  State<_SpecializationSearchSheet> createState() =>
      _SpecializationSearchSheetState();
}

class _SpecializationSearchSheetState
    extends State<_SpecializationSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  List<DoctorSpecialization> get _filteredOptions {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return widget.options;
    return widget.options
        .where((option) => option.name.toLowerCase().contains(query))
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredOptions;
    return FractionallySizedBox(
      heightFactor: .84,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
        ),
        child: Column(
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 42.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: const Color(0xFFD7DCE3),
                borderRadius: BorderRadius.circular(20.r),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 14.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    V2Strings.of(context)['specializationChoose'],
                    style: v2Type(
                      20,
                      27,
                      weight: FontWeight.w500,
                      color: V2Colors.ink,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    V2Strings.of(context)['specializationDescription'],
                    style: v2Type(12.5, 17, color: V2Colors.detail),
                  ),
                  SizedBox(height: 16.h),
                  TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (value) => setState(() => _query = value),
                    style: v2Type(14, 19, color: V2Colors.ink),
                    decoration: InputDecoration(
                      hintText: V2Strings.of(context)['specializationSearch'],
                      hintStyle: v2Type(14, 19, color: V2Colors.detail),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: V2Colors.detail,
                        size: 21.sp,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                size: 19.sp,
                                color: V2Colors.detail,
                              ),
                            ),
                      filled: true,
                      fillColor: V2Colors.field,
                      contentPadding: EdgeInsets.symmetric(vertical: 14.h),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14.r),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14.r),
                        borderSide: const BorderSide(
                          color: V2Colors.brand,
                          width: 1.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text(
                        V2Strings.of(context)['specializationEmpty'],
                        style: v2Type(14, 19, color: V2Colors.detail),
                      ),
                    )
                  : ListView.separated(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 18.h),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => SizedBox(height: 3.h),
                      itemBuilder: (context, index) {
                        final option = results[index];
                        final selected = option.name == widget.selectedValue;
                        return Material(
                          color: selected
                              ? V2Colors.brand.withValues(alpha: .08)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14.r),
                          child: InkWell(
                            onTap: () => Navigator.pop(context, option.name),
                            borderRadius: BorderRadius.circular(14.r),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12.w,
                                vertical: 11.h,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38.w,
                                    height: 38.w,
                                    decoration: BoxDecoration(
                                      color: V2Colors.brand.withValues(
                                        alpha: .09,
                                      ),
                                      borderRadius: BorderRadius.circular(11.r),
                                    ),
                                    child: Icon(
                                      option.icon,
                                      size: 19.sp,
                                      color: V2Colors.brand,
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Text(
                                      option.name,
                                      style: v2Type(
                                        13.5,
                                        18,
                                        weight: selected
                                            ? FontWeight.w500
                                            : FontWeight.w400,
                                        color: V2Colors.ink,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 20.sp,
                                      color: V2Colors.brand,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? prefixText;
  final TextDirection? textDirection;

  const _TextField({
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.prefixText,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection:
          textDirection ?? (keyboardType == null ? null : TextDirection.ltr),
      inputFormatters: inputFormatters,
      style: v2Type(13.5, 18, color: V2Colors.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: v2Type(13, 18, color: Colors.grey.shade400),
        prefixText: prefixText,
        prefixStyle: v2Type(
          13.5,
          18,
          weight: FontWeight.w500,
          color: V2Colors.ink,
        ),
        filled: true,
        fillColor: V2Colors.field,
        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(V2Metrics.fieldRadius),
          borderSide: const BorderSide(color: V2Colors.brand, width: 1.6),
        ),
      ),
    );
  }
}

class _GenderChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _GenderChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(vertical: 12.h),
          decoration: BoxDecoration(
            color: isSelected
                ? V2Colors.brand.withValues(alpha: 0.1)
                : V2Colors.field,
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: v2Type(
              13,
              18,
              weight: FontWeight.w500,
              color: isSelected ? V2Colors.brand : V2Colors.detail,
            ),
          ),
        ),
      ),
    );
  }
}

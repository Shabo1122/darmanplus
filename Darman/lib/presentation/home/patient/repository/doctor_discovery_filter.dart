import 'package:darmaan/core/models/user_model.dart';

const _registeredSpecialties = {
  'general': {
    'general physician',
    'family medicine',
    'internal medicine',
    'geriatrician',
    'emergency medicine specialist',
    'critical care specialist',
  },
  'cardio': {
    'cardiologist',
    'interventional cardiologist',
    'pediatric cardiologist',
    'cardiovascular surgeon',
    'cardiothoracic surgeon',
  },
  'skin': {'dermatologist', 'dermatopathologist'},
  'child': {
    'pediatrician',
    'pediatric surgeon',
    'pediatric cardiologist',
    'pediatric neurologist',
  },
  'women': {'gynecologist', 'obstetrician', 'obstetrician gynecologist'},
  'dental': {
    'dentist',
    'orthodontist',
    'prosthodontist',
    'periodontist',
    'endodontist',
    'oral maxillofacial surgeon',
  },
  'mental': {'psychiatrist', 'psychologist'},
  'eye': {'ophthalmologist', 'ophthalmic surgeon'},
};

const _specialtyAliases = {
  'general': 'general',
  'gp': 'general',
  'general practice': 'general',
  'cardio': 'cardio',
  'cardiology': 'cardio',
  'skin': 'skin',
  'dermatology': 'skin',
  'child': 'child',
  'pediatrics': 'child',
  'paediatrics': 'child',
  'women': 'women',
  'gynecology': 'women',
  'gynaecology': 'women',
  'obstetrics': 'women',
  'dental': 'dental',
  'dentistry': 'dental',
  'mental': 'mental',
  'mental health': 'mental',
  'psychiatry': 'mental',
  'psychology': 'mental',
  'eye': 'eye',
  'ophthalmology': 'eye',
};

final _wordBreaks = RegExp(r'[^\p{L}\p{N}\p{M}]+', unicode: true);
final _arabicMarks = RegExp('[\u0640\u064b-\u065f\u0670]');

typedef DoctorSpecialtyOption = ({String code, String? label});

class DoctorDiscoveryFilter {
  DoctorDiscoveryFilter(String query, {this.specialty, this.language})
    : query = normalize(query);

  final String query;
  final String? specialty;
  final String? language;

  bool get isActive =>
      query.isNotEmpty || specialty != null || language != null;

  static String normalize(String value) => value
      .toLowerCase()
      .replaceAll(_arabicMarks, '')
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(_wordBreaks, ' ')
      .trim();

  static const _specificPrefix = 'specialty:';

  static bool _matchesGroup(String specialization, String group) =>
      _specialtyAliases[specialization] == group ||
      (_registeredSpecialties[group]?.contains(specialization) ?? false);

  static List<DoctorSpecialtyOption> specialtiesFrom(
    Iterable<UserModel> doctors, {
    DoctorSpecialtyOption? selected,
  }) {
    final groups = <String>{};
    final specialties = <String, String>{};
    for (final doctor in doctors) {
      final label = doctor.specialization?.trim() ?? '';
      final normalized = normalize(label);
      if (normalized.isEmpty) continue;
      final known = _registeredSpecialties.keys.where(
        (group) => _matchesGroup(normalized, group),
      );
      if (known.isEmpty) {
        specialties.putIfAbsent(normalized, () => label);
      } else {
        groups.addAll(known);
      }
    }
    final specificCodes = specialties.keys.toList()..sort();
    final options = <DoctorSpecialtyOption>[
      for (final code in _registeredSpecialties.keys)
        if (groups.contains(code)) (code: code, label: null),
      for (final code in specificCodes)
        (code: '$_specificPrefix$code', label: specialties[code]),
    ];
    // Keep an active choice available to clear if a refresh removes its last doctor.
    if (selected != null &&
        !options.any((option) => option.code == selected.code)) {
      options.add(selected);
    }
    return options;
  }

  bool matches(UserModel doctor) {
    final specialization = normalize(doctor.specialization ?? '');
    if (specialty case final code?) {
      final isMatch = code.startsWith(_specificPrefix)
          ? code.substring(_specificPrefix.length) == specialization
          : _matchesGroup(specialization, code);
      if (!isMatch) return false;
    }
    if (language != null && !doctor.spokenLanguageCodes.contains(language)) {
      return false;
    }
    if (query.isEmpty) return true;
    final text = normalize(
      '${doctor.name} ${doctor.persianName ?? ''} $specialization ${doctor.title ?? ''}',
    );
    final alias = _specialtyAliases[query];
    return query.split(' ').every(text.contains) ||
        (alias != null && _matchesGroup(specialization, alias));
  }
}

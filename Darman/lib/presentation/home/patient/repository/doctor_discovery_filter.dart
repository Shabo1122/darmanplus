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

  bool matches(UserModel doctor) {
    final specialization = normalize(doctor.specialization ?? '');
    final registered = _specialtyAliases[specialization];
    bool inSpecialty(String key) =>
        registered == key ||
        (_registeredSpecialties[key]?.contains(specialization) ?? false);
    if (specialty != null && !inSpecialty(specialty!)) return false;
    if (language != null && !doctor.spokenLanguageCodes.contains(language)) {
      return false;
    }
    if (query.isEmpty) return true;
    final text = normalize(
      '${doctor.name} $specialization ${doctor.title ?? ''}',
    );
    final alias = _specialtyAliases[query];
    return query.split(' ').every(text.contains) ||
        (alias != null && inSpecialty(alias));
  }
}

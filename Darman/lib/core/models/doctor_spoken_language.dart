enum DoctorSpokenLanguage {
  english('en', 'English'),
  urdu('ur', 'اردو'),
  balochi('bal', 'بلوچی'),
  persian('fa', 'فارسی');

  const DoctorSpokenLanguage(this.code, this.label);
  final String code;
  final String label;

  static List<String> decode(Object? value) {
    if (value is! List) return const [];
    return List.unmodifiable(
      values.map((language) => language.code).where(value.contains),
    );
  }
}

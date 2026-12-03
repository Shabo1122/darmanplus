import 'package:darmaan/core/models/doctor_spoken_language.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DoctorSpokenLanguagesRepository {
  DoctorSpokenLanguagesRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _doctorId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Authentication required');
    return id;
  }

  Future<Set<String>> load() async {
    final row = await _client
        .from('doctor_spoken_language_preferences')
        .select('language_codes')
        .eq('doctor_id', _doctorId)
        .maybeSingle();
    return DoctorSpokenLanguage.decode(row?['language_codes']).toSet();
  }

  Future<void> save(Set<String> selection) async {
    final codes = DoctorSpokenLanguage.decode(selection.toList());
    if (codes.isEmpty || codes.length != selection.length) {
      throw ArgumentError('Choose supported spoken languages');
    }
    await _client.from('doctor_spoken_language_preferences').upsert({
      'doctor_id': _doctorId,
      'language_codes': codes,
      'source': 'doctor_selected',
    }, onConflict: 'doctor_id');
  }
}

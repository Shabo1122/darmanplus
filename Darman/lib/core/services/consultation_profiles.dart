import 'package:supabase_flutter/supabase_flutter.dart';

Future<List<Map<String, dynamic>>> loadConsultationProfiles(
  SupabaseClient client,
  Iterable<String> userIds,
) async {
  final ids = userIds.toSet().toList();
  final profiles = <Map<String, dynamic>>[];
  for (var start = 0; start < ids.length; start += 100) {
    final rows = await client.rpc<List<dynamic>>(
      'consultation_profiles',
      params: {'p_user_ids': ids.skip(start).take(100).toList()},
    );
    profiles.addAll(rows.cast<Map<String, dynamic>>());
  }
  return profiles;
}

Future<Map<String, dynamic>?> loadConsultationProfile(
  SupabaseClient client,
  String userId,
) async {
  final profiles = await loadConsultationProfiles(client, [userId]);
  return profiles.firstOrNull;
}

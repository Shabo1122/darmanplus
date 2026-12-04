import 'package:supabase_flutter/supabase_flutter.dart';

enum MedicinesNeed {
  prescription('prescription', 'medicinesNeedPrescription'),
  everyday('everyday', 'medicinesNeedEveryday'),
  cosmetics('cosmetics', 'cosmetics'),
  personalCare('personal_care', 'medicinesNeedPersonalCare');

  const MedicinesNeed(this.code, this.labelKey);
  final String code;
  final String labelKey;
}

class MedicinesInterest {
  const MedicinesInterest({required this.city, required this.needs});

  final String city;
  final Set<MedicinesNeed> needs;
}

class MedicinesInterestRepository {
  MedicinesInterestRepository(this._client, this._patientId);

  final SupabaseClient _client;
  final String _patientId;

  static const _table = 'medicines_delivery_interest';

  void _checkSession() {
    if (_client.auth.currentUser?.id != _patientId) {
      throw StateError('The patient session has changed.');
    }
  }

  Future<MedicinesInterest?> load() async {
    _checkSession();
    final row = await _client
        .from(_table)
        .select('city,needs')
        .eq('patient_id', _patientId)
        .maybeSingle();
    if (row == null) return null;
    final codes = row['needs'] as List<dynamic>;
    return MedicinesInterest(
      city: row['city'] as String,
      needs: MedicinesNeed.values
          .where((need) => codes.contains(need.code))
          .toSet(),
    );
  }

  Future<void> save(MedicinesInterest interest) async {
    _checkSession();
    await _client.from(_table).upsert({
      'patient_id': _patientId,
      'city': interest.city.trim(),
      'needs': [
        for (final need in MedicinesNeed.values)
          if (interest.needs.contains(need)) need.code,
      ],
    });
  }
}

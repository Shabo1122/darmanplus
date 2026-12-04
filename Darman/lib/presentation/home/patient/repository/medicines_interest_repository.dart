import 'package:supabase_flutter/supabase_flutter.dart';

enum StoreCategory {
  skincare('skincare', 'storeSkincare'),
  makeup('makeup', 'storeMakeup'),
  haircare('haircare', 'storeHaircare'),
  medicines('medicines', 'medicines'),
  personalCare('personal_care', 'storePersonalCare'),
  motherAndBaby('mother_and_baby', 'storeMotherAndBaby');

  const StoreCategory(this.code, this.labelKey);
  final String code;
  final String labelKey;
}

class StoreInterest {
  const StoreInterest({
    required this.city,
    required this.categories,
    this.active = false,
  });

  final String city;
  final Set<StoreCategory> categories;
  final bool active;
}

class StoreInterestRepository {
  const StoreInterestRepository(this._client, this._patientId);

  final SupabaseClient _client;
  final String _patientId;

  void _checkSession() {
    if (_client.auth.currentUser?.id != _patientId) {
      throw StateError('The patient session has changed.');
    }
  }

  Future<StoreInterest?> load() async {
    _checkSession();
    final row = await _client
        .from('medicines_delivery_interest')
        .select(
          'display_city,store_categories,store_consented_at,store_withdrawn_at',
        )
        .eq('patient_id', _patientId)
        .maybeSingle();
    if (row == null) return null;
    final codes = row['store_categories'] as List<dynamic>? ?? const [];
    return StoreInterest(
      city: row['display_city'] as String,
      categories: StoreCategory.values
          .where((category) => codes.contains(category.code))
          .toSet(),
      active:
          row['store_consented_at'] != null &&
          row['store_withdrawn_at'] == null,
    );
  }

  Future<void> save(StoreInterest interest) async {
    _checkSession();
    await _client.rpc<void>(
      'save_store_interest',
      params: {
        'p_city': interest.city.trim(),
        'p_categories': [
          for (final category in StoreCategory.values)
            if (interest.categories.contains(category)) category.code,
        ],
      },
    );
  }

  Future<void> withdraw() async {
    _checkSession();
    await _client.rpc<void>('withdraw_store_interest');
  }
}

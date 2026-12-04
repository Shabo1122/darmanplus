import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

class ManualPaymentAccount {
  const ManualPaymentAccount({
    required this.code,
    required this.country,
    required this.holder,
    this.persianHolder,
    this.logoUrl,
    required this.fields,
  });

  final String code;
  final String country;
  final String holder;
  final String? persianHolder;
  final String? logoUrl;
  final List<({String key, String value})> fields;

  factory ManualPaymentAccount.fromMap(Map<String, dynamic> map) {
    return ManualPaymentAccount(
      code: map['code'] as String,
      country: map['country'] as String,
      holder: map['holder'] as String,
      persianHolder: map['holder_fa'] as String?,
      logoUrl: map['logo_url'] as String?,
      fields: (map['fields'] as List)
          .map(
            (field) =>
                (key: field['key'] as String, value: field['value'] as String),
          )
          .toList(growable: false),
    );
  }

  static String? labelKey(String? code) => switch (code) {
    'ubl' => 'walletProviderUbl',
    'sadapay' => 'walletProviderSadapay',
    'easypaisa' => 'walletProviderEasypaisa',
    'mehr_iran' => 'walletProviderMehr',
    _ => null,
  };
}

class ManualTopUpRequest {
  ManualTopUpRequest.fromMap(Map<String, dynamic> map)
    : id = map['id'] as String?,
      amount = (map['amount'] as num?)?.toDouble(),
      status = map['status'] as String,
      createdAt = DateTime.parse(map['created_at'] as String),
      accountCode = map['payment_account_code'] as String?;

  final String? id;
  final double? amount;
  final String status;
  final DateTime createdAt;
  final String? accountCode;

  bool get isApproved => status == 'succeeded' || status == 'verified';
}

class ManualTopUpRepository {
  ManualTopUpRepository({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    final response = await _supabase.functions.invoke(
      'create-manual-wallet-top-up',
      body: body,
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<ManualPaymentAccount>> getPaymentAccounts() async {
    final data = await _call({'action': 'list_accounts'});
    return (data['accounts'] as List)
        .map(
          (row) => ManualPaymentAccount.fromMap(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .where((account) => ManualPaymentAccount.labelKey(account.code) != null)
        .toList();
  }

  Future<List<ManualTopUpRequest>> getMyTopUps() async {
    final data = await _call({'action': 'list_requests'});
    return (data['requests'] as List)
        .map(
          (row) =>
              ManualTopUpRequest.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<String> uploadReceipt(File file) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw StateError('Not authenticated');
    final extension = file.path.split('.').last.toLowerCase();
    final path =
        '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _supabase.storage
        .from('wallet-receipts')
        .upload(
          path,
          file,
          fileOptions: const FileOptions(
            upsert: false,
            cacheControl: '31536000',
          ),
        );
    return path;
  }

  Future<void> createTopUp({
    required String receiptPath,
    required String accountCode,
  }) async {
    final result = await _call({
      'receipt_url': receiptPath,
      'payment_account_code': accountCode,
    });
    if (result['top_up'] is! Map) {
      throw StateError('Server did not return a top-up request');
    }
  }
}

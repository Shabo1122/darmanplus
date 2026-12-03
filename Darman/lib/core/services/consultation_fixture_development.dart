import 'dart:convert';

import 'package:darmaan/core/helpers/patient_completion_coordinator.dart';
import 'package:darmaan/core/helpers/patient_session_start_coordinator.dart';
import 'package:darmaan/core/services/offline_cache_service.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_home_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

const consultationFixtureDevelopment =
    kDebugMode && bool.fromEnvironment('DARMAN_CONSULTATION_FIXTURE');

const _fixtureOrigin = 'http://127.0.0.1:38173';
const _fixturePatient = '00000000-0000-4000-8000-000000000001';

Future<void> initializeConsultationFixture() async {
  await OfflineCacheService.instance.clear();
  await Supabase.initialize(
    url: _fixtureOrigin,
    publishableKey: 'darman-local-consultation-fixture',
    httpClient: _ConsultationFixtureClient(),
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
      detectSessionInUri: false,
      persistSession: false,
      localStorage: EmptyLocalStorage(),
    ),
  );

  final now = DateTime.now().toUtc();
  final expires =
      now.add(const Duration(hours: 12)).millisecondsSinceEpoch ~/ 1000;
  final claims = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'sub': _fixturePatient,
            'role': 'authenticated',
            'exp': expires,
          }),
        ),
      )
      .replaceAll('=', '');
  await Supabase.instance.client.auth.setInitialSession(
    jsonEncode({
      'access_token': 'eyJhbGciOiJub25lIn0.$claims.Zml4dHVyZQ',
      'refresh_token': 'fixture',
      'token_type': 'bearer',
      'expires_in': 43200,
      'user': {
        'id': _fixturePatient,
        'aud': 'authenticated',
        'role': 'authenticated',
        'app_metadata': {},
        'user_metadata': {},
        'created_at': now.toIso8601String(),
      },
    }),
  );
}

Future<Widget> consultationFixtureDestination(BuildContext context) async =>
    const PatientSessionStartCoordinator(
      child: PatientCompletionCoordinator(child: PatientHomeScreen()),
    );

class _ConsultationFixtureClient extends http.BaseClient {
  final _transport = http.Client();
  final _origin = Uri.parse(_fixtureOrigin);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.origin != _origin.origin) {
      throw http.ClientException(
        'The consultation fixture only uses loopback.',
      );
    }
    request.followRedirects = false;
    return _transport.send(request);
  }

  @override
  void close() {
    _transport.close();
    super.close();
  }
}

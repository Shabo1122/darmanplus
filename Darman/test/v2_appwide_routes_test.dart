import 'dart:convert';

import 'package:darmaan/core/models/user_model.dart';
import 'package:darmaan/core/utils/auth_navigator.dart';
import 'package:darmaan/design_v2/call.dart';
import 'package:darmaan/design_v2/consultation_history.dart';
import 'package:darmaan/design_v2/foundation.dart';
import 'package:darmaan/design_v2/localization.dart';
import 'package:darmaan/design_v2/rating.dart';
import 'package:darmaan/presentation/auth/repository/register/user_repository.dart';
import 'package:darmaan/presentation/auth/screens/register/doctor_document_screen.dart';
import 'package:darmaan/presentation/home/account/customer_support_screen.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_profile_repository.dart';
import 'package:darmaan/presentation/home/doctor/repository/doctor_spoken_languages_repository.dart';
import 'package:darmaan/presentation/home/doctor/screens/doctor_profile_screen.dart';
import 'package:darmaan/presentation/home/doctor/widgets/doctor_spoken_languages.dart';
import 'package:darmaan/presentation/home/patient/repository/doctor_discovery_filter.dart';
import 'package:darmaan/presentation/home/patient/repository/patient_repository.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_details_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/doctor_reviews_screen.dart';
import 'package:darmaan/presentation/home/patient/screens/patient_appointment_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response jsonResponse(Object value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

Future<SupabaseClient> isolatedClient(
  WidgetTester tester,
  MockClientHandler handler,
) async => (await tester.runAsync(
  () async => SupabaseClient(
    'http://127.0.0.1:9',
    'local-fixture',
    httpClient: MockClient((request) async {
      expect(request.url.host, '127.0.0.1');
      final response = await handler(request);
      return http.Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
))!;

Future<void> waitForFixture(
  WidgetTester tester,
  Finder finder, {
  bool present = true,
}) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty == present) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(finder, present ? findsOneWidget : findsNothing);
}

void main() {
  testWidgets('explicit doctor registration routes straight to verification', (
    tester,
  ) async {
    const userId = 'doctor-registration-fixture';
    final now = DateTime.now().toUtc();
    final claims = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'exp':
              now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
          'sub': userId,
        }),
      ),
    );
    Map<String, dynamic>? profile;
    var inserts = 0;
    var failRead = true;
    final client = await isolatedClient(tester, (request) async {
      expect(request.url.path, '/rest/v1/users');
      if (request.method == 'GET') {
        if (failRead) return http.Response('Unavailable fixture', 400);
        return jsonResponse([if (profile != null) profile]);
      }
      expect(request.method, 'POST');
      profile = jsonDecode(request.body) as Map<String, dynamic>;
      expect(profile!['uid'], userId);
      expect(profile!['role'], 'doctor');
      expect(profile!['is_doctor_verified'], false);
      inserts++;
      return http.Response('', 201);
    });
    addTearDown(client.dispose);
    FlutterSecureStorage.setMockInitialValues({});
    await client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'e30.$claims.fixture',
        'refresh_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': userId,
          'aud': 'authenticated',
          'role': 'authenticated',
          'app_metadata': {},
          'user_metadata': {},
          'created_at': now.toIso8601String(),
        },
      }),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Registration'))),
    );
    final context = tester.element(find.text('Registration'));
    final repository = UserRepository(client: client);
    Future<Widget?> resolve() => AuthNavigator.resolveTarget(
      context,
      preferredRole: UserRole.doctor,
      repository: repository,
    );
    await tester.runAsync(() async {
      await expectLater(resolve(), throwsException);
      expect(inserts, 0);
      failRead = false;
      expect(await resolve(), isA<DoctorDocumentScreen>());
      expect(await resolve(), isA<DoctorDocumentScreen>());
      expect(inserts, 1);
    });
  });

  testWidgets('patient history shows older consultations on first open', (
    tester,
  ) async {
    const patientId = 'history-fixture-patient';
    final older = DateTime.now().toUtc().subtract(const Duration(days: 50));
    final bookings = [
      for (final (status, doctor) in [
        ('completed', 'Completed doctor'),
        ('cancelled', 'Cancelled doctor'),
        ('pending', 'Pending doctor'),
      ])
        {
          'id': 'booking-$status',
          'patient_id': patientId,
          'doctor_id': doctor,
          'status': status,
          'created_at': older.toIso8601String(),
          'updated_at': older.toIso8601String(),
        },
    ];
    FlutterSecureStorage.setMockInitialValues({});
    final client = await isolatedClient(tester, (request) async {
      switch (request.url.path) {
        case '/rest/v1/bookings':
          expect(request.method, 'GET');
          expect(request.url.queryParameters['patient_id'], 'eq.$patientId');
          return jsonResponse(bookings);
        case '/rest/v1/rpc/consultation_profiles':
          expect(request.method, 'POST');
          final ids = (jsonDecode(request.body) as Map)['p_user_ids'] as List;
          return jsonResponse([
            for (final booking in bookings)
              if (ids.contains(booking['doctor_id']))
              {
                'uid': booking['doctor_id'],
                'name': booking['doctor_id'],
                'role': 'doctor',
              },
          ]);
        case '/rest/v1/consultation_ratings':
          return jsonResponse([]);
        default:
          throw StateError('Unexpected fixture request');
      }
    });
    addTearDown(client.dispose);
    final expires = DateTime.now().add(const Duration(hours: 1));
    final token = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'exp': expires.millisecondsSinceEpoch ~/ 1000,
          'sub': patientId,
        }),
      ),
    );
    await client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'e30.$token.fixture',
        'refresh_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': patientId,
          'aud': 'authenticated',
          'app_metadata': {},
          'user_metadata': {},
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PatientAppointmentHistoryScreen(
          repository: PatientRepository(client: client),
        ),
      ),
    );
    await waitForFixture(tester, find.text('Completed doctor'));
    final historyCards = find.byType(V2ConsultationHistoryCard);
    expect(historyCards, findsNWidgets(2));
    expect(
      tester.widgetList<V2Artwork>(
        find.descendant(of: historyCards, matching: find.byType(V2Artwork)),
      ).map((art) => art.name),
      contains('history_doctor'),
    );
    expect(find.text('Cancelled doctor'), findsOneWidget);
    expect(find.text('Pending doctor'), findsNothing);
    expect(find.text('All dates'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancelled'));
    await tester.pump();
    expect(find.text('Completed doctor'), findsNothing);
    expect(find.text('Cancelled doctor'), findsOneWidget);
  });

  testWidgets('shared rating retries and only submits the selected rating', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final submissions = <(int, String)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => V2ConsultationRating.show(
                context,
                allowSkip: true,
                onSubmit: (rating, review) async {
                  submissions.add((rating, review));
                  if (submissions.length == 1) throw StateError('Fixture');
                },
              ),
              child: const Text('Open rating'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('4 out of 5'));
    await tester.enterText(find.byType(TextField), 'Helpful conversation.');
    final submit = find.bySemanticsLabel('Submit rating');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not submit your rating. Try again.'),
      findsOneWidget,
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(V2ConsultationRating), findsNothing);
    expect(submissions, [
      (4, 'Helpful conversation.'),
      (4, 'Helpful conversation.'),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('call invitations and support fit six widths in all locales', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var accepted = 0;
    var dismissed = 0;
    var fixture = 0;
    var cases = 0;

    for (final locale in v2Locales) {
      for (final width in [320.0, 360.0, 393.0, 412.0, 480.0, 640.0]) {
        tester.view.physicalSize = Size(width, 680);
        SharedPreferences.setMockInitialValues({
          V2LocalePreference.preferenceKey: locale.languageCode,
        });
        final incoming = (cases++).isEven;
        Widget wrap(Widget child) => V2LocaleHost(
          key: ValueKey(fixture++),
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(width <= 360 ? 2 : 1.15),
              ),
              child: child!,
            ),
            home: child,
          ),
        );

        await tester.pumpWidget(
          wrap(
            V2CallInvitation(
              name: 'Dr. Amina Example',
              avatarUrl: null,
              verified: true,
              incoming: incoming,
              reconnecting: !incoming,
              onDismiss: () => dismissed++,
              onAccept: () => accepted++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final buttons = find.byType(V2PrimaryButton);
        expect(buttons, findsNWidgets(incoming ? 2 : 1));
        await tester.ensureVisible(buttons.first);
        await tester.tap(buttons.first);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(wrap(const CustomerSupportScreen()));
        await tester.pumpAndSettle();
        if (find.byType(V2PrimaryButton).evaluate().isEmpty) {
          await tester.scrollUntilVisible(find.byType(V2PrimaryButton), 120);
        }
        expect(find.byType(V2PrimaryButton), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    expect(accepted, 9);
    expect(dismissed, 9);
  });

  testWidgets(
    'isolated doctor editing persists selections used by patient search',
    (tester) async {
      const doctorId = 'fixture-doctor';
      var saved = ['en', 'ur', 'bal'];
      var catalogueOffline = false;
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final client = await isolatedClient(tester, (request) async {
        if (request.url.path == '/rest/v1/users') {
          expect(request.method, 'GET');
          expect(request.url.queryParameters['uid'], 'eq.$doctorId');
          return jsonResponse({
            'uid': doctorId,
            'role': 'doctor',
            'name': 'Dr. Amina Example',
            'specialization': 'Cardiologist',
            'consultation_fee': 1500,
          });
        }
        if (request.url.path.endsWith('/functions/v1/public-doctors')) {
          if (catalogueOffline) return http.Response('Offline fixture', 503);
          return jsonResponse({
            'doctors': [
              {
                'uid': doctorId,
                'role': 'doctor',
                'name': 'Amina Example',
                'is_available': true,
                'specialization': 'Cardiologist',
                'spoken_language_codes': saved,
              },
            ],
          });
        }
        expect(request.url.path, '/rest/v1/doctor_spoken_language_preferences');
        if (request.method == 'GET') {
          expect(request.url.queryParameters['doctor_id'], 'eq.$doctorId');
          return jsonResponse([
            {'language_codes': saved},
          ]);
        }
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map;
        expect(body['doctor_id'], doctorId);
        expect(body['source'], 'doctor_selected');
        saved = (body['language_codes'] as List).cast<String>();
        return http.Response('', 201);
      });
      addTearDown(client.dispose);
      final expires =
          DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
          1000;
      final payload = base64Url.encode(
        utf8.encode(jsonEncode({'exp': expires, 'sub': doctorId})),
      );
      await client.auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.$payload.fixture',
          'refresh_token': 'fixture',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': {
            'id': doctorId,
            'aud': 'authenticated',
            'app_metadata': {},
            'user_metadata': {},
            'created_at': '2026-12-03T00:00:00Z',
          },
        }),
      );
      final languages = DoctorSpokenLanguagesRepository(client: client);
      await tester.pumpWidget(
        MaterialApp(
          home: V2Localized(
            child: Scaffold(
              body: DoctorSpokenLanguagesEditor(repository: languages),
            ),
          ),
        ),
      );
      await waitForFixture(tester, find.text('اردو'));
      await tester.tap(find.bySemanticsLabel('اردو'));
      await tester.tap(find.bySemanticsLabel('فارسی'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Save languages'));
      await waitForFixture(tester, find.text('Save languages'), present: false);
      await tester.pumpAndSettle();
      expect(saved.toSet(), {'en', 'bal', 'fa'});
      final rows = await tester.runAsync(
        PatientRepository(client: client).getAllDoctors,
      );
      final profile = rows!.single;
      expect(
        DoctorDiscoveryFilter(
          'amina',
          specialty: 'cardio',
          language: 'fa',
        ).matches(profile),
        isTrue,
      );
      expect(
        DoctorDiscoveryFilter(
          'amina',
          specialty: 'cardio',
          language: 'ur',
        ).matches(profile),
        isFalse,
      );
      expect(
        DoctorDiscoveryFilter(
          'amina',
          specialty: 'skin',
          language: 'fa',
        ).matches(profile),
        isFalse,
      );
      catalogueOffline = true;
      final cached = await tester.runAsync(
        PatientRepository(client: client).getAllDoctors,
      );
      expect(cached!.single.spokenLanguageCodes.toSet(), saved.toSet());
      expect(cached.single.isAvailable, isFalse);

      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: DoctorProfileScreen(
              repository: DoctorProfileRepository(client: client),
            ),
          ),
        ),
      );
      await waitForFixture(tester, find.text('Dr. Amina Example'));
      final language = find.text('App language');
      await tester.scrollUntilVisible(language, 120);
      await tester.ensureVisible(language);
      await tester.pumpAndSettle();
      await tester.tap(language);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('اردو'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Use this language'));
      await tester.pumpAndSettle();
      expect(find.text('میرا پروفائل'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'signed-out doctor profile keeps the public rating without fetching written reviews',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      var requests = 0;
      final client = await isolatedClient(tester, (_) async {
        requests++;
        return jsonResponse({});
      });
      addTearDown(client.dispose);
      final doctor = UserModel(
        uid: 'fixture-rated-doctor',
        role: UserRole.doctor,
        name: 'Dr. Sara Example',
        isAvailable: true,
        doctorRating: 4.86,
        doctorReviewCount: 7,
      );
      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: DoctorDetailsScreen(
              doctor: doctor,
              repository: PatientRepository(client: client),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4.9'), findsOneWidget);
      expect(find.text('7 reviews'), findsOneWidget);
      expect(find.text('Log in to read patient reviews'), findsOneWidget);
      expect(find.text('No reviews yet'), findsNothing);
      expect(requests, 0);
    },
  );

  testWidgets(
    'doctor details, reviews and support fit a compact RTL viewport',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        V2LocalePreference.preferenceKey: 'fa',
      });
      final client = await isolatedClient(tester, (request) async {
        if (request.url.path == '/rest/v1/bookings') return jsonResponse([]);
        if (request.url.path.endsWith('/get_doctor_review_summary')) {
          return jsonResponse({
            'average_rating': 4.5,
            'review_count': 2,
            'five_star_count': 1,
            'four_star_count': 1,
          });
        }
        expect(request.url.path, '/rest/v1/rpc/get_doctor_reviews');
        return jsonResponse([
          {
            'id': 'review-fixture',
            'rating': 5,
            'patient_name': 'Amina Example',
            'review': 'Helpful conversation.',
            'created_at': '2026-11-23T00:00:00Z',
          },
        ]);
      });
      addTearDown(client.dispose);
      final now = DateTime.now().toUtc();
      final payload = base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'sub': 'fixture-patient',
                'exp':
                    now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
                    1000,
              }),
            ),
          )
          .replaceAll('=', '');
      await client.auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.$payload.fixture',
          'refresh_token': 'fixture',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': {
            'id': 'fixture-patient',
            'aud': 'authenticated',
            'created_at': now.toIso8601String(),
          },
        }),
      );
      final doctor = UserModel.fromMap({
        'uid': 'fixture-doctor',
        'role': 'doctor',
        'name': 'Dr. Sara Example',
        'consultation_fee': 1500,
        'is_available': true,
      });
      await tester.pumpWidget(
        V2LocaleHost(
          child: MaterialApp(
            home: DoctorDetailsScreen(
              doctor: doctor,
              repository: PatientRepository(client: client),
            ),
          ),
        ),
      );
      await waitForFixture(tester, find.text('4.5'));
      final request = find.byType(V2PrimaryButton);
      expect(tester.getSize(request).height, lessThan(100));
      expect(find.text('Helpful conversation.'), findsOneWidget);
      final seeAll = find.byKey(
        const ValueKey('doctor-profile-see-all-reviews'),
      );
      await tester.ensureVisible(seeAll);
      await tester.tap(seeAll);
      await waitForFixture(tester, find.byType(DoctorReviewsScreen));
      await tester.pumpAndSettle();
      await waitForFixture(tester, find.text('4.5'));
      expect(find.text('4.5'), findsOneWidget);
      expect(find.text('نظرهای بیماران'), findsOneWidget);
      expect(find.text('Helpful conversation.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        const V2LocaleHost(child: MaterialApp(home: CustomerSupportScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('باز کردن واتس‌اپ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
